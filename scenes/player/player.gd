extends CharacterBody3D

@export var move_speed := 5.0
@export var sprint_speed := 8.0
@export var mouse_sensitivity := 0.002
@export var jump_velocity := 5.0
@export var throw_force := 15.0
@export var throw_cooldown_time := 0.3
@export var max_health := 3

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var throw_cooldown := 0.0
var health: int
var snowball_scene: PackedScene = preload("res://scenes/snowball/snowball.tscn")

@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D
@onready var mesh: MeshInstance3D = $MeshInstance3D
@onready var health_label: Label = $HUD/HealthLabel


func _ready() -> void:
	add_to_group("player")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	health = max_health
	update_health_label()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		camera_pivot.rotate_y(-event.relative.x * mouse_sensitivity)
		spring_arm.rotate_x(-event.relative.y * mouse_sensitivity)
		spring_arm.rotation.x = clampf(spring_arm.rotation.x, -PI / 3, PI / 6)

	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			throw_snowball()
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	if throw_cooldown > 0:
		throw_cooldown -= delta

	if not is_on_floor():
		velocity.y -= gravity * delta

	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var direction := (camera_pivot.global_basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()

	var speed := sprint_speed if Input.is_action_pressed("sprint") else move_speed

	if direction:
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
		mesh.rotation.y = atan2(-direction.x, -direction.z)
	else:
		velocity.x = move_toward(velocity.x, 0, speed)
		velocity.z = move_toward(velocity.z, 0, speed)

	move_and_slide()

	# Respawn if fallen off the map
	if global_position.y < -10:
		respawn()


func throw_snowball() -> void:
	if throw_cooldown > 0:
		return
	throw_cooldown = throw_cooldown_time

	var snowball: RigidBody3D = snowball_scene.instantiate()
	get_tree().current_scene.add_child(snowball)

	var throw_dir := -camera.global_basis.z
	var spawn_pos := global_position + Vector3.UP * 1.2 + throw_dir * 1.0
	snowball.global_position = spawn_pos
	snowball.add_collision_exception_with(self)
	snowball.apply_impulse(throw_dir * throw_force)


func take_hit() -> void:
	health -= 1
	update_health_label()
	# Brief white flash
	var mat: StandardMaterial3D = mesh.get_surface_override_material(0)
	if mat:
		var original_color := mat.albedo_color
		mat.albedo_color = Color(1, 1, 1, 1)
		get_tree().create_timer(0.15).timeout.connect(func(): mat.albedo_color = original_color)
	if health <= 0:
		respawn()


func respawn() -> void:
	global_position = Vector3(0, 2, 0)
	velocity = Vector3.ZERO
	health = max_health
	update_health_label()


func update_health_label() -> void:
	if health_label:
		health_label.text = "HP: %d / %d" % [health, max_health]
