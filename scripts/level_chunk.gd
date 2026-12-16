@tool
class_name LevelChunk
extends Node3D
## One streamable piece of the level. Author it as its own scene.
##
## Convention (everything is in the chunk's local space):
##  - The chunk's origin is its entry, facing -Z. Entry must sit at the origin.
##  - [code]Exit[/code] (a Marker3D) is where the next chunk plugs in. Its -Z axis points
##    along the path, so the next chunk's entry is placed on this transform.
##  - [code]Path[/code] (a Path3D at the origin) holds this chunk's piece of the spline. It
##    starts at the entry and ends at the exit, heading the same way as both sockets.
## The editor shows a warning on the root if the chunk breaks this convention.

## Path to the Marker3D where the previous chunk plugs in.
@export var entry_path: NodePath = ^"Entry"

## Path to the Marker3D where the next chunk plugs in.
@export var exit_path: NodePath = ^"Exit"

## Path to the Path3D holding this chunk's spline segment.
@export var spline_path: NodePath = ^"Path"

## Largest gap in metres allowed between a socket and the end of the spline.
const POSITION_TOLERANCE := 0.05

## Smallest dot product allowed between a socket heading and the spline heading.
const HEADING_TOLERANCE := 0.995

## Metres either side of an end of the spline used to measure its heading.
const HEADING_SAMPLE := 0.5


func get_entry() -> Marker3D:
	return get_node_or_null(entry_path) as Marker3D


func get_exit() -> Marker3D:
	return get_node_or_null(exit_path) as Marker3D


func get_spline() -> Path3D:
	return get_node_or_null(spline_path) as Path3D


## The spline segment, in the chunk's local space (null if the chunk has no Path).
func get_curve() -> Curve3D:
	var spline := get_spline()
	return spline.curve if spline != null else null


## Length in metres of the spline segment.
func get_length() -> float:
	var curve := get_curve()
	return curve.get_baked_length() if curve != null else 0.0


## Entry socket relative to the chunk root (identity by convention).
func get_entry_transform() -> Transform3D:
	var entry_marker := get_entry()
	return entry_marker.transform if entry_marker != null else Transform3D.IDENTITY


## Exit socket relative to the chunk root: place the next chunk's origin here.
func get_exit_transform() -> Transform3D:
	var exit_marker := get_exit()
	return exit_marker.transform if exit_marker != null else Transform3D.IDENTITY


func _get_configuration_warnings() -> PackedStringArray:
	var warnings := PackedStringArray()
	var entry_marker := get_entry()
	var exit_marker := get_exit()
	var curve := get_curve()
	if entry_marker == null:
		warnings.append("Missing Marker3D at entry_path (default: Entry).")
	if exit_marker == null:
		warnings.append("Missing Marker3D at exit_path (default: Exit).")
	if get_spline() == null:
		warnings.append("Missing Path3D at spline_path (default: Path).")
	elif curve == null or curve.point_count < 2:
		warnings.append("The Path3D needs a curve with at least 2 points.")
	if not warnings.is_empty():
		return warnings

	var length: float = curve.get_baked_length()
	var spline_start: Vector3 = curve.sample_baked(0.0)
	var spline_end: Vector3 = curve.sample_baked(length)
	var start_heading: Vector3 = _heading(curve, 0.0, length)
	var end_heading: Vector3 = _heading(curve, length, length)
	var entry_transform: Transform3D = get_entry_transform()
	var exit_transform: Transform3D = get_exit_transform()

	if not entry_transform.is_equal_approx(Transform3D.IDENTITY):
		warnings.append("Entry must sit at the chunk origin with no rotation.")
	if spline_start.distance_to(entry_transform.origin) > POSITION_TOLERANCE:
		warnings.append("The spline does not start at the Entry socket.")
	if spline_end.distance_to(exit_transform.origin) > POSITION_TOLERANCE:
		warnings.append("The spline does not end at the Exit socket.")
	if start_heading.dot(-entry_transform.basis.z) < HEADING_TOLERANCE:
		warnings.append("The spline does not start heading along the Entry's -Z.")
	if end_heading.dot(-exit_transform.basis.z) < HEADING_TOLERANCE:
		warnings.append("The spline does not end heading along the Exit's -Z.")
	return warnings


## Direction of the spline at [param offset], measured over a short window.
func _heading(curve: Curve3D, offset: float, length: float) -> Vector3:
	var behind: Vector3 = curve.sample_baked(maxf(offset - HEADING_SAMPLE, 0.0))
	var ahead: Vector3 = curve.sample_baked(minf(offset + HEADING_SAMPLE, length))
	return (ahead - behind).normalized()
