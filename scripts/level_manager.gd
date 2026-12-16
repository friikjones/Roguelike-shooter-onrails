@tool
class_name LevelManager
extends Node
## Holds the ordered list of chunk scenes the level is streamed from.
##
## Chunks are plain scene files (each with a LevelChunk root) and are streamed in the
## order they appear in [member chunks]. Add, remove or reorder entries in the inspector.

## The chunk scenes, in streaming order.
@export var chunks: Array[PackedScene] = []:
	set(value):
		chunks = value
		update_configuration_warnings()


## Number of chunks in the list.
func get_chunk_count() -> int:
	return chunks.size()


## The chunk scene at [param index], or null when the index is out of range.
func get_chunk(index: int) -> PackedScene:
	if index < 0 or index >= chunks.size():
		return null
	return chunks[index]


func _get_configuration_warnings() -> PackedStringArray:
	var warnings := PackedStringArray()
	if chunks.is_empty():
		warnings.append("The chunk list is empty: add at least one chunk scene.")
	for index in chunks.size():
		if chunks[index] == null:
			warnings.append("Chunk %d is empty: assign a scene or remove the slot." % index)
	return warnings
