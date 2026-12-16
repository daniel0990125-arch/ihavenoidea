extends Effector

class_name Mixer
@onready var sprite_2d: Sprite2D = $Sprite2D

@export var add_number : float = 0.0

func _ready() -> void:
	_init_compute_shader()


func a():
	var img = Image.create_empty(128, 128, 0, Image.FORMAT_RGBAF)
	img.fill(Color.BLUE)
	var img2 = preload("uid://vku65rsynirj").get_image()
	img2.convert(Image.FORMAT_RGBAF)
	
	var tf = _create_standard_tex_format()
	tf.width = 128
	tf.height = 128
	
	var texa_rid = main_rd.texture_create(tf, RDTextureView.new(), [img2.get_data()])
	var texa = Texture2DRD.new()
	texa.texture_rd_rid = texa_rid
	
	apply(ImageTexture.create_from_image(img), null, texa)
	
	sprite_2d.texture = texa

func _prepare_datas(_base_tex : Texture2D = null, _input_tex : Texture2D = null, output_tex : Texture2DRD = null):
	groups_layouts.clear()
	groups_layouts.append(Vector3i(32, 32, 1))
	groups.clear()
	groups.append(Vector3i(output_tex.get_width(), output_tex.get_height(), 1))

	buffer_bytes.clear()
	
	shader_usages.clear()
	shader_usages.append(0)
	
	texture_usages.clear()
	texture_usages.append(TEXTURE_USAGE_OUTPUT | TEXTURE_USAGE_BASE)
	
	texture_update_usages = (TEXTURE_UPDATE_USAGE_BASE | TEXTURE_UPDATE_USAGE_INPUT | TEXTURE_UPDATE_USAGE_OUTPUT)
	
	buffers_usages.clear()
	buffers_usages.append(PackedInt32Array([]))
	
func _load_shader_files():
	shader_files.clear()
	shader_files.append(preload("res://yourfirstshader.glsl"))

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_free_all_rid()
