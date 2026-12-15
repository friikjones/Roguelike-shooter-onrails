@tool
class_name LevelAnchor
extends Path3D
## Pins a point of this path to a fixed anchor by moving the path (and its children).
##
## The player and camera never move. Instead this node's transform is recomputed
## every frame so that the point at [member progress] sits exactly on
## [member anchor] with the path's forward direction pointing along the anchor's
## -Z axis. Anything parented under this path (level chunks, props) travels with it.

## Path to the node this path is pinned to: the gameplay plane rig the player sits in.
@export var anchor_path: NodePath = ^"../PlaneRig":
	set(value):
		anchor_path = value
		_update()

## Distance in metres along the path that sits on the anchor.
@export_range(0.0, 1000.0, 0.1, "or_greater") var progress: float = 0.0:
	set(value):
		progress = value
		_update()

## Half-width in metres of the window used to measure the path's direction.
const DIRECTION_STEP := 0.5

var anchor: Node3D


func _ready() -> void:
	_update()


func _process(_delta: float) -> void:
	_update()


func _update() -> void:
	if curve == null or not is_inside_tree():
		return
	anchor = get_node_or_null(anchor_path) as Node3D
	if anchor == null:
		return
	var length: float = curve.get_baked_length()
	if length <= 0.0:
		return

	var distance: float = clampf(progress, 0.0, length)
	var point: Vector3 = curve.sample_baked(distance)
	var ahead: Vector3 = curve.sample_baked(minf(distance + DIRECTION_STEP, length))
	var behind: Vector3 = curve.sample_baked(maxf(distance - DIRECTION_STEP, 0.0))

	var forward: Vector3 = ahead - behind
	if forward.length_squared() < 0.000001:
		return
	forward = forward.normalized()

	var up: Vector3 = Vector3.UP
	if absf(forward.dot(up)) > 0.999:
		up = Vector3.BACK

	# Where the pinned point sits relative to this node, facing along the path.
	var local_frame := Transform3D(Basis.looking_at(forward, up), point)
	var target: Transform3D = anchor.global_transform * local_frame.affine_inverse()
	if not global_transform.is_equal_approx(target):
		global_transform = target
