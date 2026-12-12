@tool
class_name DialogForm
extends Dialogs.Base.General

const LineEditField = preload("uid://cb6uaovp8vguo") # line_edit.gd
const BoolField = preload("uid://dkgl215oxf3kk") # bool.gd
const PathField = preload("fields/path.gd")
const LineSlider = preload("uid://dgkq7atn21a7j") #! resolve UIRuntime.LineSlider
const VectorContainer = preload("uid://dmxa5afpv756t") #! resolve UIRuntime.VectorContainer
const UIScale = preload("res://addons/_lib/ui_runtime/src/ui_scale.gd") #! resolve UIRuntime.UIScale

## Fixed width of the label column for spinbox / option rows, so fields line up.
const LABEL_WIDTH = 180

var _form_build_data = {}
var constructed_data = {}
var _body_box: VBoxContainer

## Emitted once the fields exist, before the form waits for an answer: prefill or wire callbacks here
## (get_control / set_value).
signal fields_built

func _init(form_build_data:Dictionary, _root_node=null) -> void:
	_set_root_node(_root_node)
	_form_build_data = form_build_data

	_title = _form_build_data.get(Keys.TITLE, _title)
	default_size = _form_build_data.get(Keys.SIZE, default_size)


func add_bool(_name, icon=null, default:=false, target:TargetSection=TargetSection.BODY):
	_form_build_data[_name] = {
		Keys.TYPE: "bool",
		Keys.ICON: icon,
		Keys.DEFAULT: default,
		Keys.TARGET: target
	}


func show_dialog() -> Response:
	_build_dialog()
	_build_fields()
	fields_built.emit()
	var confirm_text = _form_build_data.get(Keys.CONFIRM_TEXT)
	if confirm_text != null:
		dialog.confirm_button.text = str(confirm_text)
	dialog.initial_position = Window.WINDOW_INITIAL_POSITION_CENTER_SCREEN_WITH_MOUSE_FOCUS
	root_node.add_child(dialog)

	if not constructed_data.is_empty():
		var first_field = constructed_data.values()[0]
		if first_field is LineEditField:
			first_field.line_edit.grab_focus()
	return await handled


func _build_fields():
	for _name in _form_build_data.keys():
		var data = _form_build_data.get(_name)
		if data is not Dictionary:
			continue
		_add_field(_name, data)


func _on_confirmed():
	_emit_handled(get_data())

func _on_canceled():
	_emit_cancel()


## Typed values of every field: bool, String (LineEdit, path), int / float (spinboxes, sliders), the
## chosen value (option), Vector2 / Vector3 (vector2 / vector3). Headers and labels have no value.
func get_data():
	var data = {}
	for _name in constructed_data.keys():
		if _type_of(_name) == "header":
			continue
		data[_name] = get_value(_name)
	return data


func get_value(_name):
	var control = constructed_data.get(_name)
	if control == null:
		return null
	match _type_of(_name):
		null: return control
		"bool": return control.button_pressed
		"LineEdit", "path": return control.get_text()
		"int_spinbox": return int(control.get_meta(&"spin").value)
		"float_spinbox": return float(control.get_meta(&"spin").value)
		"int_slider": return int(round(control.value))
		"float_slider": return float(control.value)
		"vector2", "vector3": return control.get_value()
		"option":
			var ob: OptionButton = control.get_meta(&"option")
			var values: Array = control.get_meta(&"values")
			return values[ob.selected] if ob.selected >= 0 and ob.selected < values.size() else null
	return null


## Sets a field after the form is built (prefill from detected values). Option fields take a value.
func set_value(_name, value) -> void:
	var control = constructed_data.get(_name)
	if control == null:
		var data = _form_build_data.get(_name)
		if data is Dictionary:
			data[Keys.DEFAULT] = value  # not built yet: becomes the default
		return
	match _type_of(_name):
		"bool": control.button_pressed = bool(value)
		"LineEdit": control.line_edit.text = str(value)
		"path": control.set_text(str(value))
		"int_spinbox", "float_spinbox": control.get_meta(&"spin").value = value
		"int_slider", "float_slider": control.set_value_no_signal(value)
		"vector2", "vector3": control.set_value_no_signal(value)
		"option":
			var i: int = control.get_meta(&"values").find(value)
			if i >= 0:
				control.get_meta(&"option").select(i)


## The built control of a field (a row container for spinbox / option / vector fields).
func get_control(_name) -> Control:
	return constructed_data.get(_name)


func _type_of(_name):
	var build_data = _form_build_data.get(_name)
	return build_data.get(Keys.TYPE) if build_data is Dictionary else null


