class_name NpcLooks
extends RefCounted
## What each kind of person in the basin looks like, and the painted meshes
## for their body parts. Parts are built in their pivot's space so NpcFigure
## can move them: legs hang from the hip (y 0 down to the feet at -0.92), the
## torso rises from the hip to the neck, the head sits on the neck, arms hang
## from the shoulder and forearms from the elbow. Everything faces -Z.

const NAMES: PackedStringArray = ["ranger", "outfitter", "old_woman", "hermit", "hiker", "pilot",
	"geologist", "suit", "young_man", "injured"]

const DEFAULT := {
	"skin": Color("d8ac8c"), "hair": Color("5a3a24"), "hair_style": "short", "beard": "",
	"shirt": Color("8a8a7a"), "jacket": Color(0, 0, 0, 0), "pants": Color("4e5266"), "boots": Color("4a3626"),
	"hat": "", "hat_color": Color("6a4a2e"), "plaid": false, "vest": false, "tie": false, "badge": false,
	"backpack": false, "apron": false, "skirt": false, "coat": false, "hood": false, "fur_collar": false,
	"bloody": false, "belt": Color("3a2a1e"), "scale": Vector3.ONE, "hunch": 0.0, "seated": false,
}

const UPPER_ARM := 0.29
const FOREARM := 0.25
const LEG := 0.92


## The look's settings (DEFAULT overridden by the look); unknown looks are
## hikers.
static func look(look_name: String) -> Dictionary:
	var out := DEFAULT.duplicate()
	out.merge(_overrides(look_name if look_name in NAMES else "hiker"), true)
	out["name"] = look_name if look_name in NAMES else "hiker"
	return out


static func _overrides(look_name: String) -> Dictionary:
	match look_name:
		"ranger":
			return {"skin": Color("d0a080"), "hair": Color("4a3226"), "shirt": Color("b8a070"), "pants": Color("4e563a"),
				"hat": "campaign", "hat_color": Color("8a6a42"), "badge": true}
		"outfitter":
			return {"skin": Color("c88a68"), "hair": Color("6a5a4a"), "beard": "full", "shirt": Color("a83228"),
				"plaid": true, "pants": Color("3e4a62"), "boots": Color("5a3a24"), "hat": "cowboy",
				"hat_color": Color("6a4a2e"), "scale": Vector3(1.12, 1.03, 1.12)}
		"old_woman":
			return {"skin": Color("dcb49a"), "hair": Color("b8b4ac"), "hair_style": "bun", "shirt": Color("e6dcc8"),
				"jacket": Color("6a7a5a"), "pants": Color("5a4a56"), "skirt": true, "apron": true,
				"boots": Color("4a3a2e"), "scale": Vector3(0.95, 0.93, 0.95), "hunch": 0.14}
		"hermit":
			return {"skin": Color("b88a68"), "hair": Color("5e5852"), "hair_style": "long", "beard": "long",
				"shirt": Color("5a4a3a"), "jacket": Color("5a4a3a"), "coat": true, "pants": Color("4a4236"),
				"boots": Color("3a2e24"), "hat": "fur", "hat_color": Color("6e5a42"), "hunch": 0.08}
		"hiker":
			return {"skin": Color("e0b090"), "hair": Color("6a4a2a"), "shirt": Color("4a7a9a"), "pants": Color("6e6a58"),
				"boots": Color("6a4a32"), "hat": "cap", "hat_color": Color("3a5a8a"), "backpack": true}
		"pilot":
			return {"skin": Color("c89474"), "hair": Color("3a2a20"), "shirt": Color("b8b0a0"), "jacket": Color("6a4a32"),
				"fur_collar": true, "pants": Color("6a6a52"), "boots": Color("2e2a26"), "hat": "headset",
				"hat_color": Color("3a3a3a")}
		"geologist":
			return {"skin": Color("d4a484"), "hair": Color("8a6a3a"), "shirt": Color("4a6a8a"), "vest": true,
				"pants": Color("3e4a62"), "boots": Color("8a5a2e"), "hat": "hard_hat", "hat_color": Color("f0eee6")}
		"suit":
			return {"skin": Color("d8b090"), "hair": Color("2e2622"), "shirt": Color("eae6e0"), "jacket": Color("2a2c34"),
				"tie": true, "pants": Color("2a2c34"), "boots": Color("1a1a1a"), "belt": Color("1a1a1a")}
		"young_man":
			return {"skin": Color("e0b896"), "hair": Color("6a4a2a"), "shirt": Color("5a6a7a"), "hood": true,
				"pants": Color("3e4a62"), "boots": Color("c8c4bc"), "hat": "cap_back", "hat_color": Color("a83a2a"),
				"scale": Vector3(0.88, 1.04, 0.9)}
		"injured":
			return {"skin": Color("d8ac8c"), "hair": Color("5a3a24"), "shirt": Color("dcd4c4"), "bloody": true,
				"pants": Color("3e4a62"), "boots": Color("5a4030"), "seated": true}
	return {}


