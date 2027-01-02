#!/usr/bin/env python3
"""Room service of the co-op mode: opens rooms, lists the public ones and lets players in.

Every room is a headless Godot process of its own that listens on this machine only. Players talk to this
service: over plain HTTP calls to find, open or join a room, and then over the WebSocket of the fight, which
is passed on to the room once the ticket is good. TLS belongs in front of it (see README.md).

Calls, all JSON:
  GET  /v1/rooms                              -> {version, accounts, free, rooms: [{id, name, guest, players, places, wave, started}]}
  POST /v1/rooms   {public, version, name?}   -> {ticket, code, name, public, map, owner, mine, open, place, party}
  POST /v1/join    {room | code, version, name?} -> the same
  POST /v1/resume  {ticket}                   -> {open, party} while the place is still kept
  POST /v1/leave   {ticket}                   -> {}, gives up a place whose player is not in
  GET  /v1/play/<ticket>                      -> the WebSocket of the room, once it is open
A room is there for its players at once; "open" tells when its process has started and takes them in.
"place" is the colour of the player, 0 to 4, theirs for as long as they hold the place. "party" is who has one
and has not lost the line, in the order they came: [{place, name, in}], "in" once the room has seen them.
An error is {"error": CODE}: LOGIN, VERSION, FULL, CODE, GONE, BUSY, SLOW, ELSEWHERE or BAD.
Anybody may play. A player who sends the session of an account goes by its name; a guest gives a name and a
"player", any text of their own that tells two guests apart.
"""

import argparse
import asyncio
import contextlib
import hashlib
import ipaddress
import json
import re
import secrets
import signal
import socket
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

PROJECT = Path(__file__).resolve().parents[2]
PLACES = 5
# The maps a room can be opened on, as CoopMaps.ALL of the game; the first when a player names another.
MAPS = ("campaign", "cave", "inferno", "dark_point")
NAME_MAX = 16
# Before the id of a player without an account, so none can pass for one.
GUEST = "guest:"
# Without the ones that look alike: 0 O 1 I L.
CODE_LETTERS = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"
CODE_LENGTH = 6
# Seconds a ticket waits for its player, and a player who has gone in for the room to report them.
TICKET_TIME = 60.0
START_TIME = 60.0
LOGIN_KEPT = 300.0
HEAD_MAX = 16 * 1024
BODY_MAX = 4 * 1024
HEAD_TIME = 15.0
IDLE_TIME = 90.0
CONNECTIONS_MAX = 200
CONNECTIONS_PER_ADDRESS = 120


class Refused(Exception):
    def __init__(self, status, code):
        super().__init__(code)
        self.status = status
        self.code = code


class Rate:
    """At most so many of something in a window, for each key."""

    def __init__(self, most, window, clock=time.monotonic):
        self.most, self.window, self.clock = most, window, clock
        self.seen = {}

    def _recent(self, key):
        since = self.clock() - self.window
        recent = [at for at in self.seen.get(key, []) if at > since]
        if recent:
            self.seen[key] = recent
        else:
            self.seen.pop(key, None)
        return recent

    def is_over(self, key):
        return len(self._recent(key)) >= self.most

    def count(self, key):
        self._recent(key)
        self.seen.setdefault(key, []).append(self.clock())

    def sweep(self):
        for key in list(self.seen):
            self._recent(key)


class Seat:
    def __init__(self, number, place, user, name, now):
        # Which of the players of the room this is, never given out twice: who owns the room goes by it.
        self.number, self.user, self.name = number, user, name
        # The colour in the game, one of PLACES, free again once the seat is gone.
        self.place = place
        self.ticket = secrets.token_urlsafe(24)
        self.issued = now
        # When its player last went in; the room has the last word on whether they are still there.
        self.used = None
        self.was_seen = False