func add_custom_field(_name, control:Control, target_section:TargetSection=TargetSection.BODY):
	_build_dialog() # ensure this has been setup
	constructed_data[_name] = control
	_section(target_section).add_child(control)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL


## Body fields go in a scroll container so long forms fit; the scrollbar shows only when needed.
func _section(target) -> Control:
	match target:
		TargetSection.HEADER: return dialog.header
		TargetSection.FOOTER: return dialog.footer
	if not is_instance_valid(_body_box):
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dialog.body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		dialog.body.add_child(scroll)
		_body_box = VBoxContainer.new()
		_body_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(_body_box)
	return _body_box


func _add_field(_name, data):
	var type = data.get(Keys.TYPE)
	var icon = data.get(Keys.ICON)
	var label: String = str(data.get(Keys.LABEL, _name))
	var control
	match type:
		"bool":
			control = BoolField.get_check(label, icon)
			control.button_pressed = data.get(Keys.DEFAULT, false)
		"LineEdit":
			var placeholder = data.get(Keys.PLACEHOLDER, "")
			control = LineEditField.new(label, placeholder, icon)
			control.line_edit.text = str(data.get(Keys.DEFAULT, ""))
		"path":
			control = PathField.new(label, data.get(Keys.PLACEHOLDER, ""), data.get(Keys.MODE, "file"),
				PackedStringArray(data.get(Keys.FILTERS, [])))
			control.set_text(str(data.get(Keys.DEFAULT, "")))
		"int_spinbox", "float_spinbox":
			var spin := SpinBox.new()
			spin.rounded = type == "int_spinbox"
			spin.step = data.get(Keys.STEP, 1.0 if type == "int_spinbox" else 0.01)
			spin.min_value = data.get(Keys.MIN, 0)
			spin.max_value = data.get(Keys.MAX, 100)
			spin.allow_greater = data.get(Keys.ALLOW_GREATER, false)
			spin.allow_lesser = data.get(Keys.ALLOW_LESSER, false)
			spin.suffix = data.get(Keys.SUFFIX, "")
			spin.value = data.get(Keys.DEFAULT, spin.min_value)
			control = _row(label, spin)
			control.set_meta(&"spin", spin)
		"int_slider", "float_slider":
			var s := LineSlider.new()
			s.label_text = label
			# Range before value: LineSlider clamps value to it.
			s.allow_greater = data.get(Keys.ALLOW_GREATER, false)
			s.allow_lesser = data.get(Keys.ALLOW_LESSER, false)
			s.min_value = data.get(Keys.MIN, 0)
			s.max_value = data.get(Keys.MAX, 100)
			s.step = data.get(Keys.STEP, 1.0 if type == "int_slider" else -1.0)
			s.suffix = data.get(Keys.SUFFIX, "")
			s.set_value_no_signal(data.get(Keys.DEFAULT, s.min_value))
			control = s
		"vector2", "vector3":
			var vmode = data.get(Keys.MODE, VectorContainer.Mode.CUSTOM)
			var v = VectorContainer.vector2(vmode) if type == "vector2" else VectorContainer.vector3(vmode)
			control = _VectorRow.new()
			control.setup(label, v)
			# No default: the container's mode default applies (zero, or one for SCALE).
			if data.has(Keys.DEFAULT):
				control.set_value_no_signal(data[Keys.DEFAULT])
		"option":
			var ob := OptionButton.new()
			var values := []
			var items = data.get(Keys.ITEMS, [])
			if items is Dictionary:
				for k in items:
					ob.add_item(str(k))
					values.append(items[k])
			else:
				for it in items:
					ob.add_item(str(it))
					values.append(it)
			var d = data.get(Keys.DEFAULT, null)
			var di := values.find(d) if d != null else 0
			if di < 0 and d is int and d < values.size():
				di = d  # default given as an index
			ob.select(maxi(di, 0))
			control = _row(label, ob)
			control.set_meta(&"option", ob)
			control.set_meta(&"values", values)
		"header":
			var box := VBoxContainer.new()
			var l := Label.new()
			l.text = label
			l.add_theme_font_override(&"font", _bold_font(l))
			if constructed_data.size() > 0:
				box.add_child(HSeparator.new())
			box.add_child(l)
			control = box
		_:
			push_error("DialogForm: field '%s' has unknown type '%s'" % [_name, type])
			return null

	var tip = data.get(Keys.TOOLTIP)
	if tip != null:
		_set_tooltip(control, str(tip))

	var target = data.get(Keys.TARGET, data.get(&"target", TargetSection.BODY))
	_section(target).add_child(control)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	constructed_data[_name] = control
	return control