static func _sleeve(l: Dictionary) -> Color:
	var jacket: Color = l["jacket"]
	return jacket if jacket.a > 0.0 else l["shirt"]


# --- Legs --------------------------------------------------------------------

## Hips, legs and boots hanging from the hip pivot; skirts, long coats and
## aprons hang here too.
static func legs(l: Dictionary) -> ArrayMesh:
	var k := MeshKit.new(301)
	var pants: Color = l["pants"]
	var leg_color := Color("c8a890") if l["skirt"] else pants
	for side: float in [-1.0, 1.0]:
		var hip := Vector3(side * 0.095, -0.02, 0.0)
		var knee := Vector3(side * 0.1, -0.47, -0.015)
		var ankle := Vector3(side * 0.095, -0.85, 0.01)
		k.cyl_between(hip, knee, 0.085, 0.062, 8, pants if not l["skirt"] else leg_color)
		k.cyl_between(knee, ankle, 0.062, 0.046, 8, leg_color)
		k.blob(MeshKit.xf(knee), Vector3(0.063, 0.05, 0.063), leg_color, 0)
		_boot(k, Vector3(side * 0.095, -LEG, 0.0), l["boots"])
	if l["bloody"]:
		k.blob(MeshKit.xf(Vector3(0.1, -0.3, -0.07)), Vector3(0.05, 0.08, 0.03), Color("6a1e18"), 0)
	k.blob(MeshKit.xf(Vector3(0, -0.04, 0)), Vector3(0.165, 0.11, 0.11), pants, 1)
	if l["skirt"]:
		var skirt := PackedVector2Array([Vector2(0.25, -0.74), Vector2(0.22, -0.4), Vector2(0.175, -0.08), Vector2(0.16, 0.02)])
		k.lathe(MeshKit.xf(Vector3.ZERO, Vector3.ZERO, Vector3(1, 1, 0.75)), skirt, 12, pants)
	if l["coat"]:
		_coat_tails(k, l["jacket"])
	if l["apron"]:
		k.use(MeshKit.CLOTH)
		k.quad_facing(Vector3(-0.17, 0.0, -0.13), Vector3(0.17, 0.0, -0.13), Vector3(0.2, -0.58, -0.2), Vector3(-0.2, -0.58, -0.2),
			Color("d8ccb0"), Vector3.FORWARD)
		k.use(MeshKit.SOLID)
	return k.commit()


static func _boot(k: MeshKit, at: Vector3, color: Color) -> void:
	k.box(MeshKit.xf(at + Vector3(0, 0.07, 0.0)), Vector3(0.1, 0.14, 0.14), color)
	k.box(MeshKit.xf(at + Vector3(0, 0.045, -0.08)), Vector3(0.1, 0.09, 0.14), color)
	k.box(MeshKit.xf(at + Vector3(0, 0.012, -0.03)), Vector3(0.11, 0.025, 0.26), color.darkened(0.35))


## The hermit's long, ragged coat tails, in two layers.
static func _coat_tails(k: MeshKit, color: Color) -> void:
	var outer := PackedVector2Array([Vector2(0.235, -0.66), Vector2(0.215, -0.35), Vector2(0.185, -0.05), Vector2(0.175, 0.02)])
	k.lathe(MeshKit.xf(Vector3.ZERO, Vector3.ZERO, Vector3(1, 1, 0.78)), outer, 10, color, PackedColorArray(), false,
		func(ring: int, side: int) -> Color: return color.darkened(0.12) if (ring + side) % 3 == 0 else color)
	var inner := PackedVector2Array([Vector2(0.25, -0.42), Vector2(0.23, -0.2), Vector2(0.2, 0.0)])
	k.lathe(MeshKit.xf(Vector3(0, 0.02, 0), Vector3(0, 18, 0), Vector3(1, 1, 0.8)), inner, 9, color.lightened(0.08), PackedColorArray(), false)
	k.use(MeshKit.CLOTH)
	for i in 7:
		var ang := TAU * i / 7.0 + 0.3
		var d := Vector3(cos(ang), 0, sin(ang) * 0.78)
		var top := d * 0.235 + Vector3(0, -0.64, 0)
		var w := Vector3(-d.z, 0, d.x) * 0.06
		k.tri_facing(top - w, top + w, top + d * 0.02 + Vector3(0, -0.09 - (i % 3) * 0.03, 0), color.darkened(0.15), d)
	k.use(MeshKit.SOLID)


