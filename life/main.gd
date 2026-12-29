extends Node3D
const Sim=preload("res://life/sim.gd")
const View=preload("res://life/view.gd")
const Village=preload("res://life/village.gd")
const INK=Color("13232a")
const PAPER=Color("fff6df")
const GOLD=Color("f6cc83")
const TEAL=Color("89e0bd")
const GREY=Color("bed1d1")
const Language=preload("res://i18n/language.gd")
const YardText=preload("res://i18n/yard.gd")
var words:Dictionary=YardText.MESSAGES[Language.code()]
var model=Sim.new()
var view
var cam=Camera3D.new()
var sun=DirectionalLight3D.new()
var hud=CanvasLayer.new()
var widgets={}
var selection:=5
var focus:=false
var running:=true
var speed:=1
var rest:=0.0
var native:=false
var snooze:=false
var test:=false
var file:="user://courtyard06.bin"
var toast_until:=0
var workshop
var startup:={}
var loading:=true
var inspect:=false
var fade:=false

func _ready():
	var args=OS.get_cmdline_user_args()
	for arg in args:
		if arg=="--test-ui" or arg.begins_with("--capture="):
			cam.free()
			sun.free()
			hud.free()
			get_tree().change_scene_to_file.call_deferred("res://ui/main.tscn")
			set_process(false)
			return
	test=args.has("--test-life")
	if test:file="user://qa-yard-"+str(OS.get_process_id())+".bin"
	native=args.has("--native")
	var t=Time.get_ticks_usec()
	model.setup(self,native)
	startup["host_us"]=Time.get_ticks_usec()-t
	t=Time.get_ticks_usec()
	add_child(Village.new().build())
	startup["scenery_us"]=Time.get_ticks_usec()-t
	add_child(sun)
	sun.rotation_degrees=Vector3(-50,-37,0)
	sun.light_color=Color("fff0da")
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=36
	var sky=WorldEnvironment.new()
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("a7c7cf")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("e2efff")
	env.ambient_light_energy=.64
	sky.environment=env
	add_child(sky)
	add_child(cam)
	cam.current=true
	view=View.new(self,cam)
	add_child(hud)
	_layout()
	_camera(0.)
	_refresh()
	if test:
		set_process(false)
		call_deferred("_probe")

func _box(fill:Color,edge:Color=Color("365050"),corner:int=7)->StyleBoxFlat:
	var st=StyleBoxFlat.new()
	st.bg_color=fill
	st.border_color=edge
	st.set_border_width_all(1)
	st.set_corner_radius_all(corner)
	return st

func _place(c:Control,key:String,x:int,y:int,w:int,h:int):
	c.name=key
	c.position=Vector2(x,y)
	c.size=Vector2(w,h)
	hud.add_child(c)
	widgets[key]=c

func _panel(key,x,y,w,h):
	var c=Panel.new()
	c.add_theme_stylebox_override("panel",_box(Color("102028f5"),Color("35494d"),8))
	_place(c,key,x,y,w,h)

func _label(key,x,y,w,h,sz,tint,text=""):
	var c=Label.new()
	c.text=text
	c.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	c.add_theme_font_size_override("font_size",sz)
	c.add_theme_color_override("font_color",tint)
	c.mouse_filter=Control.MOUSE_FILTER_IGNORE
	c.clip_text=true
	c.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	_place(c,key,x,y,w,h)

func _button(key,title,x,y,w,fn:Callable,lit:=false):
	var c=Button.new()
	c.text=title
	c.focus_mode=Control.FOCUS_NONE
	c.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	c.add_theme_font_size_override("font_size",15)
	for state in ["normal","hover","pressed"]:
		var color=(GOLD if lit else Color("203842")).lightened(0. if state=="normal" else .13)
		c.add_theme_stylebox_override(state,_box(color,GOLD if lit else Color("42606a")))
		c.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",INK if lit else PAPER)
	c.pressed.connect(fn)
	_place(c,key,x,y,w,36)