class Room:
    def __init__(self, room_id, code, public, name, port, game_map=MAPS[0]):
        self.id, self.code, self.public, self.name, self.port, self.map = room_id, code, public, name, port, game_map
        self.seats = {}
        self.next_seat = 1
        self.process = None
        self.reader = None
        self.by_guest = False
        self.is_open = asyncio.Event()
        self.here, self.kept = [], []
        self.wave, self.started, self.over = 0, False, False

    def take_state(self, state, now):
        """What the room itself says: who is in, whose place it keeps, and how the run stands."""
        self.here, self.kept = state.get("here", []), state.get("kept", [])
        self.wave, self.started, self.over = int(state.get("wave", 0)), bool(state.get("started")), bool(state.get("over"))
        known = set(self.here) | set(self.kept)
        for seat in list(self.seats.values()):
            if seat.number in known:
                seat.was_seen = True
            elif seat.was_seen:
                del self.seats[seat.ticket]
        if not self.is_open.is_set():
            # Nobody could go in before.
            for seat in self.seats.values():
                seat.issued = now
        self.is_open.set()

    def drop_late(self, now):
        if not self.is_open.is_set():
            return
        for seat in list(self.seats.values()):
            if not seat.was_seen and now - max(seat.issued, seat.used or 0.0) > TICKET_TIME:
                del self.seats[seat.ticket]

    def seat_of(self, user):
        return next((seat for seat in self.seats.values() if seat.user == user), None)

    def is_full(self):
        return len(self.seats) >= PLACES

    def add_seat(self, user, name, now):
        taken = {seat.place for seat in self.seats.values()}
        seat = Seat(self.next_seat, next(place for place in range(PLACES) if place not in taken), user, name, now)
        self.next_seat += 1
        self.seats[seat.ticket] = seat
        return seat

    def party(self):
        return [{"place": seat.place, "name": seat.name, "in": seat.was_seen}
                for seat in sorted(self.seats.values(), key=lambda seat: seat.number) if seat.number not in self.kept]


def is_same(known, said):
    """Takes as long whatever was said. As bytes: compare_digest takes no text with other letters than ASCII."""
    return secrets.compare_digest(known.encode(), said.encode())


def clean_name(wanted):
    """For a label in the game: printable, on one line, no longer than the game shows."""
    text = "".join(c for c in str(wanted) if c.isprintable()).strip()
    return " ".join(text.split())[:NAME_MAX]


class Accounts:
    """Asks the backend who a session belongs to. Keeps no token, only its hash, for a few minutes."""

    def __init__(self, url, key):
        self.url, self.key = url.rstrip("/"), key
        self.known = {}

    async def who(self, token):
        mark = hashlib.sha256(token.encode()).hexdigest()
        kept = self.known.get(mark)
        if kept and kept[0] > time.monotonic():
            return kept[1], kept[2]
        user, name = await asyncio.to_thread(self._ask, token)
        self.known[mark] = (time.monotonic() + LOGIN_KEPT, user, name)
        return user, name

    def sweep(self):
        now = time.monotonic()
        self.known = {mark: kept for mark, kept in self.known.items() if kept[0] > now}

    def _get(self, path, token):
        request = urllib.request.Request(self.url + path, headers={
            "apikey": self.key, "Authorization": "Bearer " + token, "Accept": "application/json", "User-Agent": "coop-rooms"})
        with urllib.request.urlopen(request, timeout=10) as answer:
            return json.loads(answer.read(64 * 1024))

    def _ask(self, token):
        try:
            user = str(self._get("/auth/v1/user", token)["id"])
            rows = self._get("/rest/v1/profiles?select=display_name&user_id=eq." + urllib.parse.quote(user), token)
            return user, clean_name(rows[0]["display_name"])
        except urllib.error.HTTPError as error:
            raise Refused(401, "LOGIN") if error.code in (400, 401, 403) else Refused(502, "BUSY")
        except (OSError, ValueError, KeyError, IndexError, TypeError):
            raise Refused(502, "BUSY")


