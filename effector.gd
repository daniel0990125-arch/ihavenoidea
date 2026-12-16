extends Node2D

## Using approachment:[br]
## 	1.	load all shader files you need, rewrite _load_shader_files()[br]
## 	2.	init_compute_shader in _ready()[br]
## 	3.	set groups layout depend on compute shader[br]	(all of the shaders must be the same)[br]
## 	4.	set groups before call apply()[br]
## 	5.	set usages (such as basic textures, processing textures and buffers)[br]
## 	6.	rewrite _prepare_datas() with your data preparation procedures,[br]	and it will be automaticly called (you can put 4. and 5. in the function)[br]
## 	7.	call apply()[br]
## 	8.	the result will appeared on output texture automaticly[br]
##[br]
## How to write compute shader?[br]
##	1.	set 1 for basic textures[br]
##	2.	set 2 for processing textures[br]
##	3.	set 3 for buffers[br]
##	4.	make sure your prepared data binding matchs your compute shader


class_name Effector

enum Destructivity{DESTRUCTIVE, NONDESTRUCTIVE}
enum OverlayMode{MIX, REPLACE, ADD, MULTIPLY, MINUS}
enum EdgeMode{EXPAND, REPEAT, MIRROR, CONST}
enum TextureUsage{BASE = 1, INPUT = 2, OUTPUT = 4}
enum TextureUpdateUsage{BASE = 1, INPUT = 2, OUTPUT = 4}

const DESTRUCTIVITY_DESTRUCTIVE := Destructivity.DESTRUCTIVE
const DESTRUCTIVITY_NONDESTRUCTIVE := Destructivity.NONDESTRUCTIVE

const OVERLAY_MODE_MIX := OverlayMode.MIX
const OVERLAY_MODE_REPLACE := OverlayMode.REPLACE
const OVERLAY_MODE_ADD := OverlayMode.ADD
const OVERLAY_MODE_MULTIPLY := OverlayMode.MULTIPLY
const OVERLAY_MODE_MINUS := OverlayMode.MINUS

const EDGE_MODE_EXPAND := EdgeMode.EXPAND
const EDGE_MODE_REPEAT := EdgeMode.REPEAT
const EDGE_MODE_MIRROR := EdgeMode.MIRROR
const EDGE_MODE_CONST := EdgeMode.CONST


const TEXTURE_USAGE_BASE = TextureUsage.BASE
const TEXTURE_USAGE_INPUT = TextureUsage.INPUT
const TEXTURE_USAGE_OUTPUT = TextureUsage.OUTPUT

const TEXTURE_UPDATE_USAGE_BASE = TextureUpdateUsage.BASE
const TEXTURE_UPDATE_USAGE_INPUT = TextureUpdateUsage.INPUT
const TEXTURE_UPDATE_USAGE_OUTPUT = TextureUpdateUsage.OUTPUT

var destructivity :Destructivity = Destructivity.DESTRUCTIVE
@export var overlay_mode : OverlayMode = OverlayMode.MIX
@export var edge_mode : EdgeMode = EdgeMode.EXPAND

@export var color : Color = Color.WHITE

# binding 0
var base_texture : Texture2D
var base_texture_buffer : RID
var base_texture_uniform : RDUniform
var previous_base_texture_size : Vector2i = Vector2i.ZERO

# binding 1
var input_texture : Texture2D
var input_texture_buffer : RID
var input_texture_uniform : RDUniform
var previous_input_texture_size : Vector2i = Vector2i.ZERO

# binding 2
var output_texture := Texture2DRD.new()
var output_texture_buffer : RID
var output_texture_uniform : RDUniform
var previous_output_texture_size : Vector2i = Vector2i.ZERO

# set = 1, binding = i
var processing_textures : Array[Texture2D] = []
var processing_texture_buffers : Array[RID] = []
var processing_texture_uniforms : Array[RDUniform] = []
var previous_processing_texture_sizes : Array[Vector2i] = []