# --- Torso -------------------------------------------------------------------

## Chest and belly from the hip pivot up to the neck, with whatever the look
## wears over them.
static func torso(l: Dictionary) -> ArrayMesh:
	var k := MeshKit.new(302)
	var profile := PackedVector2Array([Vector2(0.155, -0.03), Vector2(0.165, 0.1), Vector2(0.158, 0.22),
		Vector2(0.18, 0.36), Vector2(0.195, 0.45), Vector2(0.16, 0.52), Vector2(0.06, 0.565)])
	var t := MeshKit.xf(Vector3.ZERO, Vector3.ZERO, Vector3(1, 1, 0.64))
	k.lathe(t, profile, 14, _sleeve(l), PackedColorArray(), true, _torso_colors(l))
	k.cyl(MeshKit.xf(Vector3(0, 0.5, 0)), 0.052, 0.048, 0.1, 8, l["skin"])
	k.band(t * MeshKit.xf(Vector3(0, 0.03, 0)), 0.162, 0.05, 14, l["belt"])
	_torso_front(k, l)
	if l["backpack"]:
		_backpack(k)
	if l["hood"]:
		k.blob(MeshKit.xf(Vector3(0, 0.53, 0.1), Vector3(-20, 0, 0)), Vector3(0.14, 0.07, 0.09), l["shirt"], 1)
		k.box(MeshKit.xf(Vector3(0, 0.12, -0.105)), Vector3(0.2, 0.1, 0.02), Color(l["shirt"]).darkened(0.1))
	if l["fur_collar"]:
		k.band(MeshKit.xf(Vector3(0, 0.53, 0.0), Vector3.ZERO, Vector3(1, 1, 0.8)), 0.1, 0.06, 10, Color("c8b89a"))
		k.blob(MeshKit.xf(Vector3(0, 0.535, 0.02)), Vector3(0.12, 0.04, 0.1), Color("c8b89a"), 1, 0.15)
	return k.commit()


## Per-quad color for the torso lathe: plaid, a hi-vis vest, a bloodied
## shirt, or plain.
static func _torso_colors(l: Dictionary) -> Callable:
	var base := _sleeve(l)
	if l["plaid"]:
		return func(ring: int, side: int) -> Color:
			var dark := Color("2e1e1a")
			var a := ring % 2 == 0
			var b := (side / 2) % 2 == 0
			return dark if a and b else (base.darkened(0.3) if a or b else base)
	if l["vest"]:
		return func(ring: int, side: int) -> Color:
			if ring == 3:
				return Color("c8ccd0")
			var front := side == 10
			return l["shirt"] if front or ring == 0 or ring >= 5 else Color("e8e040")
	if l["bloody"]:
		return func(ring: int, side: int) -> Color:
			if (ring == 1 and (side == 10 or side == 11)) or (ring == 2 and side == 12):
				return Color("7a1a14")
			if (ring == 2 and side == 11) or (ring == 3 and side == 4):
				return Color("a85048")
			return base
	return Callable()