class Service:
    def __init__(self, options, accounts=None):
        self.options = options
        self.accounts = accounts
        self.rooms = {}
        self.stopping = set()
        self.starting = set()
        self.connections = {}
        # Every call, and separately the wrong codes and the rooms opened, for each address or player. A guest can
        # take a new name for every call, so the address counts as well; a school or a cafe shares one, so it has room
        # for many players, each of whom asks once a second while a room opens.
        self.calls = Rate(120, 60.0)
        self.calls_here = Rate(3000, 60.0)
        self.wrong_codes = Rate(10, 60.0)
        self.wrong_codes_here = Rate(60, 60.0)
        self.openings = Rate(6, 60.0)
        self.openings_here = Rate(12, 60.0)

    # Rooms

    def places_free(self):
        return max(0, self.options.rooms - len(self.rooms))

    def list_rooms(self):
        rows = [{"id": room.id, "name": room.name, "guest": room.by_guest, "players": len(room.seats), "places": PLACES, "map": room.map, "wave": room.wave, "started": room.started}
                for room in self.rooms.values() if room.public and not room.over]
        rows.sort(key=lambda row: (row["players"] >= PLACES, row["started"], row["name"]))
        return {"version": self.options.version, "accounts": self.accounts is not None, "free": self.places_free(), "rooms": rows}

    def _answer(self, room, seat):
        return {"ticket": seat.ticket, "code": room.code, "name": seat.name, "public": room.public, "map": room.map,
                "owner": room.name, "mine": seat.number == 1, "open": room.is_open.is_set(), "place": seat.place, "party": room.party()}

    def _leave_others(self, user, stays_in=None):
        """One player, one place. A place whose player is not in the fight is given up for the new one, and a room
        left empty by that closes at once instead of taking up space."""
        for room in list(self.rooms.values()):
            seat = room.seat_of(user)
            if room is stays_in or seat is None:
                continue
            if seat.number in room.here:
                raise Refused(409, "ELSEWHERE")
            self._give_up(room, seat)

    def _give_up(self, room, seat):
        del room.seats[seat.ticket]
        if not room.seats:
            self._close(room)

    def _close(self, room):
        self.rooms.pop(room.id, None)
        self.stopping.add(task := asyncio.create_task(self._stop(room)))
        task.add_done_callback(self.stopping.discard)

    def leave(self, ticket):
        room, seat = self.find_seat(ticket)
        # The room itself tells when somebody who is in goes.
        if seat.number not in room.here:
            self._give_up(room, seat)

    async def open_room(self, user, name, address, public, game_map=MAPS[0]):
        if self.openings.is_over(user) or self.openings_here.is_over(address):
            raise Refused(429, "SLOW")
        self._leave_others(user)
        if self.places_free() <= 0:
            raise Refused(503, "BUSY")
        self.openings.count(user)
        self.openings_here.count(address)
        room = Room(secrets.token_hex(6), self._new_code(), public, name, free_port(), game_map if game_map in MAPS else MAPS[0])
        room.by_guest = user.startswith(GUEST)
        seat = room.add_seat(user, name, time.monotonic())
        self.rooms[room.id] = room
        self.starting.add(task := asyncio.create_task(self._start(room)))
        task.add_done_callback(self.starting.discard)
        return self._answer(room, seat)

    def _new_code(self):
        taken = {room.code for room in self.rooms.values()}
        while True:
            code = "".join(secrets.choice(CODE_LETTERS) for _ in range(CODE_LENGTH))
            if code not in taken:
                return code

    def join(self, user, name, address, room_id="", code=""):
        now = time.monotonic()
        if code:
            if self.wrong_codes_here.is_over(address) or self.wrong_codes.is_over(user):
                raise Refused(429, "SLOW")
            room = next((each for each in self.rooms.values() if is_same(each.code, code)), None)
            if room is None:
                self.wrong_codes_here.count(address)
                self.wrong_codes.count(user)
                raise Refused(404, "CODE")
        else:
            room = self.rooms.get(room_id)
            if room is None or not room.public:
                raise Refused(404, "GONE")
        if room.over:
            raise Refused(404, "GONE")
        room.drop_late(now)
        seat = room.seat_of(user)
        if seat is None:
            if room.is_full():
                raise Refused(409, "FULL")
            self._leave_others(user, room)
            seat = room.add_seat(user, name, now)
        elif seat.number in room.here:
            raise Refused(409, "ELSEWHERE")
        else:
            seat.issued = now
        return self._answer(room, seat)

    def find_seat(self, ticket):
        for room in self.rooms.values():
            room.drop_late(time.monotonic())
            for each in room.seats.values():
                if is_same(each.ticket, ticket):
                    return room, each
        raise Refused(404, "GONE")

    async def _start(self, room):
        """Its players wait in the room meanwhile, and find it gone when it does not start."""
        command = [*self.options.command, "--room", "--bind=127.0.0.1", "--port=%d" % room.port, "--map=" + room.map]
        try:
            room.process = await asyncio.create_subprocess_exec(*command, stdin=asyncio.subprocess.DEVNULL,
                    stdout=asyncio.subprocess.PIPE, stderr=asyncio.subprocess.STDOUT)
        except OSError as error:
            self.log(room, "cannot be started: %s" % error)
            self.rooms.pop(room.id, None)
            return
        if room.id not in self.rooms:
            # Its player left before there was a process to stop.
            await self._stop(room)
            return
        room.reader = asyncio.create_task(self._listen(room))
        opened = asyncio.create_task(room.is_open.wait())
        done, _ = await asyncio.wait({opened, room.reader}, timeout=START_TIME, return_when=asyncio.FIRST_COMPLETED)
        opened.cancel()
        if opened in done:
            self.log(room, "opened, %s, %s" % ("public" if room.public else "private", room.map))
        elif room.id in self.rooms:
            self.log(room, "did not open")
            await self._stop(room)

    async def _listen(self, room):
        """Reads what the room prints until it ends; then the room is gone."""
        try:
            while line := await room.process.stdout.readline():
                text = line.decode("utf-8", "replace").rstrip()
                if text.startswith("@room "):
                    with contextlib.suppress(ValueError, TypeError, AttributeError):
                        room.take_state(json.loads(text[6:]), time.monotonic())
                elif text.startswith("[coop server]") or "SCRIPT ERROR" in text or "USER ERROR" in text:
                    self.log(room, text)
        except ValueError:
            # A line longer than the reader takes: nothing the service needs.
            self.log(room, "printed too long a line")
            room.process.kill()
        ended = await room.process.wait()
        self.log(room, "closed" if ended == 0 else "CRASHED with %s" % ended)
        self.rooms.pop(room.id, None)

    async def _stop(self, room):
        self.rooms.pop(room.id, None)
        if room.process is not None and room.process.returncode is None:
            with contextlib.suppress(ProcessLookupError):
                room.process.terminate()
            with contextlib.suppress(asyncio.TimeoutError):
                await asyncio.wait_for(room.process.wait(), 5.0)
            if room.process.returncode is None:
                room.process.kill()

    async def close(self):
        await asyncio.gather(*self.stopping, *self.starting, *(self._stop(room) for room in list(self.rooms.values())))

    async def sweep(self):
        while True:
            await asyncio.sleep(5.0)
            for each in (self.calls, self.calls_here, self.wrong_codes, self.wrong_codes_here, self.openings, self.openings_here):
                each.sweep()
            if self.accounts is not None:
                self.accounts.sweep()
            for room in list(self.rooms.values()):
                room.drop_late(time.monotonic())
                # Nobody has a place and nobody is in: whoever opened it never came.
                if not room.seats and not room.here and not room.kept and not room.over:
                    self.log(room, "nobody came")
                    await self._stop(room)

    def log(self, room, text):
        print("[%s] %s" % (room.id, text), flush=True)

    # Connections

    async def serve(self, reader, writer):
        address = str((writer.get_extra_info("peername") or ["?"])[0])
        if sum(self.connections.values()) >= CONNECTIONS_MAX:
            writer.close()
            return
        self.connections[address] = self.connections.get(address, 0) + 1
        try:
            if self.connections[address] <= CONNECTIONS_PER_ADDRESS or is_local(address):
                await self._serve(reader, writer, address)
        except (ConnectionError, asyncio.IncompleteReadError, asyncio.LimitOverrunError, asyncio.TimeoutError, OSError):
            pass
        finally:
            self.connections[address] -= 1
            if self.connections[address] <= 0:
                del self.connections[address]
            writer.close()

    async def _serve(self, reader, writer, address):
        wait = HEAD_TIME
        while True:
            raw = await asyncio.wait_for(reader.readuntil(b"\r\n\r\n"), wait)
            wait = IDLE_TIME
            try:
                method, path, headers = parse_head(raw)
            except ValueError:
                await answer(writer, 400, {"error": "BAD"}, False)
                return
            # Only a proxy on this machine may say who is behind it. It adds the address last.
            who = headers.get("x-forwarded-for", "").split(",")[-1].strip() if is_local(address) else ""
            who = who or address
            if path.startswith("/v1/play/"):
                await self._play(reader, writer, path[len("/v1/play/"):], raw, headers)
                return
            keeps = headers.get("connection", "").lower() != "close"
            try:
                body = await self._read_body(reader, headers)
                if method == "OPTIONS":
                    await answer(writer, 204, None, keeps)
                    continue
                caller = caller_of(headers, body)
                if self.calls_here.is_over(who) or caller and self.calls.is_over(caller):
                    raise Refused(429, "SLOW")
                self.calls_here.count(who)
                if caller:
                    self.calls.count(caller)
                await answer(writer, 200, await self._call(method, path, headers, body, who), keeps)
            except Refused as refused:
                await answer(writer, refused.status, {"error": refused.code}, keeps)
            if not keeps:
                return

    async def _read_body(self, reader, headers):
        if "transfer-encoding" in headers:
            raise ConnectionError
        try:
            length = int(headers.get("content-length", "0"))
        except ValueError:
            raise ConnectionError
        # The rest of the line cannot be trusted after a body that is not read.
        if length < 0 or length > BODY_MAX:
            raise ConnectionError
        if length == 0:
            return {}
        raw = await asyncio.wait_for(reader.readexactly(length), HEAD_TIME)
        try:
            body = json.loads(raw)
            # Half a letter pair, as in "\ud800", is no text: nothing further on could write it.
            json.dumps(body, ensure_ascii=False).encode()
        except ValueError:
            raise Refused(400, "BAD")
        if not isinstance(body, dict):
            raise Refused(400, "BAD")
        return body

    async def _call(self, method, path, headers, body, address):
        if (method, path) == ("GET", "/v1/rooms"):
            return self.list_rooms()
        if (method, path) == ("POST", "/v1/resume"):
            room, _ = self.find_seat(str(body.get("ticket", "")))
            return {"open": room.is_open.is_set(), "party": room.party()}
        if (method, path) == ("POST", "/v1/leave"):
            self.leave(str(body.get("ticket", "")))
            return {}
        if method != "POST" or path not in ("/v1/rooms", "/v1/join"):
            raise Refused(404, "BAD")
        if body.get("version") != self.options.version:
            raise Refused(409, "VERSION")
        user, name = await self._who(headers, body)
        if path == "/v1/rooms":
            return await self.open_room(user, name, address, body.get("public") is True, body.get("map"))
        code = "".join(c for c in str(body.get("code", "")).upper() if c.isalnum())[:CODE_LENGTH]
        return self.join(user, name, address, str(body.get("room", "")), code)

    async def _who(self, headers, body):
        kind, _, token = headers.get("authorization", "").partition(" ")
        if self.accounts is not None and kind.lower() == "bearer" and token.strip():
            return await self.accounts.who(token.strip())
        player = str(body.get("player", ""))[:64]
        if not player:
            raise Refused(400, "BAD")
        return GUEST + player, clean_name(body.get("name", "")) or "?"

    async def _play(self, reader, writer, ticket, raw, headers):
        try:
            room, seat = self.find_seat(ticket)
        except Refused as refused:
            await answer(writer, refused.status, {"error": refused.code}, False)
            return
        if headers.get("upgrade", "").lower() != "websocket":
            await answer(writer, 400, {"error": "BAD"}, False)
            return
        if not room.is_open.is_set():
            await answer(writer, 503, {"error": "BUSY"}, False)
            return
        seat.used = time.monotonic()
        room_reader, room_writer = await asyncio.wait_for(asyncio.open_connection("127.0.0.1", room.port), 10.0)
        try:
            for each in (writer, room_writer):
                each.get_extra_info("socket").setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
                # The room drops a player by how much is waiting for them, so little of it may wait here.
                each.transport.set_write_buffer_limits(high=32 * 1024)
            # The first line is written anew: who this is comes from the ticket, never from the player.
            line = "GET /play?seat=%d&place=%d&name=%s HTTP/1.1\r\n" % (seat.number, seat.place, urllib.parse.quote(seat.name, safe=""))
            room_writer.write(line.encode() + raw.split(b"\r\n", 1)[1])
            ways = {asyncio.create_task(pass_on(reader, room_writer)), asyncio.create_task(pass_on(room_reader, writer))}
            _, left = await asyncio.wait(ways, return_when=asyncio.FIRST_COMPLETED)
            for way in left:
                way.cancel()
            await asyncio.gather(*ways, return_exceptions=True)
        finally:
            room_writer.close()


