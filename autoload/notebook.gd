extends Node
## Cal's field notebook: clues found, journal notes, photos, telemetry
## bearings, pencil marks on the map and answers to the notebook's questions.

signal clue_added(id: String)
signal note_added(text: String)
signal photo_added(photo: Dictionary)
signal bearing_added(bearing: Dictionary)
signal marks_changed
signal question_answered(question_id: String, answer_id: String, correct: bool)

var clues: Array[String] = []
## {"day", "text"}
var notes: Array[Dictionary] = []
## {"file" (user:// png), "subjects" (spawn ids in frame), "day", "hour", "caption"}
var photos: Array[Dictionary] = []
## {"x", "z" (where Cal stood), "angle" (degrees clockwise from north), "collar", "day", "strength" (0-1)}
var bearings: Array[Dictionary] = []
## {"x", "z", "label"}
var marks: Array[Dictionary] = []
## question id -> answer id
var answers: Dictionary = {}


func reset() -> void:
	clues.clear()
	notes.clear()
	photos.clear()
	bearings.clear()
	marks.clear()
	answers.clear()
	marks_changed.emit()


func has_clue(id: String) -> bool:
	return id in clues


## Adds a clue once. Returns true if it is new.
## In co-op a crew member's game sends what it adds to the host's game too
## (Coop.forward); everyone shares one notebook.
func add_clue(id: String) -> bool:
	if id in clues:
		return false
	if Coop.forwarding():
		Coop.forward(&"Notebook", &"add_clue", [id])
	if Content.clue(id).is_empty():
		push_warning("Notebook: unknown clue '%s'" % id)
	clues.append(id)
	clue_added.emit(id)
	return true


func add_note(text: String) -> void:
	if Coop.forwarding():
		Coop.forward(&"Notebook", &"add_note", [text])
	notes.append({"day": GameState.day, "text": text})
	note_added.emit(text)


func add_photo(file: String, subjects: Array, hour: float, caption: String = "") -> Dictionary:
	if Coop.forwarding():
		Coop.forward(&"Notebook", &"add_photo", [file, subjects, hour, caption])
	var photo := {"file": file, "subjects": subjects.duplicate(), "day": GameState.day, "hour": hour, "caption": caption}
	photos.append(photo)
	photo_added.emit(photo)
	return photo


func add_bearing(position: Vector3, angle_deg: float, collar: String, strength: float) -> Dictionary:
	if Coop.forwarding():
		Coop.forward(&"Notebook", &"add_bearing", [position, angle_deg, collar, strength])
	var bearing := {"x": position.x, "z": position.z, "angle": fposmod(angle_deg, 360.0), "collar": collar,
		"day": GameState.day, "strength": strength}
	bearings.append(bearing)
	bearing_added.emit(bearing)
	return bearing


func bearings_for(collar: String, today_only: bool = true) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for b in bearings:
		if b["collar"] == collar and (not today_only or int(b["day"]) == GameState.day):
			result.append(b)
	return result


## How many of today's bearings on a collar were taken from spots at least
## `spacing` meters apart from each other.
func spread_bearings(collar: String, spacing: float) -> int:
	var spots: Array[Vector2] = []
	for b in bearings_for(collar):
		var p := Vector2(float(b["x"]), float(b["z"]))
		var far := true
		for s in spots:
			if s.distance_to(p) < spacing:
				far = false
				break
		if far:
			spots.append(p)
	return spots.size()


func add_mark(x: float, z: float, label: String = "") -> void:
	if Coop.forwarding():
		Coop.forward(&"Notebook", &"add_mark", [x, z, label])
	marks.append({"x": x, "z": z, "label": label})
	marks_changed.emit()


func remove_mark_near(x: float, z: float, within: float) -> bool:
	if Coop.forwarding():
		Coop.forward(&"Notebook", &"remove_mark_near", [x, z, within])
	for i in marks.size():
		if Vector2(float(marks[i]["x"]) - x, float(marks[i]["z"]) - z).length() < within:
			marks.remove_at(i)
			marks_changed.emit()
			return true
	return false


## Whether an answer can be picked: all the clues it needs are found.
func can_answer(question: Dictionary, answer_id: String) -> bool:
	for a: Dictionary in question.get("answers", []):
		if a.get("id", "") == answer_id:
			for clue_id: Variant in a.get("needs", []):
				if not has_clue(str(clue_id)):
					return false
			return true
	return false


## Records an answer. A correct one runs the question's effects. Returns
## whether it was correct; false too when the answer can't be picked yet.
func answer(question_id: String, answer_id: String) -> bool:
	for q: Dictionary in Content.questions():
		if q.get("id", "") != question_id:
			continue
		if not can_answer(q, answer_id):
			return false
		var correct: bool = q.get("correct", "") == answer_id
		var first_time: bool = answers.get(question_id, "") != answer_id
		if Coop.forwarding():
			# The host's game runs the answer's effects; this one only shows it.
			Coop.forward(&"Notebook", &"answer", [question_id, answer_id])
			answers[question_id] = answer_id
			question_answered.emit(question_id, answer_id, correct)
			return correct
		answers[question_id] = answer_id
		if correct and first_time:
			GameState.apply(q.get("effects", []))
		question_answered.emit(question_id, answer_id, correct)
		return correct
	return false


func to_dict() -> Dictionary:
	return {"clues": clues.duplicate(), "notes": notes.duplicate(true), "photos": photos.duplicate(true),
		"bearings": bearings.duplicate(true), "marks": marks.duplicate(true), "answers": answers.duplicate()}


func from_dict(data: Dictionary) -> void:
	reset()
	for c: Variant in data.get("clues", []):
		clues.append(str(c))
	for n: Variant in data.get("notes", []):
		notes.append(n)
	for p: Variant in data.get("photos", []):
		photos.append(p)
	for b: Variant in data.get("bearings", []):
		bearings.append(b)
	for m: Variant in data.get("marks", []):
		marks.append(m)
	answers = (data.get("answers", {}) as Dictionary).duplicate()
	marks_changed.emit()
