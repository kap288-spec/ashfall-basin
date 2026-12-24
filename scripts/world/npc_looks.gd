class_name NpcLooks
extends RefCounted
## What each kind of person in the basin looks like: build and posture, face,
## hair, hat, clothes, the things they carry, how they stand and what they
## fidget with. NpcFigure builds and animates a person from one of these;
## NpcBody, NpcClothes, NpcFace and NpcHair read the fields they need.
##
## Who wears which look (data/days/*.json): ranger is Ruth, outfitter Hollis
## Pike, old_woman June Whitlock, hermit Rook, young_man Jesse Pike, pilot
## Silo, geologist Caleb Ward, suit Grant Sorensen, hiker Theo, backpacker
## Mara,
## injured Theo after the mauling and Danny in the mine. In co-op the other
## players see Cal (the host) as "cal" and the field crew as "crew_1" to
## "crew_3" (CrewAvatar). night_figure is the limping walker on day 5's
## trail-camera card, only ever seen from behind in that picture.

const NAMES: PackedStringArray = ["ranger", "outfitter", "old_woman", "hermit", "hiker", "backpacker", "pilot",
	"geologist", "suit", "young_man", "injured", "cal", "crew_1", "crew_2", "crew_3", "night_figure"]

## Every field a look can set, with its default.
const DEFAULT := {
	# Build. Widths are multipliers on an average adult man of `height` m.
	"female": false, "height": 1.78, "shoulders": 1.0, "chest": 1.0, "waist": 1.0, "belly": 0.0,
	"hips": 1.0, "girth": 1.0, "neck": 1.0, "head": 1.0, "hands": 1.0,
	# Posture: upper back rounding and head jutting (m), whole-body lean (rad).
	"hunch": 0.0, "head_fwd": 0.0, "lean": 0.0, "stance": 0.11, "seated": false,
	# How the arms rest ("relaxed", "thumbs_belt", "hands_pockets", "clasped",
	# "pack_straps", "stick", "hips"), and the idle fidget ("glance", "twitch",
	# "cross_arms", "radio", "watch", "look_around", "stick").
	"pose": "relaxed", "fidget": "look_around", "blink": 4.0,
	# Face.
	"skin": Color("d8ac8c"), "age": 0.3, "flush": 0.3, "pale": 0.0, "sweat": false, "dirt": 0.0,
	"jaw": 1.0, "chin": 1.0, "cheekbones": 1.0, "gaunt": 0.0, "brow": 1.0, "nose": 1.0, "nose_hook": 0.0,
	"eye_color": Color("5a4632"), "iris": 1.0, "lid_up": 1.0, "lid_low": 1.0, "eyes_down": 0.0,
	"smile": 0.0, "lips": Color(0, 0, 0, 0), "lip_full": 1.0, "stubble": 0.0, "glasses": false,
	# Hair: short, slick, crop, shaggy, bun_low, bun_grey, long_matted, messy, receding.
	"hair": Color("5a3a24"), "hair_style": "short", "brow_color": Color(0, 0, 0, 0),
	"beard": "", "beard_color": Color(0, 0, 0, 0), "mustache": false,
	# Hat: campaign, cowboy, fur, hard_hat, cap_back, beanie, headset or "".
	"hat": "", "hat_color": Color("6a4a2e"),
	# Clothes. shirt_style: plain, plaid, uniform, blouse, dress, hoodie, fleece,
	# chambray, henley. jacket: "", vest, open, flight, suit, coat, cardigan,
	# canvas, hivis.
	"shirt": Color("8a8a7a"), "shirt_style": "plain", "plaid_dark": Color("2a1c18"), "plaid_line": Color(0, 0, 0, 0),
	"sleeves": "long", "jacket": "", "jacket_color": Color("5a4a3a"), "jacket_trim": Color(0, 0, 0, 0),
	"pants": Color("4e5266"), "pants_style": "jeans", "skirt": Color(0, 0, 0, 0),
	"boots": Color("4a3626"), "boot_style": "work", "laces": Color("c8b890"), "sole": Color("2a2420"),
	"belt": Color("3a2a1e"), "buckle": Color("b8a888"), "gloves": Color(0, 0, 0, 0),
	# Things worn or carried: badge, radio, spray, knife, pack, bedroll, scarf,
	# apron, stick, shotgun (cradled in the left arm out of doors), teeth,
	# bones, hammer, notebook, tie, pocket_square, watch, bandage_head,
	# bandage_arm, torn, blood_cuffs, binoculars, patches, fringe.
	"extras": [],
	"scarf_color": Color("8a2a22"), "pack_color": Color("a83a2a"),
}