def caller_of(headers, body):
    """What tells the players behind one address apart: a session, a ticket or a guest's own text. Only its hash is kept."""
    said = headers.get("authorization") or body.get("ticket") or body.get("player")
    return hashlib.sha256(str(said).encode()).hexdigest() if said else ""


async def pass_on(reader, writer):
    while data := await reader.read(64 * 1024):
        writer.write(data)
        await writer.drain()


def parse_head(raw):
    if len(raw) > HEAD_MAX:
        raise ValueError
    lines = raw.decode("latin-1").split("\r\n")
    method, target, version = lines[0].split(" ")
    if not version.startswith("HTTP/1."):
        raise ValueError
    headers = {}
    for line in lines[1:]:
        if line:
            name, colon, value = line.partition(":")
            if not colon:
                raise ValueError
            headers[name.strip().lower()] = value.strip()
    return method, target.partition("?")[0], headers


REASONS = {200: "OK", 204: "No Content", 400: "Bad Request", 401: "Unauthorized", 404: "Not Found", 409: "Conflict",
           429: "Too Many Requests", 502: "Bad Gateway", 503: "Service Unavailable"}


async def answer(writer, status, body, keeps):
    payload = b"" if body is None else json.dumps(body, ensure_ascii=False).encode()
    # The web build calls from another site. No cookies are used, so any site may ask.
    head = ["HTTP/1.1 %d %s" % (status, REASONS.get(status, "Error")), "Content-Type: application/json; charset=utf-8",
            "Cache-Control: no-store", "Access-Control-Allow-Origin: *", "Access-Control-Allow-Headers: Authorization, Content-Type",
            "Access-Control-Allow-Methods: GET, POST, OPTIONS", "Connection: " + ("keep-alive" if keeps else "close")]
    if status != 204:
        head.append("Content-Length: %d" % len(payload))
    writer.write("\r\n".join(head).encode() + b"\r\n\r\n" + payload)
    await writer.drain()


