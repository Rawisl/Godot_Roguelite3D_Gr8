"""Tests of the room service with a stand-in for the Godot process: python -m unittest tools/coop_rooms/test_rooms.py"""

import asyncio
import json
import sys
import tempfile
import time
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).parent))
import rooms  # noqa: E402

# Prints how it stands like a room, tells every connection the first line it was sent, and follows orders:
# "state {...}" is printed on as its state, "end N" ends it with that code.
FAKE_ROOM = '''
import json, os, socket, sys, threading
port = int(next(a for a in sys.argv if a.startswith("--port=")).split("=")[1])
listener = socket.create_server(("127.0.0.1", port))
print("noise before", flush=True)
print("@room " + json.dumps({"here": [], "kept": [], "wave": 1, "started": False, "over": False}), flush=True)
def serve(line):
    with line:
        head = b""
        while b"\\r\\n\\r\\n" not in head:
            head += line.recv(4096)
        line.sendall(head.split(b"\\r\\n")[0] + b"\\n")
        for order in line.makefile():
            word, _, rest = order.strip().partition(" ")
            if word == "state":
                print("@room " + rest, flush=True)
                line.sendall(b"ok\\n")
            elif word == "end":
                os._exit(int(rest))
            else:
                line.sendall(order.encode())
while True:
    threading.Thread(target=serve, args=(listener.accept()[0],), daemon=True).start()
'''


