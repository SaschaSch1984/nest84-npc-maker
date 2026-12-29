extends Node3D
signal closed
var stream=preload("res://crowd/stream.gd").new()
var camera:=Camera3D.new()
var host:=Node3D.new()
var embedded:=false
var elapsed:=0.
var paused:=false
var manual:=false
var offset:=0.
var message:=Label.new()
var demos:=false
var imported:=false
var proxy_count:=0
var sequence:=0
var rows:Array
var source:=""
var custom_source:=false
var loading_us:=0
var bridge
var hud:=CanvasLayer.new()

var phrases:Dictionary=preload("res://i18n/other.gd").localized()

func _ui(message_text:String) -> String:
	return phrases.get(message_text,message_text)

func _ready():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--build-us="):
			var budget:=arg.trim_prefix("--build-us=")
			if not budget.is_valid_int() or int(budget)<1000 or int(budget)>10000:
				printerr("Choose a construction budget from 1000 to 10000 microseconds.")
				get_tree().quit(2)
				return
			stream.budget_us=int(budget)
		if arg.begins_with("--jsonl="):
			custom_source=true
			source=arg.trim_prefix("--jsonl=")
	var start:=Time.get_ticks_usec()
	if custom_source:
		bridge=preload("res://population/adapter.gd").new()
		for opt in OS.get_cmdline_user_args():
			if opt.begins_with("--climates=") and not bridge.load_climates(opt.trim_prefix("--climates=")):
				printerr("Import failed. ",bridge.error)
				get_tree().quit(2)
				return
		if not source.is_absolute_path() or not bridge.load_jsonl(source):
			printerr("Import failed. Use an absolute local path. ",bridge.error)
			get_tree().quit(2)
			return
		rows=bridge.rows
		imported=true
		proxy_count=bridge.stats().fallback_rows
	else:
		var g=preload("res://core/generator.gd").new()
		rows=g.generate(5000,84)
		for i in rows.size():preload("res://core/heritage.gd").neutral(rows[i],i)
		# Three neutral animal examples in addition to the complete 5,000 personal records.
		for i in 3:
			var r=g.animal(["sheep","ox","deer"][i],i,84)
			r.age=5
			r.sex="m"
			g.sync_role(r)
			rows.insert([1,10,14][i],r)
		demos=true
	loading_us=Time.get_ticks_usec()-start
	add_child(host)
	host.name="Active"
	add_child(camera)
	camera.fov=43.
	camera.near=.04
	camera.far=62.
	camera.current=true
	make_stage()
	set_camera(0.)
	stream.setup(host,rows,camera)
	update_text()

func box(where:Vector3,extent:Vector3,col:Color):
	var floor_piece:=MeshInstance3D.new()
	var shape:=BoxMesh.new()
	shape.size=extent
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=col
	mat.roughness=.91
	shape.material=mat
	floor_piece.mesh=shape
	floor_piece.position=where
	add_child(floor_piece)
func make_stage():
	var world:=WorldEnvironment.new()
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("4e6370")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("bacfdd")
	env.ambient_light_energy=.79
	env.fog_enabled=true
	env.fog_density=.018
	env.fog_light_color=Color("81939d")
	world.environment=env
	add_child(world)
	for q in [[-49,34,1.42,"ffe7bd"],[-29,-127,.95,"afd6f6"],[-28,175,.42,"f3dfae"]]:
		var sun:=DirectionalLight3D.new()
		sun.rotation_degrees=Vector3(q[0],q[1],0)
		sun.light_energy=q[2]
		sun.light_color=Color(q[3])
		sun.shadow_enabled=q[1]==34
		sun.directional_shadow_max_distance=27.
		add_child(sun)
	box(Vector3(0,-.074,-14),Vector3(120,.146,104),Color("384851"))
	for j in range(-3,4):
		box(Vector3(j*1.95,-.001,-22),Vector3(.022,.002,72),Color("98754c") if absi(j)==3 else Color("50636a"))
	for j in range(-3,20):
		box(Vector3(0,.0001,-j*3.),Vector3(11.7,.0002,.019),Color("617078"))
	add_child(hud)
	var strip:=ColorRect.new()
	strip.size=Vector2(1280,52)
	strip.color=Color("101923e8")
	hud.add_child(strip)
	message.position=Vector2(18,13)
	message.add_theme_font_size_override("font_size",17)
	message.modulate=Color("ffdaa0")
	hud.add_child(message)
	var hint:=Label.new()
	hint.position=Vector2(20,758)
	hint.add_theme_font_size_override("font_size",17)
	hint.add_theme_constant_override("outline_size",6)
	hint.text=_ui("1 Ruhe     2 Gang     3 Laufen     0 Auto     ·     ↑ ↓ Kamera     R Fahrt     Leertaste Pause     ·     ESC Werkstatt")
	hud.add_child(hint)
	var btn:=Button.new()
	btn.text=_ui("Werkstatt")
	btn.size=Vector2(124,34)
	btn.position=Vector2(1138,9)
	btn.pressed.connect(back)
	hud.add_child(btn)

func set_camera(t:float):
	var travel:=minf(6.1,3.*floorf((rows.size()-1)/6.))
	var head:=7.4+offset-travel*(1.-cos(.255*t))
	camera.position=Vector3(.88*sin(.46*t),2.18+.86*(1.-cos(.38*t)),head)
	camera.look_at(Vector3(0,1.04,head-7.5))

func update_text():
	var n:Vector2i=stream.counts()
	var dataset:String=_ui("5.000 + 3 Tiere") if demos else _ui("%d  ·  %d Ersatzformen")%[rows.size(),proxy_count]
	message.text=_ui("NEST84    /    0.6        %s        Aktiv %d / %d        Nah %d     Fern %d        Cache %d     Wiederverwendet %d      %s")%[dataset,stream.active.size(),stream.LIMIT,n.x,n.y,stream.pool.cache.size(),stream.pool.hits,"Pause" if paused else ["Auto",_ui("Ruhe"),_ui("Gang"),_ui("Laufen")][sequence]]

func _process(delta):
	if paused:return
	var dt:=minf(.1,delta)
	if not manual:elapsed+=dt
	if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_DOWN):
		manual=true
		offset=clampf(offset+dt*4.*(int(Input.is_key_pressed(KEY_DOWN))-int(Input.is_key_pressed(KEY_UP))),-16.,5.)
	set_camera(elapsed)
	stream.advance(dt)
	if stream.tick%8==0:update_text()

func back():
	if embedded:closed.emit()
	else:get_tree().change_scene_to_file("res://ui/main.tscn")
func _input(e):
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_ESCAPE:back()
		elif e.keycode==KEY_R:
			manual=false
			offset=0.
		elif e.keycode==KEY_SPACE:paused=not paused
		elif e.keycode>=KEY_0 and e.keycode<=KEY_3:
			sequence=e.keycode-KEY_0
			stream.override_gait=["","idle","walk","run"][sequence]
		else:return
		get_viewport().set_input_as_handled()
		update_text()
func _exit_tree():
	stream.close()
