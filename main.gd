extends Node

@onready var adder: Adder = $Adder
@onready var rich_text_label: RichTextLabel = $Control/VBoxContainer/RichTextLabel

@onready var cpu_but: Button = $Control/VBoxContainer/HBoxContainer/cpu_but
@onready var gpu_but: Button = $Control/VBoxContainer/HBoxContainer/gpu_but
@onready var examine_but: Button = $Control/VBoxContainer/HBoxContainer/examine_but

@onready var label: Label = $Control/VBoxContainer/HBoxContainer2/Label
@onready var timer: Label = $Control/VBoxContainer/HBoxContainer2/timer
@onready var progress: Label = $Control/VBoxContainer/HBoxContainer2/progress
@onready var debug_s: Sprite2D = $debug


var base_texture := Texture2DRD.new()
var texture := Texture2DRD.new()

var img_ori : Image
var img_result : Image

var start_time : int = -2

const IMG := preload("uid://inidkmsc38bf")

func _ready() -> void:
	cpu_but.pressed.connect(_on_cpu_compute_but_pressed)
	gpu_but.pressed.connect(_on_shader_comput_but_pressed)
	examine_but.pressed.connect(examine)
	
	base_texture.texture_rd_rid = creat_from_img(IMG.get_image())
	texture.texture_rd_rid = creat_from_img(Image.create_empty(10000, 10000, false, Image.FORMAT_RGBAF))
	img_ori = base_texture.get_image()
	
	adder._free_all_rid()
	
var task_id : int = -1

func _on_shader_comput_but_pressed():
	label.text = "GPU calculating"
	current_progress = 0
	start_time = Time.get_ticks_msec()
	RenderingServer.call_on_render_thread(_prepare_and_dispatch_worker)
	

func _prepare_and_dispatch_worker() -> void:
	main_rd.texture_copy(
		base_texture.texture_rd_rid, 
		texture.texture_rd_rid, 
		Vector3.ZERO, 
		Vector3.ZERO, 
		Vector3(10000, 10000, 1), 
		0, 0, 0, 0
	)
	
	var id := main_rd.get_driver_resource(
		RenderingDevice.DRIVER_RESOURCE_TEXTURE, texture.texture_rd_rid, 0
	)
	
	adder.cached(id)
	
	task_id = WorkerThreadPool.add_task(_let_gpu_cal)
	

func _let_gpu_cal() -> void:
	adder._init_compute_shader()
	
	(func():current_progress = 10000000).call_deferred()
	
	adder.apply(null, null, texture)
	
	(func():current_progress = 50000000).call_deferred()
	
	img_result = texture.get_image()
	
	(func():current_progress = 100000000).call_deferred()
	
	adder._free_all_rid()
	
	debug()


func debug():
	var debug_img = Image.create_empty(10000, 10000, 0, Image.FORMAT_RGBAF)
	for i in range(10000):
		for j in range(10000):
			
			var ori :float = img_ori.get_pixel(i, j).r
			var result :float = img_result.get_pixel(i, j).r
			
			if !is_equal_approx((result - ori), 5.0):
				debug_img.set_pixel(i, j, Color.RED)
			else:
				debug_img.set_pixel(i, j, Color.BLUE)
	
	var debug_func = func():debug_s.texture = ImageTexture.create_from_image(debug_img)
	debug_func.call_deferred()

func _on_cpu_compute_but_pressed():
	label.text = "CPU calculating"
	current_progress = 0
	start_time = Time.get_ticks_msec()
	task_id = WorkerThreadPool.add_task(_let_cpu_cal)

var current_progress : int = 0

func _let_cpu_cal():
	var img = img_ori.duplicate()
	var values := PackedFloat32Array()
	var ind : int = 0
	for i in range(img.get_width()):
		for j in range(img.get_height()):
			
			values.append(img.get_pixel(i, j).r)
			values[ind] += 5.0
			img.set_pixel(i, j, Color(values[ind], 0.0, 0.0, 0.0))
			ind += 1
	
		(func():current_progress = ind).call_deferred()
	
	img_result = img
	
func _process(_delta: float) -> void:
	if start_time == -2:
		timer.text = "wait"
	elif start_time == -1:
		pass
	else:
		timer.text = "%.5fs" % ((Time.get_ticks_msec() - start_time) * 0.001)
		progress.text = "%03.3f%%" % (current_progress * 0.000001)
	
	
	if task_id != -1 and WorkerThreadPool.is_task_completed(task_id):
		WorkerThreadPool.wait_for_task_completion(task_id)
		task_id = -1
		label.text = "finished!"
		start_time = -1
		


func examine():
	var message : String = ""
	for i in range(100):
		var coord : Vector2i = Vector2i(randi_range(0, 9999), randi_range(0, 9999))
		var ori :float = img_ori.get_pixelv(coord).r
		var result :float = img_result.get_pixelv(coord).r
		
		if !is_equal_approx((result - ori), 5.0):
			message += ("[color=red]coord: %d, %d, original: %014.10f, result: %014.10f, distance: %014.10f[/color]\n" % [coord.x, coord.y, ori, result, result - ori])
		else:
			message += ("coord: %d, %d, original: %014.10f, result: %014.10f, distance: %014.10f\n" % [coord.x, coord.y, ori, result, result - ori])
	rich_text_label.text = message

var main_rd = RenderingServer.get_rendering_device()

func creat_from_img(img : Image, format : RenderingDevice.DataFormat = RenderingDevice.DataFormat.DATA_FORMAT_R32G32B32A32_SFLOAT):
	var tformat = RDTextureFormat.new()
	tformat.texture_type = RenderingDevice.TEXTURE_TYPE_2D
	tformat.format = format
	tformat.width = img.get_width()
	tformat.height = img.get_height()
	tformat.depth = 1
	tformat.array_layers = 1
	tformat.mipmaps = 1
	tformat.usage_bits = (	RenderingDevice.TextureUsageBits.TEXTURE_USAGE_CAN_COPY_FROM_BIT |
							RenderingDevice.TextureUsageBits.TEXTURE_USAGE_CAN_COPY_TO_BIT |
							RenderingDevice.TextureUsageBits.TEXTURE_USAGE_STORAGE_BIT |
							RenderingDevice.TextureUsageBits.TEXTURE_USAGE_SAMPLING_BIT
							)
	
	return main_rd.texture_create(tformat, RDTextureView.new(), [img.get_data()])

func free_texture(tex: Texture2DRD) -> void:
	if tex and tex.texture_rd_rid.is_valid():
		main_rd.free_rid(tex.texture_rd_rid)
		
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		free_texture(texture)
