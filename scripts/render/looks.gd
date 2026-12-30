extends RefCounted
## Appearance tables for NinjaRig. Every character is described by a plain
## dictionary so new enemy types only need a new entry here.

const INK := Color("140c1c")


static func hero(id := "shigure") -> Dictionary:
	match id:
		"homura":
			return {
				"skin": Color("e8b08a"), "body": Color("5a1a22"), "top": Color("8a2630"), "pants": Color("2a1016"),
				"shoe": Color("160a0e"), "hair": Color("3a1418"), "hair_dark": Color("1c080a"), "hair_style": "spiky",
				"eye": Color("ffb13b"), "mask": Color("2a1016"), "scarf": Color("ff9b1a"), "scarf_dark": Color("d9541a"),
				"sash": Color("ffd23a"), "trim": Color("ffd23a"), "weapon": "axe", "bulk": 1.0, "ninja_run": true,
			}
		"tetsu":
			return {
				"skin": Color("c0906c"), "body": Color("3a3a44"), "top": Color("5a5a68"), "pants": Color("2a2a32"),
				"shoe": Color("15151a"), "hair": Color("1a1a1a"), "hair_dark": Color("0a0a0a"), "hair_style": "bald",
				"eye": Color("ffb13b"), "headgear": "helmet", "helmet": Color("6a6a78"), "helmet_dark": Color("3a3a46"),
				"mask": Color("2a2a32"), "scarf": Color("e8a85a"), "scarf_dark": Color("a8682a"),
				"sash": Color("e8a85a"), "trim": Color("c9a23a"), "weapon": "axe", "bulk": 1.32,
			}
		"akari":
			return {
				"skin": Color("e8c0a8"), "body": Color("241a30"), "top": Color("3a2a50"), "pants": Color("181220"),
				"shoe": Color("0c0810"), "hair": Color("16101c"), "hair_dark": Color("08060c"), "hair_style": "long",
				"eye": Color("ff3b5a"), "mask": Color("181220"), "scarf": Color("e05cff"), "scarf_dark": Color("8a2fc0"),
				"sash": Color("e05cff"), "trim": Color("e05cff"), "weapon": "twin", "bulk": 0.92, "ninja_run": true,
			}
		"yuki":
			return {
				"skin": Color("f0d8cc"), "body": Color("dfe9f2"), "top": Color("f4f8fc"), "pants": Color("8fa9c4"),
				"shoe": Color("3a4a66"), "hair": Color("9fd0f0"), "hair_dark": Color("5f9ac8"), "hair_style": "short",
				"eye": Color("3d8bff"), "mask": Color("8fa9c4"), "scarf": Color("6fb8e8"), "scarf_dark": Color("3d7fc0"),
				"sash": Color("3d8bff"), "trim": Color("3d8bff"), "weapon": "greatsword", "bulk": 0.96,
			}
		"raiden":
			return {
				"skin": Color("e6d2c0"), "body": Color("2a2a52"), "top": Color("47478a"), "pants": Color("191934"),
				"shoe": Color("0e0e1e"), "hair": Color("eef0ff"), "hair_dark": Color("a9aed6"), "hair_style": "spiky",
				"eye": Color("b79bff"), "mask": Color("191934"), "scarf": Color("b79bff"), "scarf_dark": Color("7a5cd0"),
				"sash": Color("b79bff"), "trim": Color("eef0ff"), "weapon": "greatsword", "bulk": 1.12,
			}
	return {
		"skin": Color("f3c9a5"), "body": Color("2a3566"), "top": Color("3a4a8c"), "pants": Color("1c2349"),
		"shoe": Color("10142b"), "hair": Color("eef2fa"), "hair_dark": Color("a9b6d2"), "hair_style": "pony",
		"eye": Color("17b3a0"), "mask": Color("1c2349"), "scarf": Color("e23b4e"), "scarf_dark": Color("a3203a"),
		"sash": Color("e23b4e"), "trim": Color("ffd23a"), "weapon": "katana", "bulk": 1.0,
	}


static func clone(id := "shigure") -> Dictionary:
	var l := hero(id)
	l["skin"] = Color("bfe8ff")
	l["hair"] = Color("9fd8ff")
	l["hair_dark"] = Color("5fa8e0")
	l["body"] = Color("27407c")
	l["top"] = Color("3456a0")
	l["pants"] = Color("1a2a55")
	l["scarf"] = Color("59b8ff")
	l["scarf_dark"] = Color("2f7fd0")
	l["sash"] = Color("59b8ff")
	l["mask"] = Color("1a2a55")
	return l


