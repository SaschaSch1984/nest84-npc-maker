extends SubViewportContainer

# Alle Bühnenobjekte bleiben lokal. Keine Kamerafahrt und keine eigene Prozessschleife.
const Factory = preload("res://models/factory.gd")
var factory := Factory.new()
var driver
var transition_mode:=true

func _process(delta):
	if driver and running and transition_mode:driver.step(minf(.1,delta))

var viewport := SubViewport.new()
var camera := Camera3D.new()
var body: Node3D
var player: AnimationPlayer
var plinth := Node3D.new()
var rotation_y := .38
var tilt := .11
var zoom := 1.
var running := true
var clip := "idle"
var quadruped := false
var tall := 1.8
var offset := Vector3.ZERO
var extent := Vector3(.8, 1.8, .55)
var left_down := false
var builds := 0

func make_stage():
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = CURSOR_DRAG
	stretch = true
	viewport.size = Vector2i(size)
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	viewport.msaa_3d = Viewport.MSAA_4X
	add_child(viewport)
	viewport.add_child(camera)
	camera.near = .025
	camera.far = 50.
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0,0,0,0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d2d7ea")
	env.ambient_light_energy = .66
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	world.environment = env
	viewport.add_child(world)
	for q in [[-43, -30, 1.27, "ffebcf"], [-13, 61, .52, "bed7fb"], [-37, 144, 1.65, "ffcf8a"]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(q[0],q[1],0)
		sun.light_energy = q[2]
		sun.light_color = Color(q[3])
		sun.shadow_enabled = q[1] == -30
		sun.directional_shadow_max_distance = 15.
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		viewport.add_child(sun)
	viewport.add_child(plinth)
	for data in [[1., -.094, .061, "20232a"], [.986, -.059, .012, "ad8753"], [.985, -.0295, .047, "34373d"]]:
		var cylinder := CylinderMesh.new()
		cylinder.radial_segments = 80
		cylinder.top_radius = data[0]
		cylinder.bottom_radius = data[0]
		cylinder.height = data[2]
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(data[3])
		material.roughness = .8
		cylinder.material = material
		var piece := MeshInstance3D.new()
		piece.mesh = cylinder
		piece.position.y = data[1]
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		plinth.add_child(piece)
	mouse_exited.connect(func(): left_down = false)
	resized.connect(frame)

func rebuild(row: Dictionary, far: bool):
	var elapsed := player.current_animation_position if is_instance_valid(player) else 0.
	var reset := body == null
	var snapshot:Dictionary=driver.capture() if driver else {}
	driver=null
	if body:
		body.free()
	body = factory.build_rig(row, far)
	viewport.add_child(body)
	builds += 1
	player = body.get_node("AnimationPlayer")
	var prev := quadruped
	quadruped = row.species not in ["human","sylvan"]
	tall = float(body.get_meta("height_m",1.8))
	extent = body.get_meta("extent_m", Vector3(.8,tall,.55))
	offset = body.get_meta("center_m",Vector3.ZERO)*.74
	plinth.position = Vector3(offset.x, 0., offset.z)
	var radius := maxf(.38*tall, .52*maxf(extent.x, extent.z))
	plinth.scale = Vector3(radius, minf(1.,tall*.6), radius)
	if not player.has_animation(clip):
		clip = "idle"
	if transition_mode and body.has_meta("motion_v2"):
		driver=preload("res://motion/controller.gd").new()
		if not driver.bind(body):
			driver=null
		elif snapshot.is_empty() or not driver.restore(snapshot):
			driver.set_gait(clip)
			driver.restore_phase(0.)
		if driver and not running:player.pause()
	if not driver:start_clip(clip, elapsed)
	if reset or prev != quadruped:
		reset_camera()
	else:
		frame()

func reset_camera():
	rotation_y = .78 if quadruped else .32
	tilt = .11
	zoom = 1.
	frame()

func frame():
	if not is_instance_valid(body) or size.y <= 0.:
		return
	var radius := plinth.scale.x
	var aim := plinth.position + Vector3(0, tall*.464, 0)
	var dir := Vector3(sin(rotation_y)*cos(tilt),sin(tilt),cos(rotation_y)*cos(tilt))
	camera.position = aim + dir * 6.
	camera.look_at(aim)
	var height := tall*cos(tilt) + 2.*radius*absf(sin(tilt))
	camera.size = maxf(height*1.17,maxf(2.14*radius,1.23*Vector2(extent.x,extent.z).length())/maxf(size.aspect(),.1)) / zoom

func start_clip(name: String, at := 0.):
	if not is_instance_valid(player) or not player.has_animation(name):
		return
	clip = name
	if driver and transition_mode:
		driver.set_gait(name)
		if not running:player.pause()
		return
	player.play(name)
	player.seek(fposmod(at,maxf(.01,player.current_animation_length)),true)
	player.advance(0)
	if not running:
		player.pause()

func play_or_pause():
	running = not running
	if running:
		player.play()
	else:
		player.pause()

func _gui_input(event):
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			left_down = event.pressed
			if event.double_click and left_down:
				reset_camera()
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			zoom = clampf(zoom*(1.105 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1./1.105),.65,2.75)
			frame()
		accept_event()
	elif event is InputEventMouseMotion and left_down:
		rotation_y -= event.relative.x*.008
		tilt = clampf(tilt+event.relative.y*.005,-.05,.8)
		frame()
		accept_event()