static func _torso_front(k: MeshKit, l: Dictionary) -> void:
	var shirt: Color = l["shirt"]
	var jacket: Color = l["jacket"]
	if jacket.a > 0.0 and not l["coat"]:
		# Open front showing the shirt.
		k.box(MeshKit.xf(Vector3(0, 0.3, -0.112)), Vector3(0.09, 0.42, 0.02), shirt)
	if l["tie"]:
		var v := PackedVector2Array([Vector2(-0.06, 0.52), Vector2(0.06, 0.52), Vector2(0.0, 0.34)])
		k.prism(MeshKit.xf(Vector3(0, 0, -0.118)), v, 0.01, shirt)
		k.box(MeshKit.xf(Vector3(0, 0.36, -0.125), Vector3(0, 0, 0)), Vector3(0.04, 0.26, 0.012), Color("7a2228"))
		k.box(MeshKit.xf(Vector3(0, 0.49, -0.126)), Vector3(0.035, 0.03, 0.014), Color("6a1a20"))
	if l["badge"]:
		k.box(MeshKit.xf(Vector3(-0.08, 0.4, -0.118)), Vector3(0.04, 0.05, 0.012), Color("d8b040"))
		k.box(MeshKit.xf(Vector3(0.08, 0.38, -0.118)), Vector3(0.07, 0.07, 0.01), Color(l["shirt"]).darkened(0.12))
	if l["apron"]:
		k.use(MeshKit.CLOTH)
		k.quad_facing(Vector3(-0.12, 0.34, -0.118), Vector3(0.12, 0.34, -0.118), Vector3(0.17, 0.0, -0.12),
			Vector3(-0.17, 0.0, -0.12), Color("d8ccb0"), Vector3.FORWARD)
		k.use(MeshKit.SOLID)
	if l["bloody"]:
		# Torn open over the ribs, blood soaked through around it.
		k.blob(MeshKit.xf(Vector3(0.07, 0.25, -0.1)), Vector3(0.05, 0.07, 0.02), Color("8a3a2e"), 0)
		k.blob(MeshKit.xf(Vector3(0.03, 0.15, -0.1)), Vector3(0.06, 0.05, 0.02), Color("6a1a14"), 0)
		k.blob(MeshKit.xf(Vector3(-0.06, 0.34, -0.11)), Vector3(0.03, 0.04, 0.015), Color("7a1a14"), 0)
	if l["coat"]:
		k.box(MeshKit.xf(Vector3(0, 0.05, -0.1)), Vector3(0.3, 0.05, 0.04), Color("3a3228"))


static func _backpack(k: MeshKit) -> void:
	var red := Color("a83a2a")
	k.box(MeshKit.xf(Vector3(0, 0.3, 0.2)), Vector3(0.3, 0.46, 0.18), red)
	k.box(MeshKit.xf(Vector3(0, 0.16, 0.3)), Vector3(0.24, 0.16, 0.06), red.darkened(0.15))
	k.cyl(MeshKit.xf(Vector3(0, 0.56, 0.2), Vector3(0, 0, 90)), 0.06, 0.06, 0.3, 8, Color("4a5a3a"))
	for side: float in [-1.0, 1.0]:
		k.box(MeshKit.xf(Vector3(side * 0.1, 0.33, -0.098), Vector3(0, 0, side * -4.0)), Vector3(0.04, 0.38, 0.012), Color("2e2e2e"))


# --- Arms --------------------------------------------------------------------

## Upper arm hanging from the shoulder pivot.
static func upper_arm(l: Dictionary) -> ArrayMesh:
	var k := MeshKit.new(303)
	var c := _sleeve(l)
	k.blob(MeshKit.xf(Vector3(-0.0, -0.02, 0)), Vector3(0.058, 0.06, 0.058), c, 1)
	k.cyl_between(Vector3(0, -0.01, 0), Vector3(0, -UPPER_ARM, 0), 0.056, 0.048, 8, c)
	if l["plaid"]:
		k.band(MeshKit.xf(Vector3(0, -0.12, 0)), 0.057, 0.04, 8, Color("2e1e1a"))
		k.band(MeshKit.xf(Vector3(0, -0.22, 0)), 0.053, 0.04, 8, Color("2e1e1a"))
	if l["vest"]:
		k.blob(MeshKit.xf(Vector3(0, -0.03, 0)), Vector3(0.064, 0.055, 0.064), Color("e8e040"), 0)
	return k.commit()


## Forearm and hand hanging from the elbow pivot.
static func forearm(l: Dictionary) -> ArrayMesh:
	var k := MeshKit.new(304)
	var c := _sleeve(l)
	var skin: Color = l["skin"]
	k.blob(MeshKit.xf(Vector3.ZERO), Vector3(0.05, 0.05, 0.05), c, 0)
	k.cyl_between(Vector3.ZERO, Vector3(0, -FOREARM, -0.005), 0.05, 0.04, 8, c)
	k.cyl_between(Vector3(0, -FOREARM + 0.01, -0.005), Vector3(0, -FOREARM - 0.02, -0.005), 0.036, 0.034, 8, skin)
	k.blob(MeshKit.xf(Vector3(0, -FOREARM - 0.06, -0.008)), Vector3(0.035, 0.055, 0.024), skin, 1)
	k.blob(MeshKit.xf(Vector3(0.0, -FOREARM - 0.045, -0.03), Vector3(0, 0, 20)), Vector3(0.014, 0.03, 0.014), skin, 0)
	if l["bloody"]:
		k.cyl(MeshKit.xf(Vector3(0, -0.17, -0.004)), 0.047, 0.044, 0.07, 8, Color("e8e2d8"))
		k.blob(MeshKit.xf(Vector3(0, -0.14, -0.04)), Vector3(0.02, 0.025, 0.01), Color("8a2a20"), 0)
	return k.commit()