# set = 2, binding = i
var buffer_bytes : Array[PackedByteArray] = []
var buffer_buffers : Array[RID] = []
var buffer_uniforms : Array[RDUniform] = []
var max_buffer_sizes := PackedInt32Array()

var tex_uniform_sets : Array[RID] = [] # set 0
var processing_tex_uniforms_sets : Array[RID] = [] # set 1
var buffers_sets : Array[RID] = [] # set 2

var shader_usages := PackedInt32Array() # [used shader indexs]
var texture_usages := PackedInt32Array() # [shader]bitmask
var texture_update_usages : int = 0 # bitmask
var processing_texture_usages : Array[PackedInt32Array] = [] # [shader][processing tex indexs]
var processing_texture_update_usages := PackedInt32Array() # [processing tex indexs]
var buffers_usages : Array[PackedInt32Array] = [] # [shader][used buffer indexs]

var groups_layouts : Array[Vector3i] = []
var groups : Array[Vector3i] = []


@warning_ignore("unused_signal")
signal preparing
@warning_ignore("unused_signal")
signal prepared

@warning_ignore("unused_signal")
signal applying
@warning_ignore("unused_signal")
signal applied




@warning_ignore("unused_parameter")
func _prepare_datas(base_tex : Texture2D = null, input_tex : Texture2D = null, output_tex : Texture2DRD = null):
	pass

func _apply_finished():
	pass