func _layout():
	_panel("header",14,12,1252,59)
	_label("brand",33,15,196,51,20,GOLD,words.brand)
	_label("clock",252,15,167,51,18,PAPER)
	_button("pause",words.pause,413,23,85,_toggle,true)
	_button("speed","1 ×",505,23,55,_speed)
	_button("camera",words.camera,570,23,107,_focus)
	_button("save",words.save_game,708,23,87,_save)
	_button("load",words.load_game,802,23,80,_load)
	_label("mode",902,16,203,49,14,TEAL)
	_button("edit",words.workshop,1122,23,126,_workshop)
	_panel("stats",14,652,1252,135)
	_button("prev","‹",30,668,39,func():_pick(-1))
	_button("next","›",75,668,39,func():_pick(1))
	_label("identity",128,663,309,42,18,PAPER)
	_label("action",31,706,407,34,17,TEAL)
	_label("needs",31,742,414,30,14,GREY)
	_button("info",words.details,367,668,79,func():inspect=not inspect)
	widgets.identity.size.x=230
	_label("title",465,671,370,23,14,GOLD,words.stock_title)
	_label("stock",465,702,370,40,20,PAPER)
	_label("xp",465,742,365,30,14,GREY)
	_label("book",851,668,395,25,14,GOLD)
	for i in 3:_label("entry"+str(i),851,695+26*i,395,25,14,PAPER if i==0 else GREY)
	_label("cursor",0,0,180,30,16,PAPER)
	widgets.cursor.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	widgets.cursor.add_theme_constant_override("outline_size",6)
	widgets.cursor.add_theme_color_override("font_outline_color",INK)
	_panel("journal",20,166,356,312)
	for j in 10:
		_label("line"+str(j),36,178+j*28,325,27,15,GOLD if j in [0,6] else PAPER)
	_panel("birth",101,84,1078,67)
	_label("tip",120,86,442,61,15,PAPER)
	for i in 3:_button("course"+str(i),"",564+i*155,100,148,_select_offer.bind(i))
	_button("later",words.later,1040,100,112,func():snooze=true)
	_button("resume",words.reopen%Sim.NAMES[0],1034,84,215,func():snooze=false)
	_panel("notice",330,584,620,48)
	_label("note",342,585,596,45,16,GOLD)
	widgets.note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_notify(words.help)

func _notify(message):
	toast_until=Time.get_ticks_msec()+4250
	widgets.note.text=message

func _workshop():
	if not workshop:
		workshop=preload("res://ui/main.tscn").instantiate()
		workshop.farm_requested.connect(_return)
		add_child(workshop)
	workshop.process_mode=Node.PROCESS_MODE_INHERIT
	workshop.show()
	hud.hide()
	set_process(false)

func _return():
	workshop.hide()
	workshop.process_mode=Node.PROCESS_MODE_DISABLED
	hud.show()
	set_process(not test)

func _select_offer(i):
	var options=model.offers()
	if i<options.size() and model.choose(options[i].job):
		selection=0
		_notify(words.chosen%[Sim.NAMES[0],words.job[model.career]])
	_refresh()

func _pick(d:int):
	selection=posmod(selection+d,model.rows.size())
	fade=true
	_refresh()

func _toggle():
	running=not running
	widgets.pause.text=words.pause if running else words.resume

func _speed():
	speed={1:3,3:8,8:1}[speed]
	widgets.speed.text=str(speed)+" ×"

func _focus():
	focus=not focus
	fade=true
	widgets.camera.text=words.overview if focus else words.camera

func _save():
	_notify(words.saved if model.save_file(file) else words.save_error)

func _load():
	var fresh=Sim.new()
	fresh.setup(self,native)
	for path in [file,file+".prev"]:
		if not FileAccess.file_exists(path):continue
		if fresh.load_blob(FileAccess.get_file_as_bytes(path)):
			model.close()
			model=fresh
			rest=0.
			snooze=false
			_notify(words.loaded if path==file else words.backup)
			_camera(0.)
			view.sync(model)
			_refresh()
			return
		fresh.close()
		fresh=Sim.new()
		fresh.setup(self,native)
	fresh.close()
	_notify(words.load_error)

func _unhandled_input(e):
	if not hud.visible:return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_SPACE:_toggle()
			KEY_TAB:_pick(-1 if e.shift_pressed else 1)
			KEY_F:_focus()
			KEY_I:inspect=not inspect
			KEY_S:_save()
			KEY_L:_load()
			KEY_T:_speed()
			KEY_1,KEY_2,KEY_3:_select_offer(e.keycode-KEY_1)
	if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
		var best=70.
		for i in view.active:
			var a=view.active[i]
			var d=cam.unproject_position(a.global_position+Vector3.UP*a.get_meta("height_m")*.52).distance_to(e.position)
			if d<best:
				best=d
				selection=i
				fade=true