## The look's settings (DEFAULT overridden by the look); unknown looks are
## hikers.
static func look(look_name: String) -> Dictionary:
	var known := look_name if look_name in NAMES else "hiker"
	var out := DEFAULT.duplicate(true)
	out.merge(_overrides(known), true)
	out["name"] = known
	if Color(out["brow_color"]).a == 0.0:
		out["brow_color"] = Color(out["hair"]).darkened(0.15)
	if Color(out["beard_color"]).a == 0.0:
		out["beard_color"] = Color(out["hair"])
	if Color(out["lips"]).a == 0.0:
		var skin: Color = out["skin"]
		out["lips"] = skin.lerp(Color("a85a50"), 0.3).darkened(0.06)
	return out


## True if the look wears or carries `extra`.
static func has(l: Dictionary, extra: String) -> bool:
	return extra in (l["extras"] as Array)


static func _overrides(look_name: String) -> Dictionary:
	match look_name:
		"ranger":
			# Ruth Okafor: project lead in a field ranger's uniform.
			return {"female": true, "height": 1.7, "shoulders": 0.98, "chest": 0.98, "waist": 0.9, "hips": 1.02,
				"girth": 0.92, "neck": 0.88, "head": 0.97, "hands": 0.92,
				"pose": "thumbs_belt", "fidget": "radio",
				"skin": Color("8a5a3e"), "age": 0.35, "flush": 0.15, "eye_color": Color("3a2618"), "jaw": 0.92, "chin": 1.0,
				"cheekbones": 1.25, "nose": 1.0, "lips": Color("7a4038"),
				"hair": Color("1e1814"), "hair_style": "bun_low", "hat": "campaign", "hat_color": Color("9a7a4e"),
				"shirt": Color("b8a47a"), "shirt_style": "uniform", "pants": Color("4e5a3c"), "pants_style": "cargo",
				"boots": Color("3e2a1e"), "belt": Color("2a201a"), "buckle": Color("c8a850"),
				"extras": ["badge", "radio", "spray", "patches", "watch"]}
		"outfitter":
			# Hollis Pike: big, bluff and friendly, until you look at his eyes.
			return {"height": 1.88, "shoulders": 1.16, "chest": 1.18, "waist": 1.2, "belly": 0.035, "hips": 1.1,
				"girth": 1.16, "neck": 1.25, "head": 1.04, "hands": 1.12, "stance": 0.14,
				"pose": "thumbs_belt", "fidget": "cross_arms", "blink": 6.5,
				"skin": Color("c48866"), "age": 0.55, "flush": 0.7, "eye_color": Color("8ea4ae"), "iris": 0.82,
				"lid_up": 0.55, "lid_low": 0.85, "jaw": 1.3, "chin": 1.25, "brow": 1.35, "nose": 1.12, "smile": 0.55,
				"hair": Color("6e4a30"), "hair_style": "short", "beard": "full", "beard_color": Color("8a4a26"),
				"mustache": true, "hat": "cowboy", "hat_color": Color("5e4a36"),
				"shirt": Color("9a2a22"), "shirt_style": "plaid", "plaid_dark": Color("1e1614"), "plaid_line": Color("c8a040"),
				"jacket": "vest", "jacket_color": Color("4a3e2c"), "pants": Color("3a4660"), "boots": Color("5a3a24"),
				"belt": Color("3a2416"), "buckle": Color("c8c0b0"),
				"extras": ["knife", "blood_cuffs", "watch"]}
		"old_woman":
			# June Whitlock, 74: small, stooped and sharp.
			return {"female": true, "height": 1.57, "shoulders": 0.9, "chest": 0.95, "waist": 1.02, "belly": 0.012,
				"hips": 1.05, "girth": 0.9, "neck": 0.8, "head": 0.95, "hands": 0.9, "hunch": 0.09, "head_fwd": 0.035, "lean": -0.07,
				"stance": 0.1, "pose": "stick", "fidget": "stick", "blink": 3.5,
				"skin": Color("dcb49c"), "age": 1.0, "flush": 0.55, "eye_color": Color("6a8296"), "lid_up": 0.8,
				"jaw": 0.88, "chin": 0.95, "cheekbones": 1.15, "gaunt": 0.3, "nose": 1.08, "nose_hook": 0.4, "smile": -0.35,
				"lips": Color("b08070"),
				"hair": Color("c8c4bc"), "hair_style": "bun_grey", "brow_color": Color("a8a49c"),
				"shirt": Color("e6dcc6"), "shirt_style": "blouse", "jacket": "cardigan", "jacket_color": Color("6e7a56"),
				"pants": Color("5a4e5a"), "skirt": Color("54485a"), "boots": Color("4a3a2e"), "laces": Color("3a2e24"),
				"gloves": Color("c8b48a"), "belt": Color(0, 0, 0, 0),
				"extras": ["apron", "stick", "shotgun"]}
		"hermit":
			# Rook Abernathy: twenty-two years alone up the north fork.
			return {"height": 1.82, "shoulders": 1.02, "chest": 0.9, "waist": 0.82, "hips": 0.92, "girth": 0.84,
				"neck": 0.85, "head": 1.0, "hands": 1.05, "hunch": 0.055, "head_fwd": 0.035, "stance": 0.12,
				"pose": "relaxed", "fidget": "twitch", "blink": 11.0,
				"skin": Color("a8785a"), "age": 0.95, "flush": 0.25, "dirt": 0.6, "eye_color": Color("98a88a"), "iris": 0.72,
				"lid_up": 1.75, "lid_low": 1.5, "jaw": 0.95, "chin": 1.05, "cheekbones": 1.5, "gaunt": 1.0, "brow": 1.3,
				"nose": 1.15, "nose_hook": 0.8, "smile": -0.15,
				"hair": Color("8a847a"), "hair_style": "long_matted", "beard": "long", "beard_color": Color("8e887c"),
				"mustache": true, "brow_color": Color("6e6a62"), "hat": "fur", "hat_color": Color("6e5a42"),
				"shirt": Color("5a4a3a"), "shirt_style": "henley", "jacket": "coat", "jacket_color": Color("6a543c"),
				"pants": Color("4a4236"), "pants_style": "patched", "boots": Color("3a2e24"), "boot_style": "wrapped",
				"belt": Color("2e2418"), "buckle": Color("8a7a60"),
				"extras": ["teeth", "bones", "patches", "fringe", "knife"]}
		"hiker":
			# Theo: an off-trail backpacker with everything on his back.
			return {"height": 1.77, "shoulders": 1.0, "chest": 0.95, "waist": 0.92, "girth": 0.92, "neck": 0.95,
				"pose": "pack_straps", "fidget": "look_around",
				"skin": Color("e0b090"), "age": 0.12, "flush": 0.55, "eye_color": Color("4a6a7a"), "jaw": 0.95,
				"hair": Color("7a5432"), "hair_style": "messy", "stubble": 0.35, "hat": "beanie", "hat_color": Color("c89a32"),
				"shirt": Color("2f6a74"), "shirt_style": "fleece", "pants": Color("8a8466"), "pants_style": "cargo",
				"boots": Color("6a4a32"), "boot_style": "hiking", "laces": Color("b83a2a"),
				"pack_color": Color("a8402c"), "scarf_color": Color("b8463a"),
				"extras": ["pack", "bedroll", "scarf", "watch"]}
		"backpacker":
			# Mara Lindqvist: Theo's partner, smaller and warier, a purple
			# rain shell and a dark ponytail, her pack straps cinched tight.
			return {"female": true, "height": 1.64, "shoulders": 0.92, "chest": 0.95, "waist": 0.86, "hips": 1.04,
				"girth": 0.88, "neck": 0.85, "hands": 0.9, "pose": "pack_straps", "fidget": "glance", "blink": 2.8,
				"skin": Color("caa088"), "age": 0.1, "flush": 0.45, "eye_color": Color("3e2e22"), "jaw": 0.88,
				"chin": 0.92, "cheekbones": 1.05, "lip_full": 1.15, "lips": Color("b0706a"), "smile": -0.1,
				"hair": Color("2e2018"), "hair_style": "ponytail",
				"shirt": Color("e0d8c8"), "shirt_style": "henley", "jacket": "open", "jacket_color": Color("6a3e7a"),
				"pants": Color("3a3a40"), "pants_style": "cargo", "boots": Color("7a5a3e"), "boot_style": "hiking",
				"laces": Color("d8c8a0"), "pack_color": Color("3e6a5a"),
				"extras": ["pack", "watch"]}
		"night_figure":
			# On the log crossing at midnight: a big frame pack with a bedroll,
			# a stick for a cane, a dark canvas coat and a watch cap.
			return {"height": 1.8, "shoulders": 1.04, "girth": 0.94, "hunch": 0.035, "head_fwd": 0.02, "lean": 0.05,
				"stance": 0.14, "pose": "stick", "fidget": "stick", "skin": Color("c49a7a"), "age": 0.4, "gaunt": 0.3,
				"hair": Color("3a2c22"), "hair_style": "shaggy", "beard": "full", "beard_color": Color("3a2c22"),
				"hat": "beanie", "hat_color": Color("2a2c2a"), "shirt": Color("4a4a42"), "shirt_style": "plaid",
				"jacket": "canvas", "jacket_color": Color("3c3a30"), "pants": Color("3a3a32"), "pants_style": "cargo",
				"boots": Color("3a2a1e"), "boot_style": "work", "pack_color": Color("4a4436"),
				"extras": ["pack", "bedroll", "stick"]}
		"pilot":
			# Pete "Silo" Varga: talks the whole flight.
			return {"height": 1.75, "shoulders": 1.06, "chest": 1.05, "waist": 1.12, "belly": 0.03, "girth": 1.05,
				"neck": 1.1, "head": 1.02, "pose": "hips", "fidget": "look_around",
				"skin": Color("c89474"), "age": 0.5, "flush": 0.45, "eye_color": Color("4a3a2a"), "jaw": 1.05,
				"nose": 1.1, "smile": 0.25, "stubble": 0.55,
				"hair": Color("3a2a20"), "hair_style": "receding", "mustache": true, "hat": "headset", "hat_color": Color("3a3c3a"),
				"shirt": Color("b8b0a0"), "shirt_style": "henley", "jacket": "flight", "jacket_color": Color("6a4630"),
				"jacket_trim": Color("d8c8a8"), "pants": Color("66664e"), "pants_style": "cargo", "boots": Color("2e2a26"),
				"extras": ["watch"]}
		"geologist":
			# Caleb Ward: earnest company man in hi-vis.
			return {"height": 1.8, "shoulders": 1.0, "girth": 0.98, "pose": "relaxed", "fidget": "notebook",
				"skin": Color("dcac8a"), "age": 0.2, "flush": 0.45, "eye_color": Color("4e6a4a"), "jaw": 1.0, "glasses": true,
				"hair": Color("9a7442"), "hair_style": "crop", "hat": "hard_hat", "hat_color": Color("eeece4"),
				"shirt": Color("5a7a98"), "shirt_style": "chambray", "sleeves": "rolled", "jacket": "hivis",
				"jacket_color": Color("d4e03a"), "jacket_trim": Color("d8dcd8"), "pants": Color("3e4a62"),
				"boots": Color("8a5a2e"), "laces": Color("c8b890"),
				"extras": ["hammer", "notebook", "watch"]}
		"suit":
			# Grant Sorensen: too clean for the backcountry, too warm a smile.
			return {"height": 1.83, "shoulders": 1.06, "chest": 1.0, "waist": 0.92, "girth": 0.98, "head": 0.98,
				"pose": "clasped", "fidget": "watch", "blink": 7.5,
				"skin": Color("dcb092"), "age": 0.35, "flush": 0.2, "eye_color": Color("4a5a7a"), "lid_up": 0.95,
				"jaw": 1.1, "chin": 1.15, "cheekbones": 1.15, "smile": 0.95,
				"hair": Color("2e2622"), "hair_style": "slick",
				"shirt": Color("eeeae4"), "shirt_style": "dress", "jacket": "suit", "jacket_color": Color("2c303a"),
				"pants": Color("2c303a"), "pants_style": "slacks", "boots": Color("161414"), "boot_style": "dress",
				"belt": Color("161414"), "buckle": Color("c8c8c8"),
				"extras": ["tie", "pocket_square", "watch"]}
		"cal":
			# Cal Navarro in co-op: a field technician in an olive work shirt
			# and a canvas vest, radio and binoculars on, pack on the back.
			return {"height": 1.74, "shoulders": 0.97, "chest": 0.95, "waist": 0.92, "hips": 0.98, "girth": 0.92,
				"neck": 0.92, "pose": "relaxed", "fidget": "look_around",
				"skin": Color("c89070"), "age": 0.15, "flush": 0.4, "eye_color": Color("4a3a2a"),
				"hair": Color("2e2218"), "hair_style": "crop", "hat": "cap_back", "hat_color": Color("4a5a3a"),
				"shirt": Color("6b7a4a"), "shirt_style": "plain", "jacket": "vest", "jacket_color": Color("9a7a4a"),
				"pants": Color("5a4a36"), "pants_style": "cargo", "boots": Color("5a3e28"), "boot_style": "hiking",
				"pack_color": Color("3e5a46"), "extras": ["radio", "binoculars", "pack", "spray"]}
		"crew_1":
			# Field crew: a rust fleece and a blue beanie.
			return {"female": true, "height": 1.68, "shoulders": 0.94, "chest": 0.96, "waist": 0.88, "hips": 1.02,
				"girth": 0.9, "neck": 0.86, "hands": 0.92, "pose": "relaxed", "fidget": "look_around",
				"skin": Color("e8bfa0"), "age": 0.1, "flush": 0.55, "eye_color": Color("4a6a5a"),
				"hair": Color("a8642e"), "hair_style": "bun_low", "hat": "beanie", "hat_color": Color("2e4e72"),
				"shirt": Color("a3452c"), "shirt_style": "fleece", "pants": Color("4a5040"), "pants_style": "cargo",
				"boots": Color("4a3626"), "boot_style": "hiking", "pack_color": Color("2e4e72"),
				"extras": ["radio", "pack", "spray"]}
		"crew_2":
			# Field crew: a slate canvas jacket over a plaid shirt.
			return {"height": 1.85, "shoulders": 1.06, "chest": 1.02, "waist": 0.98, "girth": 1.02, "neck": 1.05,
				"pose": "relaxed", "fidget": "look_around",
				"skin": Color("7a4e34"), "age": 0.25, "flush": 0.2, "eye_color": Color("2e2018"), "stubble": 0.4,
				"hair": Color("1a1410"), "hair_style": "short", "hat": "cap_back", "hat_color": Color("b8a070"),
				"shirt": Color("5a6a3a"), "shirt_style": "plaid", "plaid_dark": Color("2a2a1e"),
				"jacket": "canvas", "jacket_color": Color("4a5a6a"), "pants": Color("3a4258"),
				"boots": Color("3a2a1e"), "boot_style": "hiking", "pack_color": Color("8a3a2a"),
				"extras": ["radio", "pack", "spray", "watch"]}
		"crew_3":
			# Field crew: a mustard rain jacket and a green beanie.
			return {"height": 1.72, "shoulders": 0.98, "chest": 0.94, "waist": 0.9, "girth": 0.9, "neck": 0.9,
				"pose": "relaxed", "fidget": "look_around", "glasses": true,
				"skin": Color("d8a888"), "age": 0.2, "flush": 0.45, "eye_color": Color("5a4632"),
				"hair": Color("5a3a24"), "hair_style": "messy", "hat": "beanie", "hat_color": Color("3e6a3e"),
				"shirt": Color("8a8a7a"), "shirt_style": "henley", "jacket": "canvas", "jacket_color": Color("c09a32"),
				"pants": Color("5a5448"), "pants_style": "cargo", "boots": Color("6a4a32"), "boot_style": "hiking",
				"pack_color": Color("4a4a52"), "extras": ["radio", "pack", "spray"]}
		"young_man":
			# Jesse Pike, 19: out of his depth and can't meet your eyes.
			return {"height": 1.83, "shoulders": 0.9, "chest": 0.86, "waist": 0.86, "hips": 0.92, "girth": 0.84,
				"neck": 0.88, "hands": 1.0, "hunch": 0.06, "head_fwd": 0.03, "stance": 0.09,
				"pose": "hands_pockets", "fidget": "glance", "blink": 2.2,
				"skin": Color("e2b898"), "age": 0.0, "flush": 0.6, "eye_color": Color("6a5a3a"), "lid_up": 0.85,
				"eyes_down": 1.0, "jaw": 0.92, "chin": 0.9, "smile": -0.2, "stubble": 0.25,
				"hair": Color("6a4a2c"), "hair_style": "shaggy", "hat": "cap_back", "hat_color": Color("a8382a"),
				"shirt": Color("5e6a78"), "shirt_style": "hoodie", "jacket": "canvas", "jacket_color": Color("8a6a40"),
				"pants": Color("3e4a62"), "boots": Color("6a4a2e"),
				"extras": []}
		"injured":
			# Theo after the mauling, Danny after weeks in the mine.
			return {"height": 1.78, "shoulders": 1.0, "chest": 0.94, "waist": 0.9, "girth": 0.9, "seated": true,
				"pose": "seated", "fidget": "wince", "blink": 2.0,
				"skin": Color("d6b8a4"), "age": 0.15, "flush": 0.1, "pale": 1.0, "sweat": true, "dirt": 0.7,
				"eye_color": Color("5a4a3a"), "lid_up": 0.7, "lid_low": 1.15, "gaunt": 0.4, "smile": -0.3,
				"lips": Color("a08080"), "stubble": 0.95,
				"hair": Color("4a3020"), "hair_style": "messy",
				"shirt": Color("dcd4c4"), "shirt_style": "plain", "jacket": "open", "jacket_color": Color("5a6a4e"),
				"pants": Color("4e4a3e"), "pants_style": "cargo", "boots": Color("5a4030"), "boot_style": "hiking",
				"extras": ["bandage_head", "bandage_arm", "torn"]}
	return {}
