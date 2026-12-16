extends Effector

class_name Adder

@export var add_number : float = 0.0

func _ready() -> void:
	_init_compute_shader()

func _prepare_datas(_base_tex : Texture2D = null, _input_tex : Texture2D = null, output_tex : Texture2DRD = null):
	groups_layouts.clear()
	groups_layouts.append(Vector3i(32, 32, 1))
	groups.clear()
	groups.append(Vector3i(output_tex.get_width(), output_tex.get_height(), 1))
	print(groups)
	var bytes := PackedByteArray()
	bytes.resize(4)
	bytes.encode_float(0, add_number)
	
	buffer_bytes.clear()
	buffer_bytes.append(bytes)
	
	shader_usages.clear()
	shader_usages.append(0)
	
	texture_usages.clear()
	texture_usages.append(TEXTURE_USAGE_OUTPUT)
	
	texture_update_usages = (TEXTURE_UPDATE_USAGE_BASE | TEXTURE_UPDATE_USAGE_INPUT | TEXTURE_UPDATE_USAGE_OUTPUT)
	
	buffers_usages.clear()
	buffers_usages.append(PackedInt32Array([0]))
	
func _load_shader_files():
	shader_files.clear()
	shader_files.append(preload("res://shader_add.glsl"))

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_free_all_rid()
