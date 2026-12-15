class_name PlayerMovement
extends Node3D
## Moves the player inside the gameplay plane from the move_* input actions.
##
## The input only chooses a heading; the speed behind it is a single value that is
## independent of direction. The player has real inertia:
##  - While input is held, a target velocity is built from the heading and a speed that
##    climbs along [member acceleration_curve] over [member acceleration_time] seconds
##    up to [member max_speed]. The actual velocity chases that target no faster than
##    [member steering_acceleration], so turning or reversing means braking through
##    zero first instead of snapping to the new direction.
##  - When input is released there is no ramp down: the player coasts on inertia and
##    speed bleeds off through [member drag] until it drops under [member stop_speed].
## A gamepad stick tilted part-way caps the target speed at that fraction of max speed.
## The player is kept inside the plane's rectangle, shrunk by [member edge_padding].

## Speed in metres per second at full input once fully accelerated.
@export_range(0.0, 100.0, 0.1, "or_greater") var max_speed: float = 12.0

## Seconds the acceleration curve takes to go from standstill to max speed.
@export_range(0.01, 5.0, 0.01, "or_greater") var acceleration_time: float = 0.45

## Target speed over time while input is held. x: 0..1 of acceleration_time, y: 0..1 of max speed.
@export var acceleration_curve: Curve

## How fast the velocity can change toward its target, in metres per second squared.
## This is the turning and braking inertia: low is heavy and slow to turn or reverse,
## high is snappy. It also caps how quickly the speed curve can be followed.
@export_range(1.0, 1000.0, 1.0, "or_greater") var steering_acceleration: float = 80.0

## Inertia once input is released: how quickly the player stops coasting. Speed decays
## by a constant share each second, so a higher value stops sooner and a lower one
## glides further. Coasting distance is roughly speed / drag.
@export_range(0.0, 100.0, 0.1, "or_greater") var drag: float = 8.0

## Coasting below this speed in metres per second snaps to a stop.
@export_range(0.0, 5.0, 0.01, "or_greater") var stop_speed: float = 0.3

## Seconds the heading is held when a key or stick eases off while still moving.
## Fingers never lift two keys at the same instant, so without this a diagonal
## would snap to straight horizontal or vertical just before release.
@export_range(0.0, 0.5, 0.005) var release_grace: float = 0.1

## Gap in metres kept between the player's centre and the plane's edge.
@export_range(0.0, 10.0, 0.05, "or_greater") var edge_padding: float = 0.5

## Path to the MeshInstance3D (QuadMesh) that defines the plane's bounds.
@export var plane_path: NodePath = ^"../GameplayPlane"

## Current velocity in the plane's local space, metres per second.
var velocity: Vector2 = Vector2.ZERO

const CURVE_SEARCH_STEPS := 64

var _holding: bool = false
var _direction: Vector2 = Vector2.ZERO
var _accel_elapsed: float = 0.0
var _turn_delay: float = 0.0
var _previous_raw_length: float = 0.0


func _physics_process(delta: float) -> void:
	# Up is positive, matching the non-inverted move_up action.
	var input: Vector2 = Input.get_vector("move_left", "move_right", "move_down", "move_up")
	var tilt: float = input.length()

	if tilt > 0.0:
		# Raw axes (before normalising) show when one key of a pair has been lifted.
		var raw := Vector2(
			Input.get_axis("move_left", "move_right"),
			Input.get_axis("move_down", "move_up"))
		_accelerate(input / tilt, tilt, raw.length(), delta)
	else:
		_coast(delta)

	var target := Vector2(position.x, position.y) + velocity * delta
	var limit: Vector2 = _get_limit()
	var clamped: Vector2 = target.clamp(-limit, limit)
	# Pressed against an edge, that axis has nowhere to go: drop its velocity so the
	# player can leave the wall immediately instead of braking out of it.
	if not is_equal_approx(clamped.x, target.x):
		velocity.x = 0.0
	if not is_equal_approx(clamped.y, target.y):
		velocity.y = 0.0
	position = Vector3(clamped.x, clamped.y, position.z)


func _accelerate(direction: Vector2, tilt: float, raw_length: float, delta: float) -> void:
	if not _holding:
		# Pressing again while moving picks the curve up at the current speed.
		_holding = true
		_accel_elapsed = _time_for_fraction(_speed_fraction())
		_direction = direction
		_turn_delay = 0.0
	else:
		_steer(direction, raw_length, delta)
	_previous_raw_length = raw_length
	_accel_elapsed = minf(_accel_elapsed + delta, acceleration_time)

	var fraction: float = minf(_sample_acceleration(_accel_elapsed / acceleration_time), tilt)
	var target_velocity: Vector2 = _direction * fraction * max_speed
	velocity = velocity.move_toward(target_velocity, steering_acceleration * delta)


## Turns toward [param wanted]. Adding input turns at once; easing off waits out
## [member release_grace] first so a staggered key release cannot bend the heading.
func _steer(wanted: Vector2, raw_length: float, delta: float) -> void:
	if raw_length < _previous_raw_length - 0.001:
		_turn_delay = release_grace
	if wanted.is_equal_approx(_direction):
		_turn_delay = 0.0
	elif _turn_delay > 0.0:
		_turn_delay -= delta
	else:
		_direction = wanted


## No input: keep the heading and let drag eat the speed.
func _coast(delta: float) -> void:
	_holding = false
	_previous_raw_length = 0.0
	_turn_delay = 0.0
	if velocity == Vector2.ZERO:
		return
	velocity *= exp(-drag * delta)
	if velocity.length() < stop_speed:
		velocity = Vector2.ZERO


## Current speed as a 0..1 fraction of max speed.
func _speed_fraction() -> float:
	if max_speed <= 0.0:
		return 0.0
	return clampf(velocity.length() / max_speed, 0.0, 1.0)


## Seconds into the acceleration curve at which it reaches [param fraction].
func _time_for_fraction(fraction: float) -> float:
	if fraction <= 0.0:
		return 0.0
	for step in range(CURVE_SEARCH_STEPS + 1):
		var x: float = float(step) / CURVE_SEARCH_STEPS
		if _sample_acceleration(x) >= fraction:
			return x * acceleration_time
	return acceleration_time


func _sample_acceleration(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	if acceleration_curve == null:
		return x
	return clampf(acceleration_curve.sample(x), 0.0, 1.0)


## Returns how far from the plane's centre the player may travel on each axis.
func _get_limit() -> Vector2:
	var plane := get_node_or_null(plane_path) as MeshInstance3D
	if plane == null or not plane.mesh is QuadMesh:
		return Vector2(INF, INF)
	var quad := plane.mesh as QuadMesh
	return (quad.size * 0.5 - Vector2(edge_padding, edge_padding)).max(Vector2.ZERO)