func apply(base_tex : Texture2D = null, input_tex : Texture2D = null, output_tex : Texture2DRD = null):
	#applying.emit()
	#preparing.emit()
	_prepare_datas(base_tex, input_tex, output_tex)
	#prepared.emit()
	
	var shader_count : int = shaders.size()
	
	var is_create_base_texture : bool = true
	var is_create_input_texture : bool = true
	var is_create_output_texture : bool = true
	
	
	if base_tex:
		is_create_base_texture = (Vector2i(base_tex.get_width(), base_tex.get_height()) != previous_base_texture_size)
	if input_tex:
		is_create_input_texture = (Vector2i(input_tex.get_width(), input_tex.get_height()) != previous_input_texture_size)
	if output_tex:
		is_create_output_texture = (Vector2i(output_tex.get_width(), output_tex.get_height()) != previous_output_texture_size) || (output_tex.texture_rd_rid != output_texture.texture_rd_rid)
	
	base_texture = base_tex
	input_texture = input_tex
	output_texture = output_tex
	
	
	var is_create_pro_texs := PackedByteArray()
	is_create_pro_texs.resize(processing_textures.size())
	
	var is_create_buffers := PackedByteArray()
	is_create_buffers.resize(buffer_bytes.size())
	
	var pro_texs_count = processing_textures.size()
	processing_texture_buffers.resize(pro_texs_count)
	processing_texture_uniforms.resize(pro_texs_count)
	previous_processing_texture_sizes.resize(processing_textures.size())
	
	for i in range(processing_textures.size()):
		if Vector2i(processing_textures[i].get_width(), processing_textures[i].get_height()) != previous_processing_texture_sizes[i]:
			is_create_pro_texs[i] = true
	
	var buffers_count = buffer_bytes.size()
	buffer_buffers.resize(buffers_count)
	buffer_uniforms.resize(buffers_count)
	max_buffer_sizes.resize(buffers_count)
	
	for i in range(buffer_bytes.size()):
		if buffer_bytes[i].size() > max_buffer_sizes[i] || !buffer_buffers[i].is_valid():
			is_create_buffers[i] = true
	
	for i in range(tex_uniform_sets.size()):
		if !tex_uniform_sets[i].is_valid() || is_create_base_texture || is_create_input_texture || is_create_output_texture:
			if tex_uniform_sets[i].is_valid():
				rd.free_rid(tex_uniform_sets[i])
				tex_uniform_sets[i] = RID()
				
	for i in range(processing_tex_uniforms_sets.size()):
		if !processing_tex_uniforms_sets[i].is_valid() || is_create_pro_texs.has(true):
			if processing_tex_uniforms_sets[i].is_valid():
				rd.free_rid(processing_tex_uniforms_sets[i])
				processing_tex_uniforms_sets[i] = RID()
				
	for i in range(buffers_sets.size()):
		if !buffers_sets[i].is_valid() || is_create_buffers.has(true):
			if buffers_sets[i].is_valid():
				rd.free_rid(buffers_sets[i])
				buffers_sets[i] = RID()
		
	var is_any_base_texture_usage : bool = false
	var is_any_input_texture_usage : bool = false
	var is_any_output_texture_usage : bool = false
	
	for i in range(shader_count):
		if texture_usages[i] & TEXTURE_USAGE_BASE:
			is_any_base_texture_usage = true
			break
	
	for i in range(shader_count):
		if texture_usages[i] & TEXTURE_USAGE_INPUT:
			is_any_input_texture_usage = true
			break
	
	for i in range(shader_count):
		if texture_usages[i] & TEXTURE_USAGE_OUTPUT:
			is_any_output_texture_usage = true
			break
	
	# upadate buffers
	
	if is_any_base_texture_usage:
		if texture_update_usages & TEXTURE_UPDATE_USAGE_BASE:
			if base_texture is Texture2DRD:
				var native_handle = main_rd.get_driver_resource(RenderingDevice.DRIVER_RESOURCE_TEXTURE, base_texture.texture_rd_rid, 0)
				var tformat = _create_standard_tex_format()
				tformat.width = base_texture.get_width()
				tformat.height = base_texture.get_height()
				
				var temp_base_texture_buffer = rd.texture_create_from_extension(
				RenderingDevice.TEXTURE_TYPE_2D,
				tformat.format,
				tformat.samples,
				tformat.usage_bits,
				native_handle,
				tformat.width,
				tformat.height,
				tformat.depth,
				tformat.array_layers
				)
				if is_create_base_texture:
					var img := Image.create_empty(base_texture.get_width(), base_texture.get_height(), false, Image.FORMAT_RGBAF)
					previous_base_texture_size = Vector2i(base_texture.get_width(), base_texture.get_height())
					if base_texture_buffer.is_valid(): rd.free_rid(base_texture_buffer)
					base_texture_buffer = rd.texture_create(tformat, RDTextureView.new(), [img.get_data()])
				
				rd.texture_copy(temp_base_texture_buffer, base_texture_buffer, Vector3.ZERO, Vector3.ZERO, Vector3(base_texture.get_width(), base_texture.get_height(), 1), 0, 0, 0, 0)
				if temp_base_texture_buffer.is_valid(): rd.free_rid(temp_base_texture_buffer)
			else:
				var img : Image
				img = base_texture.get_image()
				img.convert(Image.FORMAT_RGBAF)
				if is_create_base_texture:
					previous_base_texture_size = Vector2i(base_texture.get_width(), base_texture.get_height())
					if base_texture_buffer.is_valid(): rd.free_rid(base_texture_buffer)
					var tformat = _create_standard_tex_format()
					tformat.width = base_texture.get_width()
					tformat.height = base_texture.get_height()
					base_texture_buffer = rd.texture_create(tformat, RDTextureView.new(), [img.get_data()])
				else:
					rd.texture_update(base_texture_buffer, 0, img.get_data())
	
	if is_any_input_texture_usage:
		if texture_update_usages & TEXTURE_UPDATE_USAGE_INPUT:
			if input_texture is Texture2DRD:
				var native_handle = main_rd.get_driver_resource(RenderingDevice.DRIVER_RESOURCE_TEXTURE, input_texture.texture_rd_rid, 0)
				var tformat = _create_standard_tex_format()
				tformat.width = input_texture.get_width()
				tformat.height = input_texture.get_height()
				
				var temp_input_texture_buffer = rd.texture_create_from_extension(
				RenderingDevice.TEXTURE_TYPE_2D,
				tformat.format,
				tformat.samples,
				tformat.usage_bits,
				native_handle,
				tformat.width,
				tformat.height,
				tformat.depth,
				tformat.array_layers
				)
				if is_create_input_texture:
					var img := Image.create_empty(input_texture.get_width(), input_texture.get_height(), false, Image.FORMAT_RGBAF)
					previous_input_texture_size = Vector2i(input_texture.get_width(), input_texture.get_height())
					if input_texture_buffer.is_valid(): rd.free_rid(input_texture_buffer)
					input_texture_buffer = rd.texture_create(tformat, RDTextureView.new(), [img.get_data()])
				
				rd.texture_copy(temp_input_texture_buffer, input_texture_buffer, Vector3.ZERO, Vector3.ZERO, Vector3(input_texture.get_width(), input_texture.get_height(), 1), 0, 0, 0, 0)
				if temp_input_texture_buffer.is_valid(): rd.free_rid(temp_input_texture_buffer)
			else:
				var img : Image
				img = input_texture.get_image()
				img.convert(Image.FORMAT_RGBAF)
			
				if is_create_input_texture:
					previous_input_texture_size = Vector2i(input_texture.get_width(), input_texture.get_height())
					if input_texture_buffer.is_valid(): rd.free_rid(input_texture_buffer)
					var tformat = _create_standard_tex_format()
					tformat.width = input_texture.get_width()
					tformat.height = input_texture.get_height()
					input_texture_buffer = rd.texture_create(tformat, RDTextureView.new(), [img.get_data()])
				else:
					rd.texture_update(input_texture_buffer, 0, img.get_data())
	
	if is_any_output_texture_usage:
		if texture_update_usages & TEXTURE_UPDATE_USAGE_OUTPUT:
			if is_create_output_texture:
				previous_output_texture_size = Vector2i(output_texture.get_width(), output_texture.get_height())
				var native_handle := main_rd.get_driver_resource(RenderingDevice.DRIVER_RESOURCE_TEXTURE, output_texture.texture_rd_rid, 0)
				
				if output_texture_buffer.is_valid(): rd.free_rid(output_texture_buffer)
				var tformat = _create_standard_tex_format()
				tformat.width = output_texture.get_width()
				tformat.height = output_texture.get_height()
				
				output_texture_buffer = rd.texture_create_from_extension(
				RenderingDevice.TEXTURE_TYPE_2D,
				tformat.format,
				tformat.samples,
				tformat.usage_bits,
				native_handle,
				tformat.width,
				tformat.height,
				tformat.depth,
				tformat.array_layers
				)
			else:
				pass
	
	for i in range(pro_texs_count):
		if processing_texture_update_usages.has(i):
			var img = processing_textures[i].get_image()
			img.convert(Image.FORMAT_RGBAF)
			if is_create_pro_texs[i]:
				previous_processing_texture_sizes[i] = Vector2i(processing_textures[i].get_width(), processing_textures[i].get_height())
				if processing_texture_buffers[i].is_valid(): rd.free_rid(processing_texture_buffers[i])
				var tformat = _create_standard_tex_format()
				tformat.width = processing_textures[i].get_width()
				tformat.height = processing_textures[i].get_height()
				processing_texture_buffers[i] = rd.texture_create(tformat, RDTextureView.new(), [img.get_data()])
			else:
				rd.texture_update(processing_texture_buffers[i], 0, img.get_data())
				
	
	for i in (buffer_bytes.size()):
		if is_create_buffers[i]:
			max_buffer_sizes[i] = maxi(1024, nearest_po2(buffer_bytes[i].size()))
			if buffer_buffers[i].is_valid(): rd.free_rid(buffer_buffers[i])
			buffer_bytes[i].resize(max_buffer_sizes[i])
			buffer_buffers[i] = rd.storage_buffer_create(buffer_bytes[i].size(), buffer_bytes[i])
		else:
			buffer_bytes[i].resize(max_buffer_sizes[i])
			rd.buffer_update(buffer_buffers[i], 0, buffer_bytes[i].size(), buffer_bytes[i])
	
	var compute_list : int
	
	## bind uniforms & start shaders
	
	for i in range(shader_usages.size()):
		var shader_index = shader_usages[i]
		var tex_uniform_set_uniforms : Array[RDUniform] = []
		if texture_usages[shader_index] & TEXTURE_USAGE_BASE:
			
			base_texture_uniform = RDUniform.new()
			base_texture_uniform.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
			base_texture_uniform.binding = 0
			base_texture_uniform.add_id(base_texture_buffer)
			tex_uniform_set_uniforms.append(base_texture_uniform)
		
		if texture_usages[shader_index] & TEXTURE_USAGE_INPUT:
			
			input_texture_uniform = RDUniform.new()
			input_texture_uniform.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
			input_texture_uniform.binding = 1
			input_texture_uniform.add_id(input_texture_buffer)
			tex_uniform_set_uniforms.append(input_texture_uniform)
		
		if texture_usages[shader_index] & TEXTURE_USAGE_OUTPUT:
			
			output_texture_uniform = RDUniform.new()
			output_texture_uniform.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
			output_texture_uniform.binding = 2
			output_texture_uniform.add_id(output_texture_buffer)
			tex_uniform_set_uniforms.append(output_texture_uniform)
		
		var processing_tex_uniform_set_uniforms : Array[RDUniform] = []
		
		for j in range(pro_texs_count):
			if processing_texture_usages[shader_index].has(j):
				processing_texture_uniforms[j] = RDUniform.new()
				processing_texture_uniforms[j].uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
				processing_texture_uniforms[j].binding = j
				processing_texture_uniforms[j].add_id(processing_texture_buffers[j])
				processing_tex_uniform_set_uniforms.append(processing_texture_uniforms[j])
				
		
		var buffers_set_uniforms : Array[RDUniform] = []
		
		for j in (buffers_count):
			buffer_uniforms[j] = RDUniform.new()
			buffer_uniforms[j].uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
			buffer_uniforms[j].binding = j
			buffer_uniforms[j].add_id(buffer_buffers[j])
			buffers_set_uniforms.append(buffer_uniforms[j])
		
		if !tex_uniform_set_uniforms.is_empty() && !tex_uniform_sets[shader_index].is_valid():
			tex_uniform_sets[shader_index] = rd.uniform_set_create(tex_uniform_set_uniforms, shaders[shader_index], 0)
		
		if !processing_tex_uniform_set_uniforms.is_empty() && !processing_tex_uniforms_sets[shader_index].is_valid():
			processing_tex_uniforms_sets[shader_index] = rd.uniform_set_create(processing_tex_uniform_set_uniforms, shaders[shader_index], 1)
		
		if !buffers_set_uniforms.is_empty() && !buffers_sets[shader_index].is_valid():
			buffers_sets[shader_index] = rd.uniform_set_create(buffers_set_uniforms, shaders[shader_index], 2)
		
		if i==0:
			compute_list = rd.compute_list_begin()
		
		rd.compute_list_bind_compute_pipeline(compute_list, pipelines[shader_index])
		if tex_uniform_sets[shader_index].is_valid():
			rd.compute_list_bind_uniform_set(compute_list, tex_uniform_sets[shader_index], 0)
		if processing_tex_uniforms_sets[shader_index].is_valid():
			rd.compute_list_bind_uniform_set(compute_list, processing_tex_uniforms_sets[shader_index], 1)
		if buffers_sets[shader_index].is_valid():
			rd.compute_list_bind_uniform_set(compute_list, buffers_sets[shader_index], 2)
		rd.compute_list_dispatch(compute_list, ceili(groups[shader_index].x * 1.0 / groups_layouts[shader_index].x), ceili(groups[shader_index].y * 1.0 / groups_layouts[shader_index].y), ceili(groups[shader_index].z * 1.0 / groups_layouts[shader_index].z))
		if i < shaders.size() - 1:
			rd.compute_list_add_barrier(compute_list)
	
	rd.compute_list_end()
	rd.submit()
	rd.sync()
	
	#print(processing_texture_buffers[0])
	#var data = rd.texture_get_data(processing_texture_buffers[0], 0)
	#var tex = ImageTexture.create_from_image(Image.create_from_data(base_texture.get_width(), base_texture.get_height(), false, Image.FORMAT_RGBAF, data))
	#drawer.debug_display.texture = tex
	
	_apply_finished()
	#applied.emit()