class RoomServiceTest(unittest.IsolatedAsyncioTestCase):
    login = False
    most = 2

    async def asyncSetUp(self):
        self.folder = tempfile.TemporaryDirectory()
        script = Path(self.folder.name) / "room.py"
        script.write_text(FAKE_ROOM)
        self.options = rooms.read_options(["--no-accounts", "--rooms=%d" % self.most])
        self.options.command = [sys.executable, str(script)]
        self.service = rooms.Service(self.options)
        # Waiting for a room to open is many calls in a moment.
        self.service.calls.most = 100000
        self.service.calls_here.most = 100000
        self.service.log = lambda *_: None
        self.server = await asyncio.start_server(self.service.serve, "127.0.0.1", 0, limit=rooms.HEAD_MAX)
        self.port = self.server.sockets[0].getsockname()[1]

    async def asyncTearDown(self):
        self.server.close()
        await self.service.close()
        await asyncio.gather(*(room.reader for room in self.service.rooms.values()), return_exceptions=True)
        self.folder.cleanup()

    async def raw(self, data):
        reader, writer = await asyncio.open_connection("127.0.0.1", self.port)
        writer.write(data)
        await writer.drain()
        answer = await asyncio.wait_for(reader.read(), 10)
        writer.close()
        return answer

    async def call(self, method, path, body=None, headers=""):
        payload = json.dumps(body).encode() if body is not None else b""
        head = "%s %s HTTP/1.1\r\nHost: x\r\nConnection: close\r\nContent-Length: %d\r\n%s\r\n" % (method, path, len(payload), headers)
        answer = await self.raw(head.encode() + payload)
        head, _, rest = answer.partition(b"\r\n\r\n")
        return int(head.split()[1]), json.loads(rest) if rest else None

    async def open(self, player, public=True, waits=True, **more):
        status, mine = await self.call("POST", "/v1/rooms", {"player": player, "name": player, "public": public, "version": self.options.version, **more})
        if waits and status == 200:
            await self.until_open(mine["ticket"])
        return status, mine

    async def until_open(self, ticket):
        for _ in range(200):
            status, told = await self.call("POST", "/v1/resume", {"ticket": ticket})
            if status != 200 or told["open"]:
                return status
            await asyncio.sleep(0.02)
        self.fail("the room never opened")

    async def join(self, player, **where):
        return await self.call("POST", "/v1/join", {"player": player, "name": player, "version": self.options.version, **where})

    async def listed(self):
        return (await self.call("GET", "/v1/rooms"))[1]["rooms"]

    async def play(self, ticket):
        reader, writer = await asyncio.open_connection("127.0.0.1", self.port)
        writer.write(("GET /v1/play/%s HTTP/1.1\r\nHost: x\r\nUpgrade: websocket\r\n\r\n" % ticket).encode())
        first = (await asyncio.wait_for(reader.readline(), 10)).decode().strip()
        return reader, writer, first

    async def order(self, line, text):
        reader, writer, _ = line
        writer.write(text.encode() + b"\n")
        return await asyncio.wait_for(reader.readline(), 10)

    async def state(self, line, **state):
        await self.order(line, "state " + json.dumps({"here": [], "kept": [], "wave": 1, "started": False, "over": False, **state}))
        await asyncio.sleep(0.1)

    async def test_public_room_is_listed_and_joined_by_a_click(self):
        status, mine = await self.open("An")
        self.assertEqual(status, 200)
        rows = await self.listed()
        self.assertEqual([(row["name"], row["players"], row["places"]) for row in rows], [("An", 1, rooms.PLACES)])
        status, theirs = await self.join("Binh", room=rows[0]["id"])
        self.assertEqual(status, 200)
        self.assertNotEqual(mine["ticket"], theirs["ticket"])
        self.assertEqual((await self.listed())[0]["players"], 2)

    async def test_a_room_keeps_the_map_it_was_opened_on(self):
        _, mine = await self.open("An", map="cave")
        self.assertEqual(mine["map"], "cave")
        self.assertEqual([row["map"] for row in await self.listed()], ["cave"])
        for wrong in ("no such map", 7, ["cave"], None):
            self.assertEqual((await self.open("Binh", map=wrong))[1]["map"], rooms.MAPS[0])

    async def test_the_game_knows_as_many_places_and_the_same_maps(self):
        self.assertEqual(int(rooms.read_from_game("systems/coop/coop_server.gd", r"const PLAYERS_MAX := (\d+)")), rooms.PLACES)
        named = rooms.read_from_game("systems/coop/coop_maps.gd", r"const ALL: Array\[StringName\] = \[([^\]]+)\]").split(",")
        ids = [rooms.read_from_game("common/game_mode_data.gd", r'const %s := &"(\w+)"' % name.strip().split(".")[1]) for name in named]
        self.assertEqual(tuple(ids), rooms.MAPS)

    async def test_private_room_is_hidden_and_opens_by_code_only(self):
        _, mine = await self.open("An", public=False)
        self.assertEqual(await self.listed(), [])
        self.assertEqual(await self.join("Binh", room=next(iter(self.service.rooms))), (404, {"error": "GONE"}))
        self.assertEqual((await self.join("Binh", code=" %s-%s " % (mine["code"][:3].lower(), mine["code"][3:])))[0], 200)

    async def test_the_list_never_shows_a_code(self):
        _, mine = await self.open("An")
        self.assertNotIn(mine["code"], json.dumps((await self.call("GET", "/v1/rooms"))[1]))

    async def test_two_at_once_for_the_last_place(self):
        await self.open("An")
        room = (await self.listed())[0]["id"]
        for i in range(rooms.PLACES - 2):
            self.assertEqual((await self.join("Early%d" % i, room=room))[0], 200)
        answers = await asyncio.gather(self.join("Binh", room=room), self.join("Chi", room=room))
        self.assertEqual(sorted(answer[0] for answer in answers), [200, 409])
        self.assertIn({"error": "FULL"}, [answer[1] for answer in answers])

    async def test_ticket_leads_to_its_room_under_the_right_name(self):
        _, mine = await self.open("An & Bé")
        line = await self.play(mine["ticket"])
        self.assertEqual(line[2], "GET /play?seat=1&place=0&name=An%20%26%20B%C3%A9 HTTP/1.1")
        self.assertEqual(await self.order(line, "hello"), b"hello\n")
        line[1].close()

    async def test_the_player_cannot_name_their_own_place(self):
        _, mine = await self.open("An")
        line = await self.play(mine["ticket"] + "?place=4&seat=9")
        self.assertEqual(line[2], "GET /play?seat=1&place=0&name=An HTTP/1.1")
        line[1].close()

    async def test_each_place_is_held_until_it_is_given_up(self):
        _, mine = await self.open("An")
        _, binh = await self.join("Binh", code=mine["code"])
        _, chi = await self.join("Chi", code=mine["code"])
        self.assertEqual([mine["place"], binh["place"], chi["place"]], [0, 1, 2])
        await self.call("POST", "/v1/leave", {"ticket": binh["ticket"]})
        _, dung = await self.join("Dung", code=mine["code"])
        self.assertEqual(dung["place"], 1, "the free colour goes to who comes next")
        self.assertEqual([(each["place"], each["name"]) for each in dung["party"]], [(0, "An"), (2, "Chi"), (1, "Dung")],
                "the others keep theirs, told in the order they came")
        _, again = await self.join("Chi", code=mine["code"])
        self.assertEqual(again["place"], 2)

    async def test_a_kept_place_is_not_given_away(self):
        _, mine = await self.open("An")
        _, binh = await self.join("Binh", code=mine["code"])
        line = await self.play(mine["ticket"])
        await self.state(line, here=[1], kept=[2])
        _, chi = await self.join("Chi", code=mine["code"])
        self.assertEqual(chi["place"], 2)
        self.assertEqual([each["name"] for each in chi["party"]], ["An", "Chi"], "who has lost the line is not in the room")
        _, again = await self.join("Binh", code=mine["code"])
        self.assertEqual((again["ticket"], again["place"]), (binh["ticket"], 1))
        line[1].close()

    async def test_who_has_a_place_is_told_before_they_are_in(self):
        started = asyncio.Event()
        real = self.service._start

        async def late(room):
            await started.wait()
            await real(room)

        with mock.patch.object(self.service, "_start", late):
            _, mine = await self.open("An", waits=False)
            self.assertEqual(mine["party"], [{"place": 0, "name": "An", "in": False}])
            _, theirs = await self.join("Binh", code=mine["code"])
            _, told = await self.call("POST", "/v1/resume", {"ticket": mine["ticket"]})
            self.assertEqual(told, {"open": False, "party": [{"place": 0, "name": "An", "in": False}, {"place": 1, "name": "Binh", "in": False}]})
            self.assertEqual(theirs["party"], told["party"])
            self.assertNotIn(theirs["ticket"], json.dumps(told))
            started.set()
            self.assertEqual(await self.until_open(mine["ticket"]), 200)
        line = await self.play(mine["ticket"])
        await self.state(line, here=[1])
        _, told = await self.call("POST", "/v1/resume", {"ticket": theirs["ticket"]})
        self.assertEqual([each["in"] for each in told["party"]], [True, False])
        line[1].close()

    async def test_wrong_ticket_reaches_no_room(self):
        await self.open("An")
        self.assertIn("404", (await self.play("nonsense"))[2])
        self.assertEqual((await self.call("POST", "/v1/resume", {"ticket": "nonsense"}))[0], 404)

    async def test_place_is_kept_for_a_broken_line_and_freed_by_leaving(self):
        _, mine = await self.open("An")
        line = await self.play(mine["ticket"])
        await self.state(line, here=[1])
        await self.state(line, kept=[1])
        self.assertEqual((await self.call("POST", "/v1/resume", {"ticket": mine["ticket"]}))[0], 200)
        _, again = await self.join("An", code=mine["code"])
        self.assertEqual(again["ticket"], mine["ticket"], "the same player gets the old place back")
        await self.state(line, here=[1])
        await self.state(line)
        self.assertEqual((await self.call("POST", "/v1/resume", {"ticket": mine["ticket"]}))[0], 404)
        line[1].close()

    async def test_room_that_is_over_takes_nobody(self):
        _, mine = await self.open("An")
        room = (await self.listed())[0]["id"]
        line = await self.play(mine["ticket"])
        await self.state(line, here=[1], over=True, wave=7, started=True)
        self.assertEqual(await self.listed(), [])
        self.assertEqual((await self.join("Binh", room=room))[1], {"error": "GONE"})
        self.assertEqual((await self.join("Binh", code=mine["code"]))[1], {"error": "GONE"})
        line[1].close()

    async def test_room_goes_with_its_process(self):
        for ends_with in (0, 1):
            _, mine = await self.open("An")
            line = await self.play(mine["ticket"])
            line[1].write(b"end %d\n" % ends_with)
            self.assertEqual(await asyncio.wait_for(line[0].read(), 10), b"", "the players hear of it")
            await asyncio.sleep(0.2)
            self.assertEqual(await self.listed(), [])
            self.assertEqual((await self.call("POST", "/v1/resume", {"ticket": mine["ticket"]}))[1], {"error": "GONE"})

    async def test_rooms_do_not_touch_each_other(self):
        _, a = await self.open("An")
        _, b = await self.open("Binh")
        self.assertEqual(await self.open("Chi"), (503, {"error": "BUSY"}))
        line_a, line_b = await self.play(a["ticket"]), await self.play(b["ticket"])
        line_a[1].write(b"end 1\n")
        await asyncio.sleep(0.3)
        self.assertEqual(await self.order(line_b, "still here"), b"still here\n")
        self.assertEqual([row["name"] for row in await self.listed()], ["Binh"])
        line_b[1].close()

    async def test_one_player_holds_one_place(self):
        _, first = await self.open("An")
        line = await self.play(first["ticket"])
        await self.state(line, here=[1])
        self.assertEqual((await self.open("An"))[1], {"error": "ELSEWHERE"})
        await self.state(line, kept=[1])
        self.assertEqual((await self.open("An"))[0], 200, "a place left by a broken line is given up")
        line[1].close()

    async def test_guessing_codes_is_stopped(self):
        await self.open("An", public=False)
        statuses = [(await self.join("Mallory%d" % i, code="AAAAA%d" % (i % 8 + 2)))[0] for i in range(62)]
        self.assertEqual(statuses[:60], [404] * 60)
        self.assertEqual(statuses[60:], [429, 429], "new names do not help")
        statuses = [(await self.join("Eve", code="AAAAA2"))[0] for _ in range(2)]
        self.assertEqual(statuses, [429] * 2)

    async def test_odd_letters_are_a_wrong_code(self):
        await self.open("An", public=False)
        for odd in ["\u00e9\u00e9\u00e9\u00e9\u00e9\u00e9", "\u0661\u0662\u0663\u0664\u0665\u0666"]:
            self.assertEqual(await self.join("Binh", code=odd), (404, {"error": "CODE"}))
        self.assertEqual(await self.call("POST", "/v1/resume", {"ticket": "\u00e9"}), (404, {"error": "GONE"}))
        self.assertEqual((await self.call("POST", "/v1/resume", {"ticket": "\ud800"}))[0], 400)
        statuses = [(await self.join("Binh", code="\u00e9"))[0] for _ in range(9)]
        self.assertEqual(statuses, [404] * 8 + [429], "each of them counts as a guess")

    async def test_one_player_has_fewer_guesses(self):
        statuses = [(await self.join("Mallory", code="AAAAA2"))[0] for _ in range(11)]
        self.assertEqual(statuses, [404] * 10 + [429])

    async def test_many_players_share_an_address(self):
        self.service.calls = rooms.Rate(5, 60.0)
        for i in range(8):
            for _ in range(5):
                self.assertEqual((await self.join("Player%d" % i, room="none"))[0], 404)
        self.assertEqual((await self.join("Player0", room="none"))[1], {"error": "SLOW"}, "one who asks too often waits")
        self.assertEqual((await self.join("Somebody", room="none"))[0], 404, "the others behind the address do not")
        self.assertEqual((await self.call("GET", "/v1/rooms"))[0], 200)
        self.service.calls_here = rooms.Rate(0, 60.0)
        self.assertEqual((await self.call("GET", "/v1/rooms"))[0], 429, "the address has its limit as well")

    async def test_opening_rooms_is_limited_for_an_address(self):
        self.options.command = [sys.executable, "-c", ""]
        statuses = [(await self.open("Guest%d" % i))[0] for i in range(14)]
        self.assertEqual(statuses, [200] * 12 + [429] * 2)

    async def test_other_version_is_told_so(self):
        self.assertEqual((await self.open("An", version=1))[1], {"error": "VERSION"})

    async def test_late_ticket_frees_the_place(self):
        await self.open("An")
        room = next(iter(self.service.rooms.values()))
        await self.join("Binh", room=room.id)
        room.drop_late(time.monotonic() + rooms.TICKET_TIME + 1)
        self.assertEqual(len(room.seats), 0)

    async def test_room_that_does_not_start(self):
        self.options.command = [sys.executable, "-c", "print('no')"]
        _, mine = await self.open("An", waits=False)
        self.assertEqual(await self.until_open(mine["ticket"]), 404, "who waits in it hears that it is gone")
        self.assertEqual(self.service.places_free(), self.most)
        self.options.command = [str(Path(self.folder.name) / "no such program")]
        _, mine = await self.open("An", waits=False)
        self.assertEqual(await self.until_open(mine["ticket"]), 404)
        self.assertEqual(self.service.places_free(), self.most)

    async def test_a_room_is_there_before_its_process(self):
        started = asyncio.Event()
        real = self.service._start

        async def late(room):
            await started.wait()
            await real(room)

        with mock.patch.object(self.service, "_start", late):
            _, mine = await self.open("An", waits=False)
            self.assertEqual((mine["open"], mine["mine"], mine["owner"]), (False, True, "An"))
            row = (await self.listed())[0]
            _, theirs = await self.join("Binh", room=row["id"])
            self.assertEqual((theirs["open"], theirs["mine"], theirs["owner"]), (False, False, "An"))
            self.assertIn("503", (await self.play(mine["ticket"]))[2], "nobody goes in yet")
            room = self.service.rooms[row["id"]]
            room.drop_late(time.monotonic() + rooms.TICKET_TIME + 1)
            self.assertEqual(len(room.seats), 2, "nor is late")
            started.set()
            self.assertEqual(await self.until_open(mine["ticket"]), 200)
        line = await self.play(theirs["ticket"])
        self.assertIn("seat=2", line[2])
        line[1].close()

    async def test_leaving_before_going_in_closes_an_empty_room(self):
        for waits in (True, False):
            _, mine = await self.open("An", waits=waits)
            _, theirs = await self.join("Binh", code=mine["code"])
            self.assertEqual(await self.call("POST", "/v1/leave", {"ticket": mine["ticket"]}), (200, {}))
            self.assertEqual((await self.listed())[0]["players"], 1, "the other still has a place")
            await self.call("POST", "/v1/leave", {"ticket": theirs["ticket"]})
            self.assertEqual(self.service.places_free(), self.most)
            await asyncio.wait_for(asyncio.gather(*self.service.stopping, *self.service.starting), 10)

    async def test_who_is_in_is_not_put_out_by_a_call(self):
        _, mine = await self.open("An")
        line = await self.play(mine["ticket"])
        await self.state(line, here=[1])
        await self.call("POST", "/v1/leave", {"ticket": mine["ticket"]})
        self.assertEqual((await self.call("POST", "/v1/resume", {"ticket": mine["ticket"]}))[0], 200)
        line[1].close()

    async def test_bad_requests(self):
        for data in (b"nonsense\r\n\r\n", b"GET / HTTP/1.1\r\nbroken\r\n\r\n"):
            self.assertIn(b"400", await self.raw(data))
        self.assertEqual(await self.raw(b"POST /v1/rooms HTTP/1.1\r\nContent-Length: 99999999\r\n\r\n"), b"")
        self.assertEqual(await self.raw(b"POST /v1/rooms HTTP/1.1\r\nContent-Length: -5\r\n\r\n"), b"")
        self.assertIn(b"BAD", await self.raw(b"POST /v1/rooms HTTP/1.1\r\nConnection: close\r\nContent-Length: 2\r\n\r\n[]"))
        self.assertEqual((await self.call("GET", "/etc/passwd"))[0], 404)
        self.assertEqual((await self.call("GET", "/v1/rooms"))[0], 200, "and it still answers")

    async def test_names_are_cleaned(self):
        self.assertEqual(rooms.clean_name("  a\n\tb\u202e  c" + "x" * 30), "ab cxxxxxxxxxxxx")
        self.assertEqual(rooms.clean_name("Cáo Đỏ"), "Cáo Đỏ")

    async def test_accounts_name_the_player(self):
        accounts = rooms.Accounts("https://backend.invalid", "key")
        self.service.accounts = accounts
        self.assertEqual((await self.open("An"))[1]["name"], "An", "a guest plays as well")
        self.assertTrue((await self.listed())[0]["guest"])
        with mock.patch.object(accounts, "_ask", return_value=("user-1", "Real Name")) as ask:
            for _ in range(2):
                status, mine = await self.call("POST", "/v1/rooms", {"name": "Fake", "player": "x", "public": True, "version": self.options.version},
                        "Authorization: Bearer secret-token\r\n")
                self.assertEqual((status, mine["name"]), (200, "Real Name"))
            self.assertEqual(ask.call_count, 1, "asked once, then remembered")
        self.assertEqual(sorted(row["guest"] for row in await self.listed()), [False, True])
        with mock.patch.object(accounts, "_ask", side_effect=rooms.Refused(401, "LOGIN")):
            self.assertEqual((await self.call("POST", "/v1/rooms", {"name": "x", "player": "x", "version": self.options.version},
                    "Authorization: Bearer stale\r\n"))[1], {"error": "LOGIN"}, "a stale session is told so")
        self.assertNotIn("secret-token", str(accounts.known))


if __name__ == "__main__":
    unittest.main()