def is_local(address):
    try:
        return ipaddress.ip_address(address).is_loopback
    except ValueError:
        return False


def free_port():
    with socket.socket() as probe:
        probe.bind(("127.0.0.1", 0))
        return probe.getsockname()[1]


def read_from_game(file, pattern):
    """The game's own scripts hold these values, so the two cannot drift apart."""
    found = re.search(pattern, (PROJECT / file).read_text(encoding="utf-8"))
    if found is None:
        raise SystemExit("cannot find %s in %s" % (pattern, file))
    return found.group(1)


def read_options(arguments=None):
    parser = argparse.ArgumentParser(description="Room service of the co-op mode")
    parser.add_argument("--godot", default="godot", help="path of Godot, the version of the project")
    parser.add_argument("--bind", default="127.0.0.1", help="address to listen on; TLS belongs in front of it")
    parser.add_argument("--port", type=int, default=8780)
    parser.add_argument("--rooms", type=int, default=2, help="rooms at once; each takes about 450 MB")
    parser.add_argument("--no-accounts", action="store_true", help="never ask the backend: everybody is a guest")
    parser.add_argument("room_arguments", nargs="*", help="after --: more arguments for every room, such as --wave=5")
    options = parser.parse_args(arguments)
    options.command = [options.godot, "--headless", "--path", str(PROJECT), "res://levels/coop/coop_server.tscn", "--", *options.room_arguments]
    options.version = int(read_from_game("systems/coop/coop_protocol.gd", r"const VERSION := (\d+)"))
    return options


async def run(options):
    accounts = None
    if not options.no_accounts:
        accounts = Accounts(read_from_game("autoload/game_config.gd", r'var backend_url: String = "([^"]+)"'),
                read_from_game("autoload/game_config.gd", r'var backend_public_key: String = "([^"]+)"'))
    service = Service(options, accounts)
    server = await asyncio.start_server(service.serve, options.bind, options.port, limit=HEAD_MAX)
    stop = asyncio.Event()
    with contextlib.suppress(NotImplementedError):
        for each in (signal.SIGTERM, signal.SIGINT):
            asyncio.get_running_loop().add_signal_handler(each, stop.set)
    sweeping = asyncio.create_task(service.sweep())
    print("[rooms] listening on %s:%d, %d rooms, version %d, %s" % (options.bind, options.port, options.rooms, options.version,
            "accounts and guests" if accounts else "guests only"), flush=True)
    try:
        await stop.wait()
    finally:
        sweeping.cancel()
        server.close()
        await service.close()


if __name__ == "__main__":
    with contextlib.suppress(KeyboardInterrupt):
        asyncio.run(run(read_options()))
    sys.exit(0)
