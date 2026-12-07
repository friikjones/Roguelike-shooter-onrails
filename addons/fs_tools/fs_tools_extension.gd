@tool
class_name FsToolsExtension
extends MCPToolkitExtension
## Editor-side filesystem helpers: rescan the project and list/count assets.
##
## Registers [code]fs.rescan[/code] and [code]fs.list[/code]. They replace the
## retired editor_refresh / asset_list tools using EditorFileSystem directly.

const MAX_LIST := 500


func register(registry: MCPToolkitCommandRegistry, server: Node) -> void:
	registry.add("fs.rescan", _rescan,
		MCPToolkitExtensionOptions.new("Rescan the project filesystem (picks up new, changed or deleted files), wait until idle, and return file counts by extension") \
			.mark_scene_independent() \
			.with_timeout_ms(120000) \
			.with_input_schema({
				"type": "object",
				"properties": {
					"timeout_ms": {"type": "integer", "description": "Max wait for the scan to finish (default 60000)"},
				},
			}))
	registry.add("fs.list", _list,
		MCPToolkitExtensionOptions.new("List res:// files, optionally filtered by extension and path prefix. Paged by limit.") \
			.mark_read_only() \
			.mark_scene_independent() \
			.with_input_schema({
				"type": "object",
				"properties": {
					"extension": {"type": "string", "description": "File extension without dot, e.g. gltf"},
					"path_prefix": {"type": "string", "description": "res:// prefix to restrict to"},
					"limit": {"type": "integer", "description": "Max files returned (default 100, cap 500)"},
				},
			}))


func _collect(extension: String, prefix: String) -> Dictionary:
	var counts: Dictionary = {}
	var files: Array = []
	var stack: Array = [EditorInterface.get_resource_filesystem().get_filesystem()]
	while stack.size() > 0:
		var dir: EditorFileSystemDirectory = stack.pop_back()
		for i in dir.get_subdir_count():
			stack.append(dir.get_subdir(i))
		for i in dir.get_file_count():
			var path: String = dir.get_file_path(i)
			if prefix != "" and not path.begins_with(prefix):
				continue
			var ext: String = path.get_extension()
			if extension != "" and ext != extension:
				continue
			counts[ext] = int(counts.get(ext, 0)) + 1
			files.append(path)
	return {"counts": counts, "files": files}


func _rescan(params: Dictionary) -> Dictionary:
	var timeout_ms: int = int(params.get("timeout_ms", 60000))
	var fs := EditorInterface.get_resource_filesystem()
	fs.scan()
	var waited := 0
	# Give the scan a moment to start, then wait for it to finish.
	await Engine.get_main_loop().create_timer(0.2).timeout
	while fs.is_scanning() and waited < timeout_ms:
		await Engine.get_main_loop().create_timer(0.25).timeout
		waited += 250
	if fs.is_scanning():
		return MCPToolkitError.fail("TIMEOUT", "scan still running after %d ms" % timeout_ms,
			"Call fs.rescan again; large imports can take a while.")
	var data := _collect("", "")
	var total: int = (data["files"] as Array).size()
	return MCPToolkitSuccess.ok({"waited_ms": waited, "total_files": total, "counts": data["counts"]})


func _list(params: Dictionary) -> Dictionary:
	var extension: String = str(params.get("extension", ""))
	var prefix: String = str(params.get("path_prefix", ""))
	var limit: int = clampi(int(params.get("limit", 100)), 1, MAX_LIST)
	var data := _collect(extension, prefix)
	var files: Array = data["files"]
	var total: int = files.size()
	var page: Array = files.slice(0, limit)
	return MCPToolkitSuccess.ok({
		"total_files": total,
		"returned": page.size(),
		"has_more": total > limit,
		"counts": data["counts"],
		"files": page,
	})
