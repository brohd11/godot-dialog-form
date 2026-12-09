extends HBoxContainer
## Path field: label, line edit and a browse button. In the editor the button opens an EditorFileDialog
## (res:// filesystem), at runtime a FileDialog. mode: "file" (open), "save" or "dir".

const UResource = preload("uid://xwy6i4dlbtvs") #! resolve UtilR.Resources.UResource

var line_edit := LineEdit.new()
var browse := Button.new()
var mode := "file"
var filters := PackedStringArray()

signal path_changed(path: String)


func _init(label := "", placeholder := "", p_mode := "file", p_filters := PackedStringArray()) -> void:
	mode = p_mode
	filters = p_filters
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if label != "":
		var l := Label.new()
		l.text = label
		add_child(l)
	add_child(line_edit)
	line_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line_edit.placeholder_text = placeholder
	line_edit.text_changed.connect(func(t: String) -> void: path_changed.emit(t))
	add_child(browse)
	browse.icon = UResource.load_or_get_icon("Folder")
	browse.tooltip_text = "Browse"
	browse.pressed.connect(_open_dialog)


func get_text() -> String:
	return line_edit.text


func set_text(t: String) -> void:
	line_edit.text = t


func _open_dialog() -> void:
	var dlg: Window
	# Created by name so this script still loads in exported games, where EditorFileDialog is absent.
	if Engine.is_editor_hint() and ClassDB.class_exists(&"EditorFileDialog"):
		dlg = ClassDB.instantiate(&"EditorFileDialog")
	else:
		dlg = FileDialog.new()
	match mode:
		"dir": dlg.set(&"file_mode", FileDialog.FILE_MODE_OPEN_DIR)
		"save": dlg.set(&"file_mode", FileDialog.FILE_MODE_SAVE_FILE)
		_: dlg.set(&"file_mode", FileDialog.FILE_MODE_OPEN_FILE)
	dlg.set(&"access", FileDialog.ACCESS_RESOURCES)
	if not filters.is_empty():
		dlg.set(&"filters", filters)
	var cur := line_edit.text
	if cur != "":
		dlg.set(&"current_dir", cur if mode == "dir" else cur.get_base_dir())
		if mode != "dir":
			dlg.set(&"current_file", cur.get_file())
	var picked := func(p: String) -> void:
		line_edit.text = p
		path_changed.emit(p)
	dlg.connect(&"dir_selected", picked)
	dlg.connect(&"file_selected", picked)
	dlg.close_requested.connect(dlg.queue_free)
	dlg.visibility_changed.connect(func() -> void:
		if not dlg.visible:
			dlg.queue_free())
	get_window().add_child(dlg)  # the form window is always on top; a root child would open behind it
	dlg.popup_centered_ratio(0.5)
