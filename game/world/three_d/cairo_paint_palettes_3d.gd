class_name CairoPaintPalettes3D
extends RefCounted
## Reusable early-2000s Cairo apartment interior & exterior paint palettes
## for rentable apartments, rooms, and future buildings.

const PALETTES := {
	&"cream_limestone": {
		"label_ar": "كريمي جيري",
		"label_en": "Cairo Cream Limestone",
		"reception": Color("#ead6c2"),
		"bedroom": Color("#e8e0cf"),
		"wet_room": Color("#dce4e2"),
		"floor_tile": Color("#f0e7d8"),
		"trim": Color("#563822"),
	},
	&"pistachio_mint": {
		"label_ar": "فسدقي هادي",
		"label_en": "Pale Pistachio Mint",
		"reception": Color("#d4dfd0"),
		"bedroom": Color("#e4e6d8"),
		"wet_room": Color("#d4e2df"),
		"floor_tile": Color("#ede8de"),
		"trim": Color("#4d3522"),
	},
	&"warm_apricot": {
		"label_ar": "مشمشي دافي",
		"label_en": "Warm Cairo Apricot",
		"reception": Color("#e5c8ae"),
		"bedroom": Color("#ebd9c6"),
		"wet_room": Color("#dde0d8"),
		"floor_tile": Color("#efe5d6"),
		"trim": Color("#5a3922"),
	},
	&"nile_blue": {
		"label_ar": "لبني نيلي",
		"label_en": "Dusty Nile Blue",
		"reception": Color("#cedbe0"),
		"bedroom": Color("#dae3e6"),
		"wet_room": Color("#d6e4e6"),
		"floor_tile": Color("#eceae4"),
		"trim": Color("#4a3424"),
	},
	&"aged_ochre": {
		"label_ar": "بيج رملي قديم",
		"label_en": "Aged Sandstone Ochre",
		"reception": Color("#dfd0b4"),
		"bedroom": Color("#e8dec8"),
		"wet_room": Color("#dadcd4"),
		"floor_tile": Color("#ebe2d2"),
		"trim": Color("#5c3d24"),
	},
	&"soft_lavender": {
		"label_ar": "رمادي لافندر",
		"label_en": "Soft Heritage Lavender",
		"reception": Color("#dbd5dc"),
		"bedroom": Color("#e5e0e4"),
		"wet_room": Color("#d8e0e2"),
		"floor_tile": Color("#eeebe8"),
		"trim": Color("#4e3626"),
	},
}

static func get_palette(id: StringName) -> Dictionary:
	if PALETTES.has(id):
		return PALETTES[id]
	return PALETTES[&"cream_limestone"]

static func palette_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for k in PALETTES.keys():
		out.append(k)
	return out