# --- Head --------------------------------------------------------------------

## Head on the neck pivot: a simple face (eyes, brows, nose, mouth), ears,
## hair, beard and hat.
static func head(l: Dictionary) -> ArrayMesh:
	var k := MeshKit.new(305)
	var skin: Color = l["skin"]
	var hair: Color = l["hair"]
	k.cyl(MeshKit.xf(Vector3(0, -0.02, 0.005)), 0.05, 0.05, 0.06, 8, skin)
	k.blob(MeshKit.xf(Vector3(0, 0.12, 0)), Vector3(0.092, 0.118, 0.104), skin, 2)
	k.blob(MeshKit.xf(Vector3(0, 0.055, -0.035)), Vector3(0.07, 0.05, 0.07), skin, 1)
	for side: float in [-1.0, 1.0]:
		k.blob(MeshKit.xf(Vector3(side * 0.033, 0.137, -0.094)), Vector3(0.013, 0.014, 0.01), Color("2a2220"), 0)
		k.box(MeshKit.xf(Vector3(side * 0.035, 0.163, -0.096), Vector3(0, 0, side * -8.0)), Vector3(0.034, 0.01, 0.012), hair.darkened(0.2))
		k.blob(MeshKit.xf(Vector3(side * 0.094, 0.12, 0.005)), Vector3(0.016, 0.028, 0.02), skin.darkened(0.06), 0)
	k.blob(MeshKit.xf(Vector3(0, 0.11, -0.106), Vector3(-10, 0, 0)), Vector3(0.017, 0.028, 0.022), skin.darkened(0.04), 0)
	var bearded := str(l["beard"]) != ""
	k.box(MeshKit.xf(Vector3(0, 0.068, -0.1 if not bearded else -0.108)), Vector3(0.036, 0.008, 0.01), Color("8a4a40"))
	_hair(k, l)
	if bearded:
		_beard(k, l)
	_hat(k, l)
	if l["bloody"]:
		k.band(MeshKit.xf(Vector3(0, 0.185, 0.0), Vector3(-6, 0, 0), Vector3(1, 1, 1.1)), 0.097, 0.04, 12, Color("e8e2d8"))
		k.blob(MeshKit.xf(Vector3(0.05, 0.19, -0.085)), Vector3(0.02, 0.018, 0.01), Color("8a2a20"), 0)
		k.blob(MeshKit.xf(Vector3(-0.07, 0.09, -0.07)), Vector3(0.018, 0.012, 0.01), Color("7a4a5a"), 0)
	return k.commit()


static func _hair(k: MeshKit, l: Dictionary) -> void:
	var hair: Color = l["hair"]
	k.blob(MeshKit.xf(Vector3(0, 0.145, 0.012)), Vector3(0.099, 0.112, 0.106), hair, 2, 0.0, false, -0.1)
	match str(l["hair_style"]):
		"bun":
			k.blob(MeshKit.xf(Vector3(0, 0.215, 0.085)), Vector3(0.05, 0.045, 0.05), hair, 1, 0.08)
			k.blob(MeshKit.xf(Vector3(0, 0.1, 0.03)), Vector3(0.1, 0.09, 0.1), hair, 1, 0.0, false, 0.0)
		"long":
			k.blob(MeshKit.xf(Vector3(0, 0.04, 0.065)), Vector3(0.105, 0.16, 0.065), hair, 1, 0.12)
		_:
			k.blob(MeshKit.xf(Vector3(0, 0.1, 0.035)), Vector3(0.097, 0.07, 0.085), hair, 1, 0.0, false, 0.0)


static func _beard(k: MeshKit, l: Dictionary) -> void:
	var c: Color = l["hair"].lerp(Color("8a8478"), 0.3)
	k.blob(MeshKit.xf(Vector3(0, 0.045, -0.04)), Vector3(0.088, 0.072, 0.073), c, 1, 0.1)
	k.box(MeshKit.xf(Vector3(0, 0.083, -0.104)), Vector3(0.06, 0.015, 0.016), c.darkened(0.08))
	if str(l["beard"]) == "long":
		k.blob(MeshKit.xf(Vector3(0, -0.06, -0.07), Vector3(12, 0, 0)), Vector3(0.075, 0.15, 0.05), c, 1, 0.15)