static func enemy(kind: String) -> Dictionary:
	match kind:
		"rogue":
			return {
				"skin": Color("d9ad86"), "body": Color("4b5160"), "top": Color("353a47"), "pants": Color("2a2e38"),
				"shoe": Color("17191f"), "hair": Color("262229"), "hair_dark": Color("131116"), "hair_style": "hood",
				"eye": Color("ff3b3b"), "eye_glow": 0.7, "mask": Color("1f2229"), "hood": Color("2b2f3a"),
				"sash": Color("7a2b2b"), "weapon": "blade", "bulk": 1.0,
			}
		"slinger":
			return {
				"skin": Color("e0b48e"), "body": Color("5b4a78"), "top": Color("40345a"), "pants": Color("2c2440"),
				"shoe": Color("18131f"), "hair": Color("2b2230"), "hair_dark": Color("19131d"), "hair_style": "short",
				"eye": Color("ffd23a"), "eye_glow": 0.5, "mask": Color("2a2238"), "headgear": "kasa",
				"hat": Color("d9b56c"), "hat_dark": Color("9a7a3e"), "sash": Color("c9a23a"), "weapon": "kunai", "bulk": 0.96,
			}
		"crusher":
			return {
				"skin": Color("c0906c"), "body": Color("55684c"), "top": Color("3f5038"), "pants": Color("2c3828"),
				"shoe": Color("192017"), "hair": Color("222222"), "hair_dark": Color("111111"), "hair_style": "bald",
				"eye": Color("ffe14a"), "eye_glow": 0.8, "headgear": "oni", "mask": Color("c23a2e"), "horn": Color("f1e3c4"),
				"sash": Color("3a2a1c"), "weapon": "club", "bulk": 1.34,
			}
		"bomber":
			return {
				"skin": Color("e6b98f"), "body": Color("8a4a2a"), "top": Color("b0622e"), "pants": Color("3a2a26"),
				"shoe": Color("1c1412"), "hair": Color("5a2e1c"), "hair_dark": Color("35190e"), "hair_style": "spiky",
				"eye": Color("ffffff"), "headgear": "goggles", "mask": Color("3a2a26"), "sash": Color("2a2422"),
				"pack": Color("d9c9a0"), "weapon": "", "bulk": 0.92,
			}
		"wraith":
			return {
				"skin": Color("d8c8f0"), "body": Color("4a3a6e"), "top": Color("3a2c58"), "pants": Color("281f40"),
				"shoe": Color("140f22"), "hair": Color("1a1428"), "hair_dark": Color("0c0816"), "hair_style": "hood",
				"eye": Color("c58bff"), "eye_glow": 1.0, "mask": Color("241a3a"), "hood": Color("35284f"),
				"cloak": Color("2c2146"), "cloak_trim": Color("8a5cff"), "sash": Color("8a5cff"), "weapon": "sickle", "bulk": 0.94,
			}
		"bulwark":
			return {
				"skin": Color("d6ab86"), "body": Color("51688c"), "top": Color("7a8fb0"), "pants": Color("2e3c55"),
				"shoe": Color("161c2a"), "hair": Color("2a2a30"), "hair_dark": Color("16161a"), "hair_style": "bald",
				"eye": Color("ffffff"), "headgear": "helmet", "mask": Color("3a4a66"), "helmet": Color("aab8cf"),
				"helmet_dark": Color("6a7890"), "sash": Color("c9a23a"), "weapon": "spear", "shield": true, "bulk": 1.12,
			}
		"crow":
			return {
				"skin": Color("e8d4c0"), "body": Color("17131f"), "top": Color("1f1a2a"), "pants": Color("120f18"),
				"shoe": Color("0a0810"), "hair": Color("14111d"), "hair_dark": Color("050408"), "hair_style": "hood",
				"eye": Color("ff2b2b"), "eye_glow": 1.0, "headgear": "beak", "mask": Color("17131f"), "hood": Color("17131f"),
				"cloak": Color("110e18"), "cloak_trim": Color("8a1c26"), "sash": Color("8a1c26"), "weapon": "katana", "bulk": 1.06,
			}
		"witch":
			return {
				"skin": Color("f6ece4"), "body": Color("f1ece6"), "top": Color("f6f1ea"), "pants": Color("c9262e"),
				"shoe": Color("2a1820"), "hair": Color("1a1220"), "hair_dark": Color("0a0610"), "hair_style": "long",
				"eye": Color("b46bff"), "eye_glow": 0.9, "sash": Color("c9262e"), "trim": Color("c9262e"),
				"cloak": Color("e8e0d8"), "cloak_trim": Color("c9262e"), "sleeves": "wide", "weapon": "", "bulk": 0.92,
			}
		"demon":
			return {
				"skin": Color("c8382e"), "body": Color("a82c26"), "top": Color("7a1e1c"), "pants": Color("2a1a22"),
				"shoe": Color("140c10"), "hair": Color("f2ead8"), "hair_dark": Color("b8a888"), "hair_style": "mane",
				"eye": Color("ffe14a"), "eye_glow": 1.0, "headgear": "oni", "mask": Color("c8382e"), "horn": Color("f1e3c4"),
				"sash": Color("2a1a22"), "trim": Color("ffd23a"), "weapon": "club", "bulk": 1.3,
			}
	return hero()