var main_rd := RenderingServer.get_rendering_device()
var rd : RenderingDevice
var shader_files : Array[RDShaderFile]
var shaders : Array[RID]
var pipelines : Array[RID]

func _load_shader_files():
	pass

func _init_compute_shader():
	_load_shader_files()
	rd = RenderingServer.create_local_rendering_device()
	for file in shader_files:
		var spirv = file.get_spirv()
		shaders.append(rd.shader_create_from_spirv(spirv))
		pipelines.append(rd.compute_pipeline_create(shaders.back()))
	
	var shader_count = shader_files.size()
	
	tex_uniform_sets.resize(shader_count)
	processing_tex_uniforms_sets.resize(shader_count)
	buffers_sets.resize(shader_count)
	
	
func _create_standard_tex_format() -> RDTextureFormat:
	var tex_format_standard = RDTextureFormat.new()
	tex_format_standard.texture_type = RenderingDevice.TEXTURE_TYPE_2D
	tex_format_standard.format = RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT
	tex_format_standard.width = 1
	tex_format_standard.height = 1
	tex_format_standard.depth = 1
	tex_format_standard.array_layers = 1
	tex_format_standard.mipmaps = 1
	tex_format_standard.usage_bits = (	RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT |
								RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT |
								RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT |
								RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT |
								RenderingDevice.TEXTURE_USAGE_STORAGE_BIT
								)
	return tex_format_standard

