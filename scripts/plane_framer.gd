@tool
class_name PlaneFramer
extends Node3D
## Places the gameplay plane in front of the camera and sizes it to fill the 16:9 view.
##
## The plane sits [member distance] metres straight ahead of the camera, facing it,
## and is sized to the visible 16:9 area at that distance minus the margins. Margins
## are fractions of the view on each side, so they do not depend on the resolution:
## 0.1 leaves 10% of the view width empty on the left and 10% on the right.

## The game is locked to this aspect ratio (see the project's stretch settings).
const ASPECT := 16.0 / 9.0

## Path to the camera the plane is framed against.
@export var camera_path: NodePath = ^"../Camera":
	set(value):
		camera_path = value
		_update()

## Path to the MeshInstance3D (QuadMesh) that visualises the plane.
@export var plane_path: NodePath = ^"GameplayPlane":
	set(value):
		plane_path = value
		_update()

## Distance in metres from the camera to the gameplay plane.
@export_range(1.0, 200.0, 0.1, "or_greater") var distance: float = 10.0:
	set(value):
		distance = value
		_update()

## Fraction of the view width left empty on each side of the plane.
@export_range(0.0, 0.45, 0.005) var margin_horizontal: float = 0.1:
	set(value):
		margin_horizontal = value
		_update()

## Fraction of the view height left empty above and below the plane.
@export_range(0.0, 0.45, 0.005) var margin_vertical: float = 0.1:
	set(value):
		margin_vertical = value
		_update()


func _ready() -> void:
	_update()


func _process(_delta: float) -> void:
	_update()


## Returns the plane size in metres for the current camera, distance and margins.
func get_plane_size(camera: Camera3D) -> Vector2:
	var half_fov: float = deg_to_rad(camera.fov) * 0.5
	var view := Vector2.ZERO
	if camera.keep_aspect == Camera3D.KEEP_HEIGHT:
		view.y = 2.0 * distance * tan(half_fov)
		view.x = view.y * ASPECT
	else:
		view.x = 2.0 * distance * tan(half_fov)
		view.y = view.x / ASPECT
	return Vector2(view.x * (1.0 - 2.0 * margin_horizontal), view.y * (1.0 - 2.0 * margin_vertical))


func _update() -> void:
	if not is_inside_tree():
		return
	var camera := get_node_or_null(camera_path) as Camera3D
	if camera == null:
		return

	var basis: Basis = camera.global_basis.orthonormalized()
	var target := Transform3D(basis, camera.global_position + basis * Vector3(0.0, 0.0, -distance))
	if not global_transform.is_equal_approx(target):
		global_transform = target

	var plane := get_node_or_null(plane_path) as MeshInstance3D
	if plane == null or not plane.mesh is QuadMesh:
		return
	var quad := plane.mesh as QuadMesh
	var plane_size: Vector2 = get_plane_size(camera)
	if not quad.size.is_equal_approx(plane_size):
		quad.size = plane_size
