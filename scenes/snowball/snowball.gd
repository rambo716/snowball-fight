extends RigidBody3D

var impact_scene: PackedScene = preload("res://scenes/snowball/snowball_impact.tscn")


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	get_tree().create_timer(5.0).timeout.connect(queue_free)


func _on_body_entered(body: Node) -> void:
	var impact := impact_scene.instantiate()
	impact.global_position = global_position
	get_tree().current_scene.add_child(impact)

	if body.has_method("take_hit"):
		body.take_hit()

	queue_free()