static func _hat(k: MeshKit, l: Dictionary) -> void:
	var c: Color = l["hat_color"]
	match str(l["hat"]):
		"campaign":
			k.cyl(MeshKit.xf(Vector3(0, 0.2, 0.005)), 0.2, 0.2, 0.014, 18, c)
			k.lathe(MeshKit.xf(Vector3(0, 0.2, 0.005)), PackedVector2Array([Vector2(0.105, 0.0), Vector2(0.1, 0.09),
				Vector2(0.06, 0.115), Vector2(0.0, 0.105)]), 12, c)
			k.band(MeshKit.xf(Vector3(0, 0.225, 0.005)), 0.104, 0.025, 12, Color("3a2a1e"))
		"cowboy":
			k.cyl(MeshKit.xf(Vector3(0, 0.205, 0.005)), 0.18, 0.19, 0.014, 18, c)
			for side: float in [-1.0, 1.0]:
				k.box(MeshKit.xf(Vector3(side * 0.165, 0.225, 0.005), Vector3(0, 0, side * 35.0)), Vector3(0.07, 0.012, 0.3), c)
			k.lathe(MeshKit.xf(Vector3(0, 0.205, 0.005), Vector3.ZERO, Vector3(0.95, 1, 1.12)), PackedVector2Array([Vector2(0.1, 0.0),
				Vector2(0.102, 0.08), Vector2(0.085, 0.115), Vector2(0.0, 0.095)]), 12, c)
			k.band(MeshKit.xf(Vector3(0, 0.23, 0.005), Vector3.ZERO, Vector3(0.95, 1, 1.12)), 0.1, 0.022, 12, Color("2e221a"))
		"cap", "cap_back":
			var t := MeshKit.xf(Vector3(0, 0.0, 0.0), Vector3(0, 180.0 if str(l["hat"]) == "cap_back" else 0.0, 0))
			k.blob(t * MeshKit.xf(Vector3(0, 0.165, 0.004)), Vector3(0.104, 0.09, 0.112), c, 2, 0.0, false, 0.0)
			k.box(t * MeshKit.xf(Vector3(0, 0.17, -0.15), Vector3(-8, 0, 0)), Vector3(0.15, 0.012, 0.1), c.darkened(0.12))
			k.cyl(t * MeshKit.xf(Vector3(0, 0.252, 0.004)), 0.012, 0.012, 0.008, 6, c.darkened(0.2))
		"fur":
			k.cyl(MeshKit.xf(Vector3(0, 0.15, 0.006)), 0.112, 0.118, 0.13, 12, c)
			k.blob(MeshKit.xf(Vector3(0, 0.168, 0.006)), Vector3(0.128, 0.04, 0.128), c.lightened(0.1), 1, 0.18)
			for side: float in [-1.0, 1.0]:
				k.blob(MeshKit.xf(Vector3(side * 0.1, 0.1, 0.01)), Vector3(0.03, 0.07, 0.06), c.lightened(0.05), 1, 0.15)
		"hard_hat":
			k.blob(MeshKit.xf(Vector3(0, 0.17, 0.004)), Vector3(0.113, 0.105, 0.124), c, 2, 0.0, false, 0.0)
			k.cyl(MeshKit.xf(Vector3(0, 0.165, -0.004), Vector3.ZERO, Vector3(1, 1, 1.12)), 0.135, 0.135, 0.012, 16, c)
			k.box(MeshKit.xf(Vector3(0, 0.268, 0.004)), Vector3(0.03, 0.015, 0.2), c.darkened(0.06))
		"headset":
			var arc := PackedVector3Array()
			for i in 9:
				var a := PI * i / 8.0
				arc.append(Vector3(-cos(a) * 0.108, 0.12 + sin(a) * 0.145, 0.0))
			k.tube(arc, 0.011, 5, c, false)
			for side: float in [-1.0, 1.0]:
				k.cyl(MeshKit.xf(Vector3(side * 0.098, 0.115, 0.0), Vector3(0, 0, 90)), 0.045, 0.045, 0.045, 10, c, true, true, c.darkened(0.3))
			k.tube(PackedVector3Array([Vector3(-0.12, 0.11, -0.02), Vector3(-0.09, 0.07, -0.09), Vector3(-0.03, 0.068, -0.112)]), 0.006, 4, c)
			k.blob(MeshKit.xf(Vector3(-0.025, 0.068, -0.114)), Vector3(0.012, 0.01, 0.01), Color("1a1a1a"), 0)