func _camera(dt:float):
	var point=model.sample(model.rows[selection].id,rest).pos
	var target=Vector3(point.x,.82,point.y) if focus else Vector3(0,.27,.12)
	var position_w=target+(Vector3(1.7,2.38,4.76) if focus else Vector3(.35,11.1,14.95))
	var fov=39. if focus else 46.5
	var amount=1. if dt<=0 else (1.-exp(-dt*(5.6 if fade else 19.)))
	cam.position=cam.position.lerp(position_w,amount)
	if cam.position.distance_to(position_w)<.28:fade=false
	cam.fov=lerpf(cam.fov,fov,amount)
	var rot=Basis.looking_at((target-position_w).normalized(),Vector3.UP)
	cam.basis=cam.basis.slerp(rot,amount).orthonormalized()
	sun.light_energy=.13+.99*smoothstep(-.24,.25,sin((model.hour()-6.)*TAU/24.))

func _line(rec):
	var text=Sim.NAMES[model.actors[rec.id].i]+"   ·   "+words.action[rec.action]
	for k in rec.delta:
		text+="   %+d %s"%[rec.delta[k],words.goods[k]]
	if rec.xp>0:text+="   +4 XP"
	return text

func _refresh():
	var clock=floori(model.hour()*60.)
	widgets.clock.text=words.clock%[1+floori((model.tick/180.+7.)/24.),clock/60,clock%60]
	widgets.mode.text=words.detail_levels%[view.near,view.far,14-view.near-view.far]
	var r=model.rows[selection]
	var a=model.actors[r.id]
	var cargo=model.ledger.cargo[r.id]
	var p=model.sample(r.id,rest)
	widgets.identity.text=words.identity%[r.first_name,r.age,words.job.get(r.profession_id,words.job.get(r.species,""))]
	var status=words.action[a.action]+"   ·   "+words.place[a.station]
	if p.moving:status=words.walking+words.place[a.station]
	elif p.waiting:
		status=(words.holding if model.tick<a.arrive else words.queue)+words.place[a.station]
	elif a.action=="" and a.retries>0:status=words.retry
	elif p.turn>0 and p.turn<1 and p.arc!=0. and p.work==0.:status=words.turning+words.place[a.station]
	widgets.action.text=status+("   /   "+words.goods[cargo] if cargo!="" else "")
	widgets.needs.text=words.needs%[a.hunger*100,a.thirst*100,a.fatigue*100]
	var s=model.ledger.stock
	widgets.stock.text=words.stock%[s.grain,s.wood,s.meal]
	var xp=model.ledger.xp.totals(r.id)
	widgets.xp.text=words.xp%[r.first_name,xp.role,xp.individual] if xp else words.pasture%s.grass
	widgets.book.text=words.receipts%model.actions
	var h=model.ledger.history
	for i in 3:widgets["entry"+str(i)].text=_line(h[-i-1]) if i<h.size() else (words.empty if i==0 else "")
	widgets.journal.visible=inspect
	for j in 10:widgets["line"+str(j)].visible=inspect
	if inspect:
		var track=model.memory.recall(r.id,"tracks",model.tick)
		var household=[]
		for member in model.rows:
			if member.id!=r.id and member.household_id==r.household_id:household.append(member.first_name)
		widgets.line0.text=r.first_name.to_upper()+"    /    "+(words.herd if not xp else words.household)
		widgets.line1.text=", ".join(household) if household else words.alone
		widgets.line2.text=words.motive+words.reason.get(a.reason,words.pause)
		widgets.line3.text=words.choices%[a.role,a.individual]
		widgets.line4.text=words.last+words.action.get(a.last,"—")
		if r.master_id=="hunting":
			widgets.line5.text=words.track+(words.known if track else words.unknown)
		elif selection==0:
			widgets.line5.text=words.training+words.job[model.career if model.career!="" else "processor"]
		else:
			widgets.line5.text=words.remaining%[maxf(0.,(a.due-model.tick)/30.),words.place[a.station]]
		widgets.line6.text=words.own%model.ledger.seq[r.id]
		for j in range(7,10):widgets["line"+str(j)].text=""
		var slot=7
		for j in range(h.size()-1,-1,-1):
			if h[j].id!=r.id:continue
			widgets["line"+str(slot)].text="#%d    "%h[j].sequence+_line(h[j]).trim_prefix(r.first_name+"   ·   ")
			slot+=1
			if slot==10:break
	widgets.cursor.visible=view.active.has(selection)
	if widgets.cursor.visible:
		var unit=view.active[selection]
		var at=cam.unproject_position(unit.global_position+Vector3.UP*unit.get_meta("height_m"))
		widgets.cursor.position=at-Vector2(90,35)
		widgets.cursor.text="•  "+r.first_name
	var options=model.offers()
	for k in ["birth","tip","course0","course1","course2","later"]:widgets[k].visible=not options.is_empty() and not snooze
	widgets.resume.visible=snooze and not options.is_empty()
	if not options.is_empty():
		widgets.tip.text=words.tip%Sim.NAMES[0]
		for i in 3:widgets["course"+str(i)].text="%d   %s  ·  %d"%[i+1,words.job[options[i].job],options[i].points]
	if loading:
		widgets.note.text=words.loading%(view.near+view.far)
	widgets.note.visible=loading or Time.get_ticks_msec()<toast_until
	widgets.notice.visible=widgets.note.visible

