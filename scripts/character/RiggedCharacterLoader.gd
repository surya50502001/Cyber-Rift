class_name RiggedCharacterLoader
extends Node3D
## Rigged .glb Character Loader & Bone Socket Adapter for Hero and Rival Runners.
## Loads imported rigged GLB assets from res://assets/characters/<character_id>.glb (Blender / Mixamo / Meshy),
## wires Skeleton3D BoneAttachment3D sockets and AnimationPlayer state blending, and falls back to the dev proxy
## rig ONLY if the .glb asset has not yet been dropped into assets/characters/.

@export var character_id: String = "hero_surya"

var is_using_glb: bool = false
var glb_instance: Node3D = null
var glb_skeleton: Skeleton3D = null
var glb_anim_player: AnimationPlayer = null

var right_hand_socket: Node3D = null
var chest_socket: Node3D = null
var head_socket: Node3D = null

var _proxy_rig: CyborgSkeletonRig = null
var _current_clip: String = ""
var _action_clip_timer: float = 0.0
var _hit_flash_timer: float = 0.0
var _mesh_instances: Array[MeshInstance3D] = []

static var _logged_proxy_notice: bool = false


func _ready() -> void:
	_load_character_model()


func _load_character_model() -> void:
	var candidates: PackedStringArray = [
		"res://assets/characters/%s.glb" % character_id,
		"res://assets/characters/%s.gltf" % character_id,
		"res://assets/characters/runner_base.glb",
	]
	for path: String in candidates:
		if ResourceLoader.exists(path):
			var packed := load(path) as PackedScene
			if packed != null:
				_setup_imported_glb(packed)
				return

	# Dev-only proxy fallback until external Blender/Meshy rigged GLB models are placed in assets/characters/
	if not _logged_proxy_notice:
		_logged_proxy_notice = true
		print("[RiggedCharacterLoader] No rigged .glb found in res://assets/characters/ yet; using dev mannequin proxy.")
	_setup_dev_proxy()


func _setup_imported_glb(packed: PackedScene) -> void:
	is_using_glb = true
	glb_instance = packed.instantiate() as Node3D
	add_child(glb_instance)

	glb_skeleton = _find_typed(glb_instance, "Skeleton3D") as Skeleton3D
	glb_anim_player = _find_typed(glb_instance, "AnimationPlayer") as AnimationPlayer
	_collect_meshes(glb_instance)

	if glb_skeleton != null:
		right_hand_socket = _create_bone_socket(
			glb_skeleton,
			["mixamorig:RightHand", "RightHand", "hand.R", "Hand_R", "right_hand"],
			Vector3(0.35, 1.05, -0.25)
		)
		chest_socket = _create_bone_socket(
			glb_skeleton,
			["mixamorig:Spine2", "mixamorig:Spine1", "Chest", "UpperChest", "spine_02"],
			Vector3(0.0, 1.25, 0.16)
		)
		head_socket = _create_bone_socket(
			glb_skeleton,
			["mixamorig:Head", "Head", "head"],
			Vector3(0.0, 1.95, 0.0)
		)


func _setup_dev_proxy() -> void:
	is_using_glb = false
	_proxy_rig = CyborgSkeletonRig.new()
	_proxy_rig.preset_id = character_id
	add_child(_proxy_rig)
	_collect_meshes(_proxy_rig)


func _create_bone_socket(skel: Skeleton3D, bone_candidates: Array, fallback_pos: Vector3) -> Node3D:
	for b_name: String in bone_candidates:
		var idx: int = skel.find_bone(b_name)
		if idx >= 0:
			var att := BoneAttachment3D.new()
			att.bone_name = b_name
			skel.add_child(att)
			return att
	var fallback := Node3D.new()
	fallback.position = fallback_pos
	add_child(fallback)
	return fallback


func update_animation(
	dt: float,
	move_state: int,
	velocity: Vector3,
	lateral_accel: float,
	boost_active: bool
) -> void:
	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(0.0, _hit_flash_timer - dt)

	if is_using_glb:
		_update_glb_animation(dt, move_state, velocity, boost_active)
	elif _proxy_rig != null:
		_proxy_rig.update_animation(dt, move_state, velocity, lateral_accel, boost_active)