func _free_all_rid() -> void:
	if not rd:
		return
	
	for set_rid in tex_uniform_sets:
		if set_rid.is_valid():
			rd.free_rid(set_rid)
	tex_uniform_sets.clear()
	
	for set_rid in processing_tex_uniforms_sets:
		if set_rid.is_valid():
			rd.free_rid(set_rid)
	processing_tex_uniforms_sets.clear()
	
	for set_rid in buffers_sets:
		if set_rid.is_valid():
			rd.free_rid(set_rid)
	buffers_sets.clear()
	
	for pipeline in pipelines:
		if pipeline.is_valid():
			rd.free_rid(pipeline)
	pipelines.clear()
	
	if base_texture_buffer.is_valid():
		rd.free_rid(base_texture_buffer)
		base_texture_buffer = RID()
		
	if input_texture_buffer.is_valid():
		rd.free_rid(input_texture_buffer)
		input_texture_buffer = RID()
		
	if output_texture_buffer.is_valid():
		rd.free_rid(output_texture_buffer)
		output_texture_buffer = RID() # 註：若是由 extension 建立的外部畫面，視情況釋放
	
	for buf in processing_texture_buffers:
		if buf.is_valid():
			rd.free_rid(buf)
	processing_texture_buffers.clear()
	
	for buf in buffer_buffers:
		if buf.is_valid():
			rd.free_rid(buf)
	buffer_buffers.clear()
	
	for shader in shaders:
		if shader.is_valid():
			rd.free_rid(shader)
	shaders.clear()
	
	rd.free()
	previous_base_texture_size = Vector2i.ZERO
	previous_input_texture_size = Vector2i.ZERO
	previous_output_texture_size = Vector2i.ZERO
	previous_processing_texture_sizes = []
	max_buffer_sizes = []
	
	print("[Effector] All Effector RIDs freed successfully.")

## pluging
var cached_native_handle: int

func cached(id : int):
	cached_native_handle = id
