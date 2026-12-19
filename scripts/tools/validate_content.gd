extends SceneTree
## Checks the story data under data/ against docs/content-format.md and
## prints every problem. Exit code 1 if there are errors.
##   godot --headless --path . -s scripts/tools/validate_content.gd


func _initialize() -> void:
	var validator := ContentValidator.new()
	var ok := validator.run()
	for w in validator.warnings:
		print("warning: ", w)
	for e in validator.errors:
		print("ERROR: ", e)
	print("%d errors, %d warnings" % [validator.errors.size(), validator.warnings.size()])
	quit(0 if ok else 1)
