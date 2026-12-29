class_name GameCredits
extends RefCounted
## Everything the Credits screen lists, in order: the team, then every outside asset with its
## author and licence. CREDITS.md at the repo root says the same in text; keep the two together.
## Kevin MacLeod's music is CC BY 4.0, so its lines must keep the exact attribution below.
## CC0 entries need no credit but are listed as thanks. The references section thanks the authors of
## videos the sword effects were modelled on; nothing of theirs is in the game.
##
## Each section: title (locale key) and entries. Each entry: name, by, licence, url (all
## optional except name). The team section has team = true: its entries are cards, role (by) over
## name, and the one with mentor = true heads them. A section with `logos` shows them in one row
## under its title: path, height in pixels, and pixel = true for pixel art drawn without blur. `source` lists the repo folders the entry covers, so a test can check
## that every folder with a licence file is credited.

const CC0 := "CC0 1.0"
const CC_BY_4 := "Creative Commons: By Attribution 4.0 License"
const CC_BY_4_URL := "http://creativecommons.org/licenses/by/4.0/"
const SECTIONS: Array[Dictionary] = [
	{
		"title": &"credits.section.partners",
		"entries": [],
		"logos": [
			{"path": "res://art/credits/uit_logo.png", "height": 140},
			{"path": "res://art/credits/zps_mascot_logo.png", "height": 150, "pixel": true},
			{"path": "res://art/credits/zps_uit_logo.png", "height": 92, "pixel": true},
		],
	},
	{
		"title": &"credits.section.team",
		"team": true,
		"entries": [
			{"name": "Nguyễn Du Lịch", "by": "credits.role.mentor", "mentor": true},
			{"name": "Trần Thị Hoài Ngọc", "by": "credits.role.pm"},
			{"name": "Nguyễn Đức Mạnh", "by": "credits.role.design"},
			{"name": "Nguyễn Trí Kiệt", "by": "credits.role.dev"},
			{"name": "Lê Nguyễn Hữu Khang", "by": "credits.role.ui"},
			{"name": "Vũ Hoàng Kim", "by": "credits.role.art"},
		],
	},
	{
		"title": &"credits.section.music",
		"entries": [
			{"name": "\"Skye Cuillin\"", "by": "Kevin MacLeod (incompetech.com)", "licence": CC_BY_4, "url": CC_BY_4_URL, "source": ["audio/music"]},
			{"name": "\"Morning\"", "by": "Kevin MacLeod (incompetech.com)", "licence": CC_BY_4, "url": CC_BY_4_URL, "source": ["audio/music"]},
			{"name": "\"Silver Blue Light\"", "by": "Kevin MacLeod (incompetech.com)", "licence": CC_BY_4, "url": CC_BY_4_URL, "source": ["audio/music"]},
			{"name": "\"Crusade - Heavy Industry\"", "by": "Kevin MacLeod (incompetech.com)", "licence": CC_BY_4, "url": CC_BY_4_URL, "source": ["audio/music"]},
			{"name": "\"Killers\"", "by": "Kevin MacLeod (incompetech.com)", "licence": CC_BY_4, "url": CC_BY_4_URL, "source": ["audio/music"]},
			{"name": "Music Jingles", "by": "Kenney (www.kenney.nl)", "licence": CC0, "source": ["audio/music"]},
		],
	},
	{
		"title": &"credits.section.sound",
		"entries": [
			{"name": "Impact Sounds, Interface Sounds, Sci-Fi Sounds", "by": "Kenney (www.kenney.nl)", "licence": CC0, "source": ["audio/sfx"]},
			{"name": "Bump", "by": "pyzaist (freesound.org)", "licence": CC0, "source": ["audio/sfx"]},
			{"name": "Slingshot Fly by 2", "by": "saturdaysoundguy (freesound.org)", "licence": CC0, "source": ["audio/sfx"]},
			{"name": "Monster Cry", "by": "Algoto (freesound.org)", "licence": CC0, "source": ["audio/sfx"]},
			{"name": "swosh-22", "by": "qubodup (freesound.org)", "licence": CC0, "source": ["audio/sfx/skills"]},
			{"name": "swoosh-1", "by": "lesaucisson (freesound.org)", "licence": CC0, "source": ["audio/sfx/skills"]},
			{"name": "Fire_Crackle_1", "by": "KieranKeegan (freesound.org)", "licence": CC0, "source": ["audio/sfx/skills"]},
			{"name": "Sword sound 1", "by": "Merrick079 (freesound.org)", "licence": CC0, "source": ["audio/sfx/skills"]},
			{"name": "Rock Smash", "by": "NeoSpica (freesound.org)", "licence": CC0, "source": ["audio/sfx/skills"]},
			{"name": "Fear Riser 2_FX with Verb", "by": "NickSamples (freesound.org)", "licence": CC0, "source": ["audio/sfx/skills"]},
			{"name": "Flying Saucer fly-by_CCW3505", "by": "CCW3505 (freesound.org)", "licence": CC0, "source": ["audio/sfx/skills"]},
			{"name": "sfx_thunder blast", "by": "bajko (freesound.org)", "licence": CC0, "source": ["audio/sfx/skills"]},
			{"name": "Stingers and Stabs 004", "by": "OverlookHotelRecords (freesound.org)", "licence": CC0, "source": ["audio/sfx/skills"]},
			{"name": "Ice breaking/shattering", "by": "IgnasD (opengameart.org)", "licence": CC0, "source": ["audio/sfx/combat"]},
			{"name": "Ice cracking", "by": "timbreknight (freesound.org)", "licence": CC0, "source": ["audio/sfx/combat"]},
			{"name": "Break something (ice/glass/...)", "by": "Aurelon (freesound.org)", "licence": CC0, "source": ["audio/sfx/combat"]},
			{"name": "Ice break", "by": "humanoide9000 (freesound.org)", "licence": CC0, "source": ["audio/sfx/combat"]},
			{"name": "ice grinding cracking freezing designed.wav", "by": "kyles (freesound.org)", "licence": CC0, "source": ["audio/sfx/combat"]},
			{"name": "campfire in the open field 3", "by": "Selector (freesound.org)", "licence": CC0, "source": ["audio/sfx/combat"]},
			{"name": "Fire - Chimney / Stove", "by": "Vrymaa (freesound.org)", "licence": CC0, "source": ["audio/sfx/combat"]},
			{"name": "Jacobs Ladder Climbing Arc", "by": "Qvantor (freesound.org)", "licence": CC0, "source": ["audio/sfx/combat"]},
			{"name": "Welding_Electric Sparks.wav", "by": "weaveofkev (freesound.org)", "licence": CC0, "source": ["audio/sfx/combat"]},
			{"name": "spray.mp3", "by": "BernzSed (freesound.org/s/53413/)", "licence": CC0, "source": ["audio/sfx"]},
		],
	},
	{
		"title": &"credits.section.models",
		"entries": [
			{"name": "KayKit: Adventurers Character Pack", "by": "Kay Lousberg (www.kaylousberg.com)", "licence": CC0, "source": ["contents/assets/characters/commander"]},
			{"name": "KayKit Character Pack: Skeletons", "by": "Kay Lousberg (www.kaylousberg.com)", "licence": CC0, "source": ["contents/assets/characters/enemy and boss"]},
			{"name": "KayKit: Character Animations", "by": "Kay Lousberg (www.kaylousberg.com)", "licence": CC0, "source": ["contents/assets/characters/additional animations"]},
			{"name": "KayKit: Dungeon Remastered", "by": "Kay Lousberg (www.kaylousberg.com)", "licence": CC0, "source": ["contents/assets/environment/kaykit_cave/dungeon"]},
			{"name": "KayKit: Halloween Bits", "by": "Kay Lousberg (www.kaylousberg.com)", "licence": CC0, "source": ["contents/assets/environment/kaykit_cave/halloween"]},
			{"name": "KayKit: Medieval Hexagon Pack", "by": "Kay Lousberg (www.kaylousberg.com)", "licence": CC0, "source": ["contents/assets/environment/kaykit_cave/hexagon"]},
			{"name": "Quaternius: egg, tentacle, cobweb, crystal and mushroom models", "by": "Quaternius (quaternius.com)", "licence": CC0, "source": ["contents/assets/environment/cave_quaternius"]},
			{"name": "Kenney: Castle Kit", "by": "Kenney (www.kenney.nl)", "licence": CC0, "source": ["contents/assets/environment/inferno_kenney/castle"]},
			{"name": "Kenney: Pirate Kit", "by": "Kenney (www.kenney.nl)", "licence": CC0, "source": ["contents/assets/environment/inferno_kenney/pirate"]},
			{"name": "Kenney: Graveyard Kit", "by": "Kenney (www.kenney.nl)", "licence": CC0, "source": ["contents/assets/environment/inferno_kenney/graveyard"]},
			{"name": "Kenney: Nature Kit", "by": "Kenney (www.kenney.nl)", "licence": CC0, "source": ["contents/assets/environment/inferno_kenney/nature"]},
			{"name": "Beetle (Skalbagge)", "by": "OminousDev", "licence": CC_BY_4, "url": "https://sketchfab.com/3d-models/beetle-skalbagge-897058862c6145608b3746a04eaab5cf"},
			{"name": "Toon Mutant Wolf", "by": "Fubbi", "licence": CC_BY_4, "url": "https://sketchfab.com/3d-models/toon-mutant-wolf-7c76969b74584096a824917029a9b1ac"},
			{"name": "Spike Mushroom", "by": "rubinoffalan", "licence": CC_BY_4, "url": "https://sketchfab.com/3d-models/spike-mushroom-ae6e49aabfb34296b2287f2b7591ab27"},
			{"name": "Fire Golem anim", "by": "blam", "licence": CC_BY_4, "url": "https://sketchfab.com/3d-models/fire-golem-anim-6ea1c9466df34210b7f9f9ba8af1141d"},
			{"name": "Slime Fire", "by": "LudaX_75", "licence": CC_BY_4, "url": "https://sketchfab.com/3d-models/slime-fire-cfed43ed2d374142afc241b38f27c35d"},
			{"name": "Drugdör The Golem Animated", "by": "Phons", "licence": CC_BY_4, "url": "https://sketchfab.com/3d-models/drugdor-the-golem-animated-19c1855bdb2c4cdc89da2cfb64da48cf"},
			{"name": "Spider. Low Poly", "by": "cattleya", "licence": CC_BY_4, "url": "https://sketchfab.com/3d-models/spider-low-poly-1029c25a78c543259167cdc72a9ae7a7"},
			{"name": "Rock Monster", "by": "elarix", "licence": CC_BY_4, "url": "https://sketchfab.com/3d-models/rock-monster-e8c6a0ce29e142078d63f8871b943953"},
			{"name": "Rock Golem", "by": "RaySunandar", "licence": CC_BY_4, "url": "https://sketchfab.com/3d-models/rock-golem-acca392dee2a45ffb7038d7a7f073956"},
			{"name": "Cartoony Wasp Animated", "by": "EchoCG", "licence": CC_BY_4, "url": "https://sketchfab.com/3d-models/cartoony-wasp-animated-6aed318656964f929b3cc2e06902ef33"},
			{"name": "Fire and Ice Elemental", "by": "Matthias Degroote (texture by Bert Suffys)", "licence": CC_BY_4, "url": "https://sketchfab.com/3d-models/fire-and-ice-elemental-63bb209abd70430dad8c2bab5caee9a3"},
			{"name": "Batulabapi, el cangrejo samurai", "by": "Damazo26", "licence": CC_BY_4, "url": "https://sketchfab.com/3d-models/batulabapi-el-cangrejo-samurai-bbc242bafcc345b5bd4c7fe8a603c65c"},
			{"name": "Rock Dragon", "by": "drawsgood", "licence": CC_BY_4, "url": "https://sketchfab.com/3d-models/rock-dragon-306e47842dbb412992c755c9877d4197"},
			{"name": "Lava Elemental", "by": "ikreinin (created by Asterman.co.il)", "licence": CC_BY_4, "url": "https://sketchfab.com/3d-models/lava-elemental-193bccb25d544a0a92dcbbaf21d7d75a"},
			{"name": "Chunky knight", "by": "thanhtp", "licence": CC_BY_4, "url": "https://skfb.ly/6CwEJ"},
			{"name": "Winter Monsters Pack", "by": "jakebassmaster (itch.io)", "licence": "Winter Monsters Pack licence", "source": ["contents/assets/characters/rime_monsters"]},
			{"name": "Toon Mutant Wolf", "by": "Fubbi", "licence": CC_BY_4, "url": CC_BY_4_URL, "source": ["art/journey_film"]},
			{"name": "Fire Golem anim", "by": "blam", "licence": CC_BY_4, "url": CC_BY_4_URL, "source": ["art/journey_film"]},
			{"name": "Rock Golem", "by": "RaySunandar", "licence": CC_BY_4, "url": CC_BY_4_URL, "source": ["art/journey_film"]},
			{"name": "Spider. Low Poly", "by": "cattleya", "licence": CC_BY_4, "url": CC_BY_4_URL, "source": ["art/journey_film"]},
			{"name": "Rock Dragon", "by": "drawsgood", "licence": CC_BY_4, "url": CC_BY_4_URL, "source": ["art/journey_film"]},
			{"name": "Kenney: Castle Kit, Graveyard Kit", "by": "Kenney (www.kenney.nl)", "licence": CC0, "source": ["art/journey_film"]},
			{"name": "Ground textures: brown_mud_leaves_01, aerial_grass_rock, cobblestone_floor_08", "by": "Poly Haven (polyhaven.com)", "licence": CC0, "url": "https://polyhaven.com", "source": ["levels/arena_blockout/textures"]},
			{"name": "credits.item.towers_env", "by": "CraftPix (craftpix.net)", "licence": "CraftPix File License", "url": "https://craftpix.net/file-licenses/", "source": ["contents/assets/towers", "contents/assets/house", "contents/assets/fortress", "contents/assets/environment/bush", "contents/assets/environment/stone"]},
			{"name": "credits.item.ai_models", "by": "credits.by.team_ai"},
			{"name": "credits.item.shopkeeper", "by": "credits.by.team_rodin"},
			{"name": "credits.item.shopkeeper_kick", "by": "Mixamo by Adobe (www.mixamo.com)", "url": "https://www.mixamo.com"},
			{"name": "credits.item.rubble", "by": "credits.by.team"},
			{"name": "credits.item.menu_room", "by": "credits.by.team"},
			{"name": "credits.item.arena", "by": "credits.by.team"},
			{"name": "credits.item.boss_swords", "by": "credits.by.team"},
			{"name": "credits.item.hud_art", "by": "credits.by.team_hud_art"},
		],
	},
	{
		"title": &"credits.section.references",
		"entries": [
			{"name": "MF Jones", "by": "Fire Sword After effects (youtube.com/@mfjones3082)"},
			{"name": "Sauce Kim", "by": "Game Effect - Fire Sword 2, Game Effect - Ice Sword (youtube.com/@saucekim2557)"},
			{"name": "Ugur VFX Studios", "by": "UE | Ice Element - Ice Weapons VFX (youtube.com/@UgurVFXstudios)"},
			{"name": "Alexandra Shevchuk", "by": "Unity VFX: Ice Slash (youtube.com/@alexandrashevchuk645)"},
			{"name": "YIJI JEON", "by": "Lightning Sword Combo VFX | Unreal Engine 5 Niagara (youtube.com/@YIJI_VFXARTIST)"},
			{"name": "DoubleCats", "by": "unity vfx pack stylized tornado (youtube.com/@doublecats495)"},
			{"name": "pauthedev", "by": "Ghost Sword Attack Enhanced | Niagara VFX UE5 (youtube.com/@pauthedev)"},
		],
	},
	{
		"title": &"credits.section.font",
		"entries": [
			{"name": "Be Vietnam Pro", "by": "The Be Vietnam Pro Project Authors", "licence": "SIL Open Font License 1.1", "url": "https://github.com/bettergui/BeVietnamPro", "source": ["ui/theme/fonts"]},
			{"name": "Cormorant SC", "by": "The Cormorant Project Authors", "licence": "SIL Open Font License 1.1", "url": "https://github.com/CatharsisFonts/Cormorant", "source": ["ui/theme/fonts"]},
		],
	},
	{
		"title": &"credits.section.tools",
		"entries": [
			{"name": "Godot Engine", "by": "Juan Linietsky, Ariel Manzur and contributors", "licence": "MIT", "url": "https://godotengine.org/license"},
			{"name": "Dialogue Manager 4.2.0", "by": "Nathan Hoad and contributors", "licence": "MIT", "url": "https://github.com/nathanhoad/godot_dialogue_manager", "source": ["addons/dialogue_manager"]},
			{"name": "Blender", "by": "Blender Foundation"},
		],
	},
]


## Folders that hold a licence file and must be covered by some entry's `source`. For tests.
static func credited_sources() -> PackedStringArray:
	var out := PackedStringArray()
	for section in SECTIONS:
		for entry in section.entries:
			for path in entry.get("source", []):
				out.append(path)
	return out
