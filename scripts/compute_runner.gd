extends Control

@export var shader_file: RDShaderFile = preload("res://yourfirstshader.glsl")
@export var texture_size: Vector2i = Vector2i(512, 512)
@onready var output_view: TextureRect=$"."
var rd: RenderingDevice
var shader_rid: RID
var pipeline_rid: RID
var texture_rid: RID

func _ready() -> void:
	rd = RenderingServer.get_rendering_device()
	_run_compute()

func _run_compute() -> void:
	var spirv: RDShaderSPIRV = shader_file.get_spirv()
	shader_rid = rd.shader_create_from_spirv(spirv)
	pipeline_rid = rd.compute_pipeline_create(shader_rid)


	var fmt := RDTextureFormat.new()
	fmt.width = texture_size.x
	fmt.height = texture_size.y
	fmt.format = RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT
	fmt.usage_bits = (
		RenderingDevice.TEXTURE_USAGE_STORAGE_BIT
		| RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	)

	var view := RDTextureView.new()
	texture_rid = rd.texture_create(fmt, view, [])


	var uniform := RDUniform.new()
	uniform.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	uniform.binding = 0
	uniform.add_id(texture_rid)

	var uniform_set := rd.uniform_set_create([uniform], shader_rid, 0)


	var groups_x := ceili(float(texture_size.x) / 16.0)
	var groups_y := ceili(float(texture_size.y) / 16.0)

	var compute_list := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(compute_list, pipeline_rid)
	rd.compute_list_bind_uniform_set(compute_list, uniform_set, 0)
	rd.compute_list_dispatch(compute_list, groups_x, groups_y, 1)
	rd.compute_list_end()


	var byte_data: PackedByteArray = rd.texture_get_data(texture_rid, 0)
	var img := Image.create_from_data(
		texture_size.x,
		texture_size.y,
		false,
		Image.FORMAT_RGBAF,
		byte_data
	)
	output_view.texture = ImageTexture.create_from_image(img)
