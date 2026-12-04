# Node Path: Global script class (res://gears/GearType.gd)
class_name GearType
extends RefCounted

enum Type {
	NONE,
	BOOST,
	JUMP,
	COMBAT,
	GRAPPLE,
}

const LABELS: Dictionary = {
	Type.NONE: "NONE",
	Type.BOOST: "BOOST",
	Type.JUMP: "JUMP",
	Type.COMBAT: "COMBAT",
	Type.GRAPPLE: "GRAPPLE",
}


static func get_label(gear_type: int) -> String:
	return str(LABELS.get(gear_type, "UNKNOWN"))