func _process(dt):
	if loading:
		view.sync(model,rest)
		if view.building==0:
			loading=false
			_notify(words.help)
		_refresh()
		return
	if running:
		rest+=minf(dt,.25)*speed*Sim.HZ
		var n=floori(rest)
		rest-=n
		model.advance(n)
	_camera(dt)
	view.sync(model,rest)
	_refresh()

func _exit_tree():
	if view:view.close()
	model.close()

var failures:=0
var qa_checks:=0
func _check(condition:bool,what:String):
	qa_checks+=1
	if not condition:
		push_error(what)
		failures+=1

func _probe():
	view.unit_limit=256
	_process(0.)
	for _i in 90:
		if view.building==0:break
		_process(0.)
	print("OVERVIEW ",view.near," / ",view.far," missing ",view.building)
	_check(view.active.size()==14 and view.near>0 and view.far>0,"overview LOD")
	var begin=model.tick
	widgets.pause.pressed.emit()
	_process(.15)
	_check(model.tick==begin,"paused")
	widgets.pause.pressed.emit()
	widgets.speed.pressed.emit()
	widgets.next.pressed.emit()
	widgets.camera.pressed.emit()
	for i in 140:_process(1./30.)
	_check(model.tick==420 and view.active.size()<13 and model.actions>10,"focus")
	_check(widgets.course0.visible,"birthday")
	widgets.later.pressed.emit()
	_refresh()
	_check(widgets.resume.visible,"future choice")
	widgets.resume.pressed.emit()
	widgets.course2.pressed.emit()
	_check(model.career=="farming","chosen course")
	widgets.info.pressed.emit()
	_refresh()
	_check(widgets.journal.visible and words.job.farming in widgets.line5.text,"details")
	widgets.save.pressed.emit()
	var state=model.snapshot()
	for i in 70:_process(1./30.)
	var future=model.snapshot()
	widgets.load.pressed.emit()
	_check(model.snapshot()==state,"restored")
	for i in 70:_process(1./30.)
	_check(model.snapshot()==future,"continuation")
	widgets.save.pressed.emit()
	FileAccess.open(file,FileAccess.WRITE).store_string("damaged")
	widgets.load.pressed.emit()
	_check(model.snapshot()==state,"previous backup")
	widgets.edit.pressed.emit()
	_check(workshop.visible and not hud.visible,"opened workshop")
	workshop.widgets.farm.pressed.emit()
	_check(hud.visible and model.snapshot()==state,"return to yard")
	for path in [file,file+".prev"]:
		if FileAccess.file_exists(path):DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("YARD_ENTRY ",JSON.stringify({"startup":startup,"checks":qa_checks,"failed":failures,"tick":model.tick,"career":model.career,"visible":view.active.size(),"data_only":14-view.active.size(),"switches":view.switches,"reused":view.pool.hits,"receipts":model.actions}))
	get_tree().quit(int(failures>0))