func _row(label: String, field: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.custom_minimum_size.x = UIScale.px(LABEL_WIDTH)
	row.add_child(l)
	row.add_child(field)
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return row


static func _set_tooltip(node: Node, tip: String) -> void:
	if node is Control:
		node.tooltip_text = tip
	for c in node.get_children():
		_set_tooltip(c, tip)


static func _bold_font(ref: Control) -> Font:
	var f := ref.get_theme_font(&"bold", &"EditorFonts")
	return f if f != null else ref.get_theme_font(&"font")


## A labelled row holding a Vector2Container / Vector3Container, with the container's value API.
class _VectorRow extends HBoxContainer:
	var vector
	func setup(label: String, v) -> void:
		vector = v
		var l := Label.new()
		l.text = label
		l.custom_minimum_size.x = UIScale.px(LABEL_WIDTH)
		add_child(l)
		add_child(v)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	func get_value():
		return vector.get_value()
	func set_value_no_signal(v):
		vector.set_value_no_signal(v)


static func was_cancelled(result:Dialogs.Response):
	return result.cancelled

# builders
static func construct_and_display(form_data:Dictionary, _root_node=null) -> Response:
	var form = new(form_data, _root_node)
	return await form.show_dialog()

class Data:
	#! keys title:String size:Vector2 confirm_text:String
	static func new_data(params:={}) -> Dictionary:
		return params

	#! keys label:String placeholder:String default:String tooltip:String target_section:TargetSection
	static func line_edit(params:={}):
		params["type"] = "LineEdit"
		return params

	#! keys label:String default:bool icon tooltip:String target_section:TargetSection
	static func bool(params:={}):
		params["type"] = "bool"
		return params

	#! keys label:String default:String mode:String filters:Array placeholder:String tooltip:String target_section:TargetSection
	## mode: "file", "save" or "dir". filters: ["*.json ; World"].
	static func path(params:={}):
		params["type"] = "path"
		return params

	#! keys label:String default:int min:int max:int step:int suffix:String allow_greater:bool allow_lesser:bool tooltip:String target_section:TargetSection
	static func int_spinbox(params:={}):
		params["type"] = "int_spinbox"
		return params

	#! keys label:String default:float min:float max:float step:float suffix:String allow_greater:bool allow_lesser:bool tooltip:String target_section:TargetSection
	static func float_spinbox(params:={}):
		params["type"] = "float_spinbox"
		return params

	#! keys label:String default:int min:int max:int step:int suffix:String allow_greater:bool allow_lesser:bool tooltip:String target_section:TargetSection
	static func int_slider(params:={}):
		params["type"] = "int_slider"
		return params

	#! keys label:String default:float min:float max:float step:float suffix:String allow_greater:bool allow_lesser:bool tooltip:String target_section:TargetSection
	static func float_slider(params:={}):
		params["type"] = "float_slider"
		return params

	#! keys label:String default:Vector2 mode:int tooltip:String target_section:TargetSection
	## mode: UIRuntime.VectorContainer.Mode.
	static func vector2(params:={}):
		params["type"] = "vector2"
		return params

	#! keys label:String default:Vector3 mode:int tooltip:String target_section:TargetSection
	## mode: UIRuntime.VectorContainer.Mode.
	static func vector3(params:={}):
		params["type"] = "vector3"
		return params

	#! keys label:String items default tooltip:String target_section:TargetSection
	## items: Array of labels (value = label) or Dictionary {label: value}. default: a value or an index.
	static func option(params:={}):
		params["type"] = "option"
		return params

	#! keys label:String target_section:TargetSection
	## A section title with a separator above it (no value).
	static func header(params:={}):
		params["type"] = "header"
		return params

class Keys:
	const TITLE = &"title"
	const SIZE = &"size"
	const CONFIRM_TEXT = &"confirm_text"
	const NAME = &"name"
	const LABEL = &"label"
	const ICON = &"icon"
	const TYPE = &"type"
	const DEFAULT = &"default"
	const PLACEHOLDER = &"placeholder"
	const TARGET = &"target_section"
	const TOOLTIP = &"tooltip"
	const MODE = &"mode"
	const FILTERS = &"filters"
	const MIN = &"min"
	const MAX = &"max"
	const STEP = &"step"
	const SUFFIX = &"suffix"
	const ALLOW_GREATER = &"allow_greater"
	const ALLOW_LESSER = &"allow_lesser"
	const ITEMS = &"items"
