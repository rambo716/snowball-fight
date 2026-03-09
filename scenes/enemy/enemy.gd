extends CharacterBody3D

enum State { ROAM, ATTACK, COOLDOWN }

@export var move_speed := 3.0
@export var attack_range := 15.0
@export var throw_force := 12.0

var state := State.ROAM
var health := 3
var roam_target := Vector3.ZERO
var throw_cooldown := 0.0
var cooldown_timer := 0.0
var throw_interval := 2.0
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var snowball_scene: PackedScene = preload("res://scenes/snowball/snowball.tscn")
var strafe_dir := 1.0

@onready var mesh: MeshInstance3D = $MeshInstance3D


func _ready() -> void:
	add_to_group("enemy")
	# Randomize behavior so enemies feel different
	move_speed = randf_range(2.5, 3.5)
	throw_interval = randf_range(1.5, 2.5)
	throw_cooldown = randf_range(0.0, throw_interval)
	strafe_dir = [-1.0, 1.0].pick_random()
	pick_roam_target()


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta

	var player := get_tree().get_first_node_in_group("player") as Node3D
	if not player:
		move_and_slide()
		return

	var dist_to_player := global_position.distance_to(player.global_position)

	match state:
		State.ROAM:
			var dir := roam_target - global_position
			dir.y = 0
			if dir.length() < 1.0:
				pick_roam_target()
			else:
				dir = dir.normalized()
				velocity.x = dir.x * move_speed
				velocity.z = dir.z * move_speed
				mesh.rotation.y = atan2(-dir.x, -dir.z)

			if dist_to_player < attack_range:
				state = State.ATTACK

		State.ATTACK:
			var dir := (player.global_position - global_position)
			dir.y = 0
			dir = dir.normalized()
			mesh.rotation.y = atan2(-dir.x, -dir.z)
			velocity.x = 0
			velocity.z = 0

			throw_cooldown -= delta
			if throw_cooldown <= 0:
				throw_snowball(player)
				throw_cooldown = throw_interval
				state = State.COOLDOWN
				cooldown_timer = 1.0

			if dist_to_player > attack_range * 1.3:
				state = State.ROAM
				pick_roam_target()

		State.COOLDOWN:
			cooldown_timer -= delta
			var dir := (player.global_position - global_position)
			dir.y = 0
			dir = dir.normalized()
			mesh.rotation.y = atan2(-dir.x, -dir.z)
			# Strafe sideways after throwing
			var strafe := Vector3(-dir.z, 0, dir.x) * move_speed * strafe_dir
			velocity.x = strafe.x
			velocity.z = strafe.z

			if cooldown_timer <= 0:
				state = State.ATTACK

	move_and_slide()

	# Stay in bounds
	global_position.x = clampf(global_position.x, -23.0, 23.0)
	global_position.z = clampf(global_position.z, -23.0, 23.0)


func pick_roam_target() -> void:
	roam_target = global_position + Vector3(randf_range(-8, 8), 0, randf_range(-8, 8))
	roam_target.x = clampf(roam_target.x, -20.0, 20.0)
	roam_target.z = clampf(roam_target.z, -20.0, 20.0)


func throw_snowball(target: Node3D) -> void:
	var target_pos := target.global_position + Vector3.UP * 1.0
	var spawn_origin := global_position + Vector3.UP * 1.2
	var to_target := target_pos - spawn_origin
	var dist := to_target.length()

	# Add upward arc proportional to distance, plus slight inaccuracy
	var inaccuracy := Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3))
	var throw_dir := (to_target + Vector3.UP * dist * 0.25 + inaccuracy).normalized()
	var spawn_pos := spawn_origin + throw_dir * 1.0

	var snowball: RigidBody3D = snowball_scene.instantiate()
	get_tree().current_scene.add_child(snowball)
	snowball.global_position = spawn_pos
	snowball.add_collision_exception_with(self)
	snowball.apply_impulse(throw_dir * throw_force)


func take_hit() -> void:
	health -= 1
	# Flash the mesh red briefly
	var mat: StandardMaterial3D = mesh.get_surface_override_material(0)
	if mat:
		var original_color := mat.albedo_color
		mat.albedo_color = Color(1, 1, 1, 1)
		get_tree().create_timer(0.15).timeout.connect(func(): mat.albedo_color = original_color)
	if health <= 0:
		queue_free()