func _update_glb_animation(dt: float, move_state: int, velocity: Vector3, boost_active: bool) -> void:
	if glb_anim_player == null:
		return
	if _action_clip_timer > 0.0:
		_action_clip_timer = maxf(0.0, _action_clip_timer - dt)
		return

	var horiz_spd: float = Vector3(velocity.x, 0.0, velocity.z).length()
	var desired: Array = ["Idle", "idle"]
	if move_state == MovementStateMachine.State.SLIDE:
		desired = ["Slide", "slide", "Crouch", "Run", "Sprint"]
	elif move_state == MovementStateMachine.State.AIR or move_state == MovementStateMachine.State.WALLRUN:
		desired = ["Jump", "jump", "Fall", "Air"]
	elif horiz_spd > 0.6:
		desired = ["Sprint", "sprint", "Run", "run", "FastRun"]

	var match_clip: String = _find_matching_clip(desired)
	if not match_clip.is_empty() and match_clip != _current_clip:
		_current_clip = match_clip
		glb_anim_player.play(match_clip, 0.14)
	if horiz_spd > 0.6:
		glb_anim_player.speed_scale = clampf(horiz_spd / (10.5 if not boost_active else 9.0), 0.75, 1.75)
	else:
		glb_anim_player.speed_scale = 1.0


func trigger_hit_flinch() -> void:
	_hit_flash_timer = 0.14
	if is_using_glb and glb_anim_player != null:
		var clip: String = _find_matching_clip(["HitReact", "hit", "Hit", "Stagger", "Damage"])
		if not clip.is_empty():
			_current_clip = clip
			_action_clip_timer = 0.28
			glb_anim_player.play(clip, 0.06)
	elif _proxy_rig != null:
		_proxy_rig.trigger_hit_flinch()


func trigger_attack_pose(is_slash: bool) -> void:
	if is_using_glb and glb_anim_player != null:
		var candidates: Array = ["Slash", "Attack", "SwordSlash"] if is_slash else ["BeamCast", "Shoot", "Cast", "Attack"]
		var clip: String = _find_matching_clip(candidates)
		if not clip.is_empty():
			_current_clip = clip
			_action_clip_timer = 0.30
			glb_anim_player.play(clip, 0.08)
	elif _proxy_rig != null:
		_proxy_rig.trigger_attack_pose(is_slash)


func get_weapon_muzzle_global_pos() -> Vector3:
	if is_using_glb and right_hand_socket != null:
		return right_hand_socket.global_position
	if _proxy_rig != null and _proxy_rig.right_hand_anchor != null:
		return _proxy_rig.right_hand_anchor.global_position
	return global_position + Vector3(0.32, 1.18, -0.35)


func get_torso_target_global_pos() -> Vector3:
	if is_using_glb and chest_socket != null:
		return chest_socket.global_position
	if _proxy_rig != null and _proxy_rig.thruster_anchor != null:
		return _proxy_rig.thruster_anchor.global_position + Vector3(0.0, 0.0, -0.16)
	return global_position + Vector3(0.0, 1.15, 0.0)


func get_head_nameplate_global_pos() -> Vector3:
	if is_using_glb and head_socket != null:
		return head_socket.global_position + Vector3(0.0, 0.38, 0.0)
	if _proxy_rig != null and _proxy_rig.head_top_anchor != null:
		return _proxy_rig.head_top_anchor.global_position
	return global_position + Vector3(0.0, 2.05, 0.0)


func get_thruster_global_transform() -> Transform3D:
	if is_using_glb and chest_socket != null:
		return chest_socket.global_transform
	if _proxy_rig != null and _proxy_rig.thruster_anchor != null:
		return _proxy_rig.thruster_anchor.global_transform
	return global_transform.translated_local(Vector3(0.0, 1.25, 0.18))


func _find_matching_clip(names: Array) -> String:
	if glb_anim_player == null:
		return ""
	var list: PackedStringArray = glb_anim_player.get_animation_list()
	for want: String in names:
		for existing: String in list:
			if existing.to_lower().contains(want.to_lower()):
				return existing
	return ""


func _find_typed(root: Node, type_name: String) -> Node:
	if root.get_class() == type_name:
		return root
	for child: Node in root.get_children():
		var found: Node = _find_typed(child, type_name)
		if found != null:
			return found
	return null


func _collect_meshes(root: Node) -> void:
	if root is MeshInstance3D:
		_mesh_instances.append(root as MeshInstance3D)
	for child: Node in root.get_children():
		_collect_meshes(child)

