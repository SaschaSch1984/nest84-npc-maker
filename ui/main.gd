extends Control
signal farm_requested

# Die Vorschau hält genau ein lokales Exemplar. Serien werden aus ihrem Seed
# separat erzeugt, damit ein Einzelentwurf nie unbemerkt eine ganze Serie ändert.
const Generator = preload("res://core/generator.gd")
const Stage = preload("res://ui/stage.gd")
const INK := Color("111419")
const PANEL := Color("1b2026")
const FIELD := Color("252c34")
const RULE := Color("39414b")
const GOLD := Color("efc784")
const WHITE := Color("f5f3ec")
const MUTED := Color("b0bcc5")
const SOFT := Color("87d9bd")
const ALERT := Color("ff9d8b")
const SPECIES := ["human","sylvan","ox","sheep","deer"]
const Heritage=preload("res://core/heritage.gd")
const NAMES := ["Mensch","Sylvan","Ochse","Schaf","Hirsch"]
const COLORS := ["skin","hair","cloth","accent"]
const TRAITS := ["courage","diligence","sociability","curiosity","empathy","ambition"]
const START_SEED := 84
# Sheep v1 rest-space Y of the detailed Body fleece. Horns belong to Head.
# tests/workshop05.gd checks both levels against the detailed vertex range.
const FLEECE_Y := 1.55811309814453
var core := Generator.new()
var stage := Stage.new()
var current_seed := START_SEED
var drafts := {}
var row := {}
var widgets := {}
var boxes: Array[Control] = []
var busy := false
var writing := false
var is_far := false
var rebuilding := false
var output_path := ""
var title_font := SystemFont.new()
var mono := SystemFont.new()
var book: GradientTexture2D
var test_mode := false
var failures := 0
var checks := 0
var export_override := ""
var config_error := ""
var snapshots := ""
var dialog: FileDialog

var phrases:Dictionary=preload("res://i18n/other.gd").localized()

func _ui(message_text:String) -> String:
	return phrases.get(message_text,message_text)

func _ready():
	for arg in OS.get_cmdline_user_args():
		if arg == "--test-ui":test_mode = true
		if arg.begins_with("--capture="):snapshots = arg.trim_prefix("--capture=")
		if arg.begins_with("--config="):
			if not core.load_config(arg.trim_prefix("--config=")):
				config_error = core.error
	title_font.font_names = PackedStringArray(["Georgia","Noto Serif","DejaVu Serif","serif"])
	mono.font_names = PackedStringArray(["Consolas","DejaVu Sans Mono","monospace"])
	book = GradientTexture2D.new()
	book.width = 512
	book.height = 512
	book.fill = GradientTexture2D.FILL_RADIAL
	book.fill_from = Vector2(.5,.485)
	book.fill_to = Vector2(.5,1.15)
	book.gradient = Gradient.new()
	book.gradient.colors = PackedColorArray([Color("53504a"),Color("35373a"),Color("1b2026"),Color("14171c")])
	book.gradient.offsets = PackedFloat32Array([0., .41, .83, 1.])
	theme = design()
	build()
	reset_seed(START_SEED)
	if config_error:
		status(_ui("Konfiguration ungültig · ") + config_error, ALERT)
		widgets["single"].disabled = true
		widgets["bulk"].disabled = true
	if test_mode:call_deferred("ui_test")
	elif snapshots:call_deferred("capture")

func badge(p: Vector2, r: float):
	var points := PackedVector2Array([p+Vector2(-r,0),p+Vector2(0,-r),p+Vector2(r,0),p+Vector2(0,r)])
	draw_colored_polygon(points,GOLD)

func _draw():
	draw_rect(Rect2(0,0,1280,800),INK)
	draw_rect(Rect2(0,72,1280,646),PANEL)
	draw_texture_rect(book,Rect2(314,72,652,646),false)
	for x in [314,966]:draw_line(Vector2(x,72),Vector2(x,718),RULE)
	for y in [71,718]:draw_line(Vector2(0,y),Vector2(1280,y),RULE)
	draw_line(Vector2(203,20),Vector2(203,52),RULE)
	# Faltmarke und Drehring sind frei gezeichnet.
	for p in [[27,48,27,24,49,47,49,24],[35,25,42,18,59,35,54,40],[43,47,35,55,18,38,22,34]]:
		var poly := PackedVector2Array()
		for i in range(0,p.size(),2):poly.append(Vector2(p[i],p[i+1]))
		draw_polyline(poly,GOLD,2.1,true)
	var origin := Vector2(640,383)
	for radius in [211,218]:
		draw_arc(origin,radius,.1,TAU-.1,180,Color("f7da9b22"),1.,true)
	for i in 72:
		var dir:=Vector2.from_angle(i*TAU/72.)
		draw_line(origin+dir*219,origin+dir*(232 if i%6==0 else 223),Color("f7da9b44"),1.,true)
	for x in [28,994]:
		for y in ([133,496] if x==28 else [133,298,423]):
			draw_line(Vector2(x,y),Vector2(x+258,y),RULE)
			draw_line(Vector2(x,y),Vector2(x+34,y),GOLD)
	for x in [354,926]:
		badge(Vector2(x,384),4.)
		draw_line(Vector2(x,361),Vector2(x,374),RULE)
		draw_line(Vector2(x,394),Vector2(x,407),RULE)

func box(fill: Color, edge: Color, radius:=6, w:=1) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = fill
	b.border_color = edge
	b.set_border_width_all(w)
	b.set_corner_radius_all(radius)
	b.content_margin_left = 10
	b.content_margin_right = 10
	b.content_margin_top = 2
	b.content_margin_bottom = 2
	return b

func design() -> Theme:
	var th := Theme.new()
	th.default_font_size = 15
	var focus := box(Color.TRANSPARENT,GOLD,6,2)
	focus.draw_center=false
	for kind in ["Button","LineEdit","OptionButton","ColorPickerButton"]:
		th.set_stylebox("normal",kind,box(FIELD,RULE))
		th.set_stylebox("hover",kind,box(Color("313a44"),Color("86755d")))
		th.set_stylebox("pressed",kind,box(Color("514637"),GOLD))
		th.set_stylebox("focus",kind,focus)
		th.set_stylebox("disabled",kind,box(PANEL,RULE))
		th.set_color("font_color",kind,WHITE)
		th.set_color("font_hover_color",kind,GOLD)
		th.set_color("font_disabled_color",kind,MUTED)
	th.set_stylebox("panel","PopupMenu",box(INK,RULE,6))
	th.set_stylebox("hover","PopupMenu",box(FIELD,GOLD,4))
	th.set_color("font_color","PopupMenu",WHITE)
	th.set_color("font_hover_color","PopupMenu",GOLD)
	th.set_constant("v_separation","PopupMenu",8)
	for state in ["slider","grabber_area","grabber_area_highlight"]:
		var shape := box(RULE if state=="slider" else GOLD,Color.TRANSPARENT,2,0)
		shape.set_content_margin_all(2)
		th.set_stylebox(state,"HSlider",shape)
	return th

func put(key:String, c: Control, x:int, y:int, w:int, h:int):
	c.name = key
	c.position = Vector2(x,y)
	c.size = Vector2(w,h)
	add_child(c)
	widgets[key] = c
	boxes.append(c)
	return c

func label(key:String,msg:String,x:int,y:int,w:int,h:int,px:=14,color:=MUTED,alignment:=0,style:="" ) -> Label:
	var c := Label.new()
	c.text = msg
	c.mouse_filter=Control.MOUSE_FILTER_STOP
	c.horizontal_alignment = alignment
	c.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	c.clip_text = true
	c.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	c.add_theme_color_override("font_color",color)
	c.add_theme_font_size_override("font_size",px)
	if style=="serif":c.add_theme_font_override("font",title_font)
	if style=="mono":c.add_theme_font_override("font",mono)
	return put(key,c,x,y,w,h)

func button(key:String,msg:String,x:int,y:int,w:int,h:int,fn:Callable,primary:=false) -> Button:
	var c := Button.new()
	c.text = msg
	c.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	c.pressed.connect(fn)
	if primary:
		c.add_theme_stylebox_override("normal",box(GOLD,GOLD))
		c.add_theme_stylebox_override("hover",box(Color("ffdda5"),Color("ffdda5")))
		c.add_theme_stylebox_override("pressed",box(Color("d4a972"),Color("d4a972")))
		for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
			c.add_theme_color_override(state,INK)
	return put(key,c,x,y,w,h)

func text_field(key:String,x:int,y:int,w:int) -> LineEdit:
	var c := LineEdit.new()
	c.max_length = 128
	c.text_changed.connect(func(value):
		if not busy:
			row[key]=value.strip_edges()
			describe()
	)
	c.text_submitted.connect(func(_value):c.release_focus())
	return put(key,c,x,y,w,36)

func choose(key:String,items:Array,x:int,y:int,w:int,h:=36) -> OptionButton:
	var c := OptionButton.new()
	c.fit_to_longest_item=false
	c.clip_text=true
	c.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	c.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	for item in items:c.add_item(item)
	c.item_selected.connect(func(index):select_item(key,index))
	return put(key,c,x,y,w,h)

func number(key:String,lo:int,hi:int,x:int,y:int,w:int) -> SpinBox:
	var c := SpinBox.new()
	c.min_value = lo
	c.max_value = hi
	c.step = 1
	c.update_on_text_changed = false
	c.get_line_edit().alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.get_line_edit().add_theme_font_override("font",mono)
	if key=="age":
		c.value_changed.connect(func(value):
			if not busy:
				row.age = int(value)
				synchronize()
		)
	return put(key,c,x,y,w,36)

func slider(key:String,msg:String,x:int,y:int,lo:int,hi:int):
	label("tag_"+key,msg,x,y,102,24)
	var c := HSlider.new()
	c.min_value = lo
	c.max_value = hi
	c.step = 1
	c.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	c.value_changed.connect(func(value):
		if busy:return
		var scaled := key in ["body","height"]
		if scaled:row[key] = float(value)*.01
		else:row[key] = int(value)
		if key=="role_share":row.individual_share=100-int(value)
		widgets["value_"+key].text = str(int(value))+("%" if scaled or key=="role_share" else "")
		describe()
		if key=="role_share":
			core.sync_role(row)
			update_role()
		if scaled:request_build()
	)
	put(key,c,x+104,y,104,24)
	label("value_"+key,"",x+208,y,50,24,14,GOLD,2,"mono")

func build():
	label("brand","NEST84",75,14,122,44,24,GOLD,0,"mono")
	label("brand_title","NPC Maker",201,12,106,46,17,WHITE,0,"serif")
	button("farm",_ui("Hof"),310,18,59,36,func():if not writing:farm_requested.emit())
	button("crowd",_ui("Gruppe"),376,18,87,36,show_group).tooltip_text=_ui("Testfeld mit automatischem Detailwechsel öffnen. Strg + G wechselt zurück.")
	button("read",_ui("Profil öffnen"),470,18,140,36,choose_profile).tooltip_text=_ui("Ein zuvor exportiertes Einzelprofil aus population.json erneut bearbeiten")
	label("animal_clip_label",_ui("Bewegungen"),28,433,258,22)
	label("animal_clips",_ui("Ruhe   ·   Gang   ·   Grasen"),28,458,258,36,14,WHITE)
	label("seed_label","SEED",624,18,61,36,13,GOLD,2,"mono")
	number("seed",-2147483647,2147483647,698,18,148)
	button("apply_seed",_ui("Laden"),855,18,99,36,func():
		widgets.seed.apply()
		reset_seed(int(widgets.seed.value))
	).tooltip_text=_ui("Generiertes Ausgangsprofil laden. Einzeländerungen werden verworfen.")
	button("variant",_ui("Nächster Seed"),964,18,140,36,func():
		var old_kind:=SPECIES.find(row.species)
		reset_seed(current_seed+1 if current_seed<2147483647 else 0)
		if old_kind>=2:select_item("species",old_kind)
	).tooltip_text=_ui("Mit einem neuen Seed ein anderes Profil erzeugen")
	button("restore",_ui("Zurücksetzen"),1114,18,138,36,func():reset_seed(current_seed))
	label("left",_ui("Profil"),28,84,204,44,24,WHITE,0,"serif")
	label("left_index","01",234,89,52,36,14,GOLD,2,"mono")
	label("kind",_ui("Art"),28,146,112,22)
	label("sex_label",_ui("Geschlecht"),172,146,114,22)
	choose("species",(NAMES+Heritage.LABELS).map(_ui),28,173,136)
	choose("sex",[_ui("Weiblich"),_ui("Männlich")],172,173,114)
	label("first_tag",_ui("Vorname"),28,219,118,22)
	label("last_tag",_ui("Nachname"),153,219,133,22)
	text_field("first_name",28,245,117)
	text_field("last_name",153,245,133)
	label("age_tag",_ui("Alter in Jahren"),28,291,127,22)
	label("stage_tag",_ui("Lebensphase"),161,291,125,22)
	number("age",0,999,28,317,124)
	label("life_stage","",161,317,125,36,15,GOLD)
	label("job_tag",_ui("Beruf"),28,363,258,22)
	choose("profession_id",[],28,389,258)
	label("class_tag",_ui("Kampfklasse"),28,433,258,22)
	choose("combat_class",[_ui("Keine")]+core.cfg.classes,28,458,258)
	label("shape",_ui("Körperbau"),28,506,258,30,18,WHITE,0,"serif")
	slider("height",_ui("Größe"),28,545,85,115)
	slider("body",_ui("Statur"),28,579,80,120)
	slider("role_share",_ui("Rollenanteil"),28,613,0,100)
	widgets.role_share.tooltip_text=_ui("Anteil der regulären Entscheidungen für die Rolle. Der Rest bleibt für individuelle Interessen.")
	label("role_tag",_ui("Verhalten"),28,645,110,24)
	label("role","",140,645,146,24,13,GOLD,2)
	label("profile_id","",28,674,258,26,13,MUTED,0,"mono")
	label("right",_ui("Gestaltung"),994,84,214,44,24,WHITE,0,"serif")
	label("right_index","02",1210,89,42,36,14,GOLD,2,"mono")
	label("hair_label",_ui("Frisur"),994,146,258,22)
	choose("hair_style",[_ui("Kurz"),_ui("Zopf"),_ui("Knoten"),_ui("Locken")],994,173,258)
	label("outfit_label",_ui("Kleidung"),994,219,258,22)
	choose("outfit",[_ui("Wandertracht"),_ui("Werkstatt"),_ui("Wams")],994,245,258)
	label("animal_head",_ui("Altersstufen"),994,146,258,22)
	label("animal_kind","",994,173,258,36,18,WHITE,0,"serif")
	label("animal_id",_ui("Herde"),994,219,258,22)
	label("herd","",994,245,258,36,13,GOLD,0,"mono")
	label("swatches",_ui("Fellfarben"),994,307,258,30,18,WHITE,0,"serif")
	choose("aspect",[_ui("Variante")],994,296,131)
	choose("climate",["Mild",_ui("Kälte"),_ui("Hitze"),_ui("Regen")],1131,296,121)
	widgets.climate.tooltip_text=_ui("Klimakleidung unabhängig von der Herkunft wählen")
	for i in 4:
		var c := ColorPickerButton.new()
		c.edit_alpha = false
		c.mouse_default_cursor_shape=CURSOR_POINTING_HAND
		var key:String=COLORS[i]
		c.color_changed.connect(func(color):
			if busy:return
			row[key]=color.to_html(false)
			c.tooltip_text="#"+row[key].to_upper()
			describe()
			request_build()
		)
		put(key,c,994+66*i,349,60,34)
		label("tag_"+key,[_ui("Haut"),_ui("Haar"),_ui("Stoff"),_ui("Akzent")][i],994+66*i,385,60,25,13,MUTED,1)
	label("traits",_ui("Charakter"),994,431,258,30,18,WHITE,0,"serif")
	for i in 6:
		slider(TRAITS[i],[_ui("Mut"),_ui("Fleiß"),_ui("Geselligkeit"),_ui("Neugier"),_ui("Empathie"),_ui("Ehrgeiz")][i],994,475+35*i,0,100)
	label("name","",336,84,404,46,26,WHITE,1,"serif")
	choose("face_style",[_ui("Gesicht · Seed"),_ui("Weich"),_ui("Kantig"),_ui("Markant"),_ui("Schmal")],751,90,183)
	widgets.face_style.tooltip_text=_ui("Gesicht aus der ID ableiten oder Form selbst wählen")
	label("subtitle","",340,131,600,26,14,GOLD,1)
	put("preview",stage,326,159,628,459)
	stage.make_stage()
	label("stats","",335,622,610,23,13,MUTED,1,"mono")
	choose("clip",[_ui("Ruhe"),_ui("Gang"),_ui("Laufen")],345,657,126)
	button("play","Pause",479,657,101,36,toggle_play)
	button("view",_ui("Zentrieren"),588,657,116,36,stage.reset_camera).tooltip_text=_ui("Ansicht zurücksetzen. Mit der Maus drehen und mit dem Rad zoomen.")
	label("lod_label","Details",715,657,91,36,14,MUTED,2)
	choose("lod",[_ui("Nah"),_ui("Fern")],818,657,113)
	label("note","",28,729,628,25,15,SOFT)
	label("subline","",28,759,628,24,13,MUTED)
	button("open",_ui("Ordner"),658,741,93,36,open_folder).disabled = true
	number("count",1,5000,770,741,97).value = 5000
	button("bulk",_ui("Serie aus Seed"),876,741,162,36,func():write_out(true)).tooltip_text=_ui("Neue Haushalte aus dem aktiven Seed. Einzeländerungen gelten nur für das aktuelle Profil.")
	button("single",_ui("Profil exportieren"),1048,741,204,36,func():write_out(false),true).tooltip_text=_ui("Diesen Entwurf als JSON, CSV und Godot-Resource speichern.")

func status(message:String, tint:=SOFT, details:=""):
	widgets.note.text = message
	widgets.note.tooltip_text = message
	widgets.note.add_theme_color_override("font_color",tint)
	widgets.subline.text = details if details else _ui("Einzelprofil mit 3D-Szene   ·   Serie als JSON, CSV und Godot-Resource")
	widgets.subline.tooltip_text = widgets.subline.text

func describe():
	var nickname := ("%s %s" % [row.first_name,row.last_name]).strip_edges()
	widgets["name"].text=nickname if nickname else _ui("Ohne Namen")
	widgets["name"].tooltip_text=nickname
	var kind := SPECIES.find(row.species)
	var job:String = widgets.profession_id.text
	widgets.subtitle.text = "%s    /    %s    /    %d %s" % [widgets.species.text,job,row.age,_ui("Jahr") if row.age==1 else _ui("Jahre")]
	widgets.profile_id.text = row.id
	if not core.validate(row):
		status(core.error, ALERT, _ui("Vor dem Export bitte Namen und Eingaben prüfen."))
	elif config_error:
		status(_ui("Konfiguration ungültig · ") + config_error, ALERT)
	else:
		status(_ui("Entwurf    ·    Seed %d    ·    %s") % [current_seed,widgets.life_stage.text])

func select_item(key:String,index:int):
	if busy or index<0:return
	match key:
		"species":
			var code:String=Heritage.FORMS[index-SPECIES.size()] if index>=SPECIES.size() else ""
			var kind:String=Heritage.family(code) if code else SPECIES[index]
			if row.species == kind and row.get("lineage","")==code:return
			drafts[row.species if row.species in Generator.ANIMAL else "humanoid"]=row
			if kind in Generator.ANIMAL:
				row=drafts[kind] if drafts.has(kind) else core.animal(kind,0,current_seed)
			else:
				row=drafts.humanoid if drafts.has("humanoid") else core.generate(1,current_seed)[0]
				row.species=kind
				if row.get("lineage","")!=code:row.erase("aspect")
				if code:row.lineage=code
				else:row.erase("lineage")
			synchronize()
		"aspect":
			if not row.has("lineage"):return
			if index==0:row.erase("aspect")
			else:row.aspect=index-1
			request_build()
		"climate":
			if row.species in Generator.ANIMAL:return
			if index==0:row.erase("climate")
			else:row.climate=Heritage.CLIMATES[index]
			request_build()
		"sex":
			row.sex = "f" if index==0 else "m"
			synchronize()
		"profession_id":
			row.profession_id=core.cfg.professions[index]
			synchronize(false)
		"combat_class":
			row.combat_class="" if index==0 else core.cfg.classes[index-1]
			synchronize(false)
		"face_style":
			if index==0:row.erase("face_style")
			else:row.face_style=index-1
			request_build()
		"hair_style","outfit":
			row[key]=index
			describe()
			request_build()
		"clip":stage.start_clip(["idle","walk","run","graze"][index])
		"lod":
			is_far = index==1
			request_build()

func reset_seed(code:int):
	current_seed=code
	drafts.clear()
	row=core.generate(1,current_seed)[0]
	widgets.seed.value=current_seed
	synchronize()

func synchronize(refresh:=true):
	busy=true
	core.sync_role(row)
	var animal := SPECIES.find(row.species)>=2
	var young:bool = row.life_stage=="child"
	var code:=Heritage.FORMS.find(row.get("lineage",""))
	widgets.species.select(SPECIES.size()+code if code>=0 else SPECIES.find(row.species))
	widgets.aspect.clear()
	widgets.aspect.add_item(_ui("Variante"))
	widgets.aspect.visible=not animal
	widgets.aspect.disabled=code<0
	widgets.aspect.tooltip_text=_ui("Eine Herkunft mit Varianten wählen")
	if code>=0:
		for choice in Heritage.ASPECTS[code]:widgets.aspect.add_item(_ui(choice))
		widgets.aspect.tooltip_text= _ui(Heritage.FEATURES[code])+_ui(" · Erste Auswahl folgt der Profil-ID")
		widgets.aspect.select(int(row.get("aspect",-1))+1)
	widgets.climate.visible=not animal
	widgets.climate.select(Heritage.CLIMATES.find(row.get("climate","temperate")))
	widgets.swatches.visible=animal
	widgets.sex.select(0 if row.sex=="f" else 1)
	widgets.first_name.text=row.first_name
	widgets.last_name.text=row.last_name
	widgets.first_tag.text="Name" if animal else _ui("Vorname")
	widgets.last_tag.text=_ui("Zusatz") if animal else _ui("Nachname")
	widgets.age.max_value=core.cfg.animal_ages[row.species][2] if animal else core.cfg.max_age
	widgets.age.value=row.age
	widgets.life_stage.text={"adult":_ui("Erwachsen"),"child":_ui("Jungtier") if animal else _ui("Kind"),"elder":_ui("Senior")}[row.life_stage]
	var jobs:OptionButton=widgets.profession_id
	jobs.clear()
	var animal_job:String={"wild":_ui("Wildtier"),"flock":_ui("Herdentier"),"draught":_ui("Zugtier")}.get(row.animal_role,"")
	jobs.disabled=animal or young
	if jobs.disabled:
		jobs.add_item(animal_job if animal else row.profession_id)
	else:
		for item in core.cfg.professions:jobs.add_item(item)
		jobs.select(core.cfg.professions.find(row.profession_id))
	widgets.job_tag.text=_ui("Rolle") if animal else _ui("Beruf")
	widgets.combat_class.visible=not animal
	widgets.class_tag.visible=not animal
	widgets.combat_class.disabled=young or core.cfg.classes.is_empty()
	widgets.combat_class.select(core.cfg.classes.find(row.combat_class)+1)
	for key in ["hair_label","hair_style","outfit","outfit_label","cloth","accent","tag_cloth","tag_accent"]:
		widgets[key].visible=not animal
	for key in ["animal_head","animal_kind","animal_id","herd"]:widgets[key].visible=animal
	widgets.animal_clip_label.visible=animal
	widgets.animal_clips.visible=animal
	if animal:
		var stages:Array=core.cfg.animal_ages[row.species]
		widgets.animal_kind.text=_ui("Reif ab %d   ·   Alt ab %d")%[stages[0], stages[1]]
	widgets.herd.text=row.herd_id
	widgets.tag_skin.text=_ui("Fell") if animal else _ui("Haut")
	widgets.tag_hair.text="Details" if animal else _ui("Haar")
	for key in ["hair_style","outfit"]:widgets[key].select(row[key])
	update_role()
	for key in COLORS:
		widgets[key].color=Color(row[key])
		widgets[key].tooltip_text="#"+row[key].to_upper()
	for key in TRAITS+["height","body","role_share"]:
		var scaled:bool=key in ["body","height"]
		var value:int=roundi(float(row[key])*100.) if scaled else int(row[key])
		widgets[key].value=value
		widgets["value_"+key].text=str(value)+("%" if scaled or key=="role_share" else "")
	var clip:OptionButton=widgets.clip
	if animal and clip.item_count<4:clip.add_item(_ui("Grasen"))
	widgets.face_style.visible=not animal
	widgets.face_style.select(int(row.get("face_style",-1))+1)
	if not animal and clip.item_count>3:clip.remove_item(3)
	clip.select(maxi(0,["idle","walk","run","graze"].find(stage.clip) if animal or stage.clip!="graze" else 0))
	busy=false
	describe()
	if refresh:request_build()

func update_role():
	var animal:bool=row.species not in ["human","sylvan"]
	widgets.role.text = (_ui("Bedürfnisse") if animal else (_ui("Basis") if row.master_id=="" else _ui("Rollenprofil")))
	widgets.role.tooltip_text=_ui("%s · %d %% Rolle / %d %% individuell") % [row.master_id if row.master_id else row.task_kind,row.role_share,row.individual_share]

func request_build():
	if rebuilding:return
	rebuilding=true
	call_deferred("rebuild")

func rebuild():
	rebuilding=false
	stage.rebuild(row,is_far)
	var n:int=stage.body.get_meta("triangles")
	var digits := str(n)
	var text := ""
	for i in digits.length():
		if i>0 and (digits.length()-i)%3==0:text+="."
		text+=digits[i]
	var height_m:float=stage.tall
	var description:=""
	if stage.body.get_meta("rig_id")=="sheep.v1":
		var rig:Skeleton3D=stage.body.get_node("Rig")
		height_m=FLEECE_Y*rig.scale.y
		description=_ui(" bis zum Vlies")
	widgets.stats.text=_ui("%s   ·   %s m%s   ·   %s Dreiecke   ·   LOD %d") % [stage.body.get_meta("rig_id"),("%.2f"%height_m).replace(".",","),description,text,int(is_far)]

func toggle_play():
	if not stage.player:return
	stage.play_or_pause()
	widgets.play.text = "Pause" if stage.running else _ui("Weiter")

func choose_profile():
	if dialog==null:
		dialog=FileDialog.new()
		dialog.file_mode=FileDialog.FILE_MODE_OPEN_FILE
		dialog.access=FileDialog.ACCESS_FILESYSTEM
		dialog.title=_ui("Einzelprofil öffnen")
		dialog.file_selected.connect(read_profile)
		add_child(dialog)
	# Prefer the profile even when the export folder also contains manifest.json.
	# Other filenames remain available through the dialog's all-files filter.
	dialog.filters=PackedStringArray([_ui("population.json ; Einzelprofil")])
	dialog.current_dir=output_path if output_path else ProjectSettings.globalize_path("user://")
	dialog.current_file="population.json" if FileAccess.file_exists(dialog.current_dir.path_join("population.json")) else ""
	dialog.popup_centered_ratio(.7)

func read_profile(path:String) -> bool:
	# Nur flache Profildaten akzeptieren. Keine fremden Godot-Ressourcen ausführen.
	var data=FileAccess.open(path,FileAccess.READ)
	if not data or data.get_length()>65536:
		status(_ui("Bitte eine einzelne Profil-JSON bis 64 KiB wählen."),ALERT)
		return false
	var parser:=JSON.new()
	if parser.parse(data.get_as_text())!=OK or not parser.data is Array or parser.data.size()!=1 or not parser.data[0] is Dictionary:
		status(_ui("Erwartet wird population.json mit genau einem Profil."),ALERT)
		return false
	var candidate:Dictionary=parser.data[0]
	if not core.validate(candidate):
		status(_ui("Ungültiges Profil"),ALERT,core.error)
		return false
	var shape:=row.duplicate()
	var extra:=0
	for key in ["face_style","aspect","climate","lineage"]:
		shape.erase(key)
		if candidate.has(key):extra+=1
	if candidate.size()!=shape.size()+extra or not candidate.has_all(shape.keys()):
		status(_ui("Profilschema passt nicht zur Werkstatt."),ALERT)
		return false
	if candidate.has("face_style"):candidate.face_style=int(candidate.face_style)
	if candidate.has("aspect"):candidate.aspect=int(candidate.aspect)
	for key in shape:
		if row[key] is int:
			candidate[key]=int(candidate[key])
		elif row[key] is float:
			candidate[key]=float(candidate[key])
	drafts.clear()
	row=candidate
	current_seed=int(row.seed)
	widgets.seed.value=current_seed
	synchronize()
	status(_ui("Einzelprofil geladen    ·    Seed %d")%current_seed,SOFT,path)
	return true

func open_folder():
	if output_path and OS.shell_open(output_path)!=OK:
		status(_ui("Ordner nicht erreichbar"),ALERT,output_path)

func write_out(batch:bool):
	if writing or config_error:return
	widgets.age.apply()
	widgets.count.apply()
	widgets.seed.apply()
	if int(widgets.seed.value)!=current_seed:
		status(_ui("Seed zuerst mit „Laden“ anwenden oder zurücksetzen."), ALERT)
		return
	if not batch and not core.validate(row):
		status(core.error, ALERT)
		return
	writing=true
	var data:Dictionary=row.duplicate(true)
	var code:=current_seed
	var total:=int(widgets.count.value)
	var lod:=is_far
	for k in ["bulk","single"]:widgets[k].disabled=true
	status(_ui("Ausgabe wird erstellt …"),GOLD)
	await get_tree().process_frame
	await get_tree().process_frame
	var folder := ProjectSettings.globalize_path("user://exports") if not export_override else export_override
	var stamp:=Time.get_datetime_string_from_system(false,true).replace(":","").replace(" ","-")
	var path:=folder.path_join("%s-%d-%s-%d"%["serie" if batch else "profil",code,stamp,Time.get_ticks_usec()])
	var rows:Array=core.generate(total,code) if batch else [data]
	if core.save_batch(rows,path):
		output_path=path
		widgets.open.disabled=false
		var success:=true
		if not batch:
			var model:Node3D=stage.factory.build_rig(data,lod)
			model.set_meta("profile_id",data.id)
			var packed:=PackedScene.new()
			success=packed.pack(model)==OK and ResourceSaver.save(packed,path.path_join("model.scn"),ResourceSaver.FLAG_COMPRESS)==OK
			model.free()
		if not success:
			status(_ui("Profil gespeichert, 3D-Szene konnte nicht gespeichert werden."),ALERT,path)
		elif batch:
			status(_ui("%d Profile neu aus Seed %d exportiert")%[rows.size(),code],SOFT,path)
		else:
			status(_ui("Profil und 3D-Szene gespeichert    ·    LOD %d")%int(lod),SOFT,path)
	else:
		status(_ui("Export fehlgeschlagen"),ALERT,core.error)
	for k in ["bulk","single"]:widgets[k].disabled=false
	writing=false

var group_view
func show_group():
	if writing:return
	if group_view:
		group_view.queue_free()
		group_view=null
		show()
		stage.set_process(true)
		return
	group_view=load("res://crowd/studio.tscn").instantiate()
	group_view.embedded=true
	group_view.closed.connect(show_group)
	hide()
	stage.set_process(false)
	add_child(group_view)

func _unhandled_key_input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_G and event.is_command_or_control_pressed():
			show_group()
			accept_event()
		elif group_view:return
		elif event.keycode==KEY_S and event.is_command_or_control_pressed():
			write_out(false)
			accept_event()
		elif event.keycode==KEY_O and event.is_command_or_control_pressed():
			choose_profile()
			accept_event()
		elif event.keycode==KEY_F and not event.ctrl_pressed:
			stage.reset_camera()
			accept_event()
		elif event.keycode==KEY_SPACE:
			toggle_play()
			accept_event()

func capture():
	if DisplayServer.get_name()=="headless" or not snapshots.is_absolute_path():
		printerr("Ein Grafikfenster und ein absoluter Zielordner werden benötigt.")
		get_tree().quit(2)
		return
	if DirAccess.make_dir_recursive_absolute(snapshots)!=OK:
		get_tree().quit(3)
		return
	for kind in SPECIES:
		var file:=snapshots.path_join(kind+".png")
		if FileAccess.file_exists(file):
			printerr("Zieldatei existiert bereits.")
			get_tree().quit(4)
			return
		reset_seed(84 if kind=="human" else (815 if kind=="sylvan" else 512))
		select_item("species",SPECIES.find(kind))
		await get_tree().process_frame
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image:=get_viewport().get_texture().get_image()
		if not image or image.save_png(file)!=OK:
			get_tree().quit(5)
			return
	get_tree().quit(0)

func verify(ok:bool,msg:String):
	checks+=1
	if not ok:
		if failures<36:printerr("UI · ",msg)
		failures+=1

func inspect_layout():
	var active:Array[Control]=[]
	for control in boxes:
		if not control.visible:continue
		var rect:=control.get_rect()
		verify(Rect2(0,0,1280,800).encloses(rect),"Außerhalb "+str(control.name)+" "+str(rect))
		for other in active:
			var r:=other.get_rect()
			if rect.intersects(r):
				verify(false,"Schnitt %s %s / %s %s"%[control.name,rect,other.name,r])
		if control is Label and not control.text.is_empty() and not control.name in ["subline","note"]:
			var font:Font=control.get_theme_font("font")
			var px:=control.get_theme_font_size("font_size")
			var measured:=font.get_string_size(control.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px)
			verify(measured.x<=rect.size.x and measured.y<=rect.size.y+1,"Text %s · %s in %s"%[control.name,measured,rect.size])
		if control is OptionButton and not control.text.is_empty():
			var font:=control.get_theme_font("font")
			var measured:=font.get_string_size(control.text,HORIZONTAL_ALIGNMENT_LEFT,-1,control.get_theme_font_size("font_size"))
			verify(measured.x+38<=rect.size.x,"Auswahl %s · %s in %s"%[control.name,measured,rect.size])
		active.append(control)
	verify(active.size()>60,"Bedienelemente")

func _tap(key:String,index:int):
	var btn:OptionButton=widgets[key]
	btn.select(index)
	btn.item_selected.emit(index)

func inspect_camera():
	# Kamera-Halbraum nach Transformation aller starren deformierte Punkte.
	# Acht Posen je Clip bei extremer Statur und auf beiden Detailstufen.
	stage.transition_mode=false
	var largest := Vector2.ZERO
	var sampled := 0
	var segments := 0
	for i in SPECIES.size()+Heritage.FORMS.size():
		_tap("species",i)
		if i>=SPECIES.size():
			_tap("climate",1+i%3)
			_tap("aspect",1+i%3)
		var ages: Array=core.cfg.animal_ages.get(row.species,[core.cfg.adult_age,core.cfg.elder_age,core.cfg.max_age])
		for age in [0,ages[0],ages[2]]:
			widgets.age.value=age
			widgets.height.value=85
			widgets.body.value=120
			for lod in 2:
				_tap("lod",lod)
				await get_tree().process_frame
				await get_tree().process_frame
				stage.reset_camera()
				var inv:=stage.camera.global_transform.affine_inverse()
				var half_y:=stage.camera.size*.5
				var half_x:=half_y*stage.size.aspect()
				var pieces:=stage.body.find_children("*","MeshInstance3D",true,false)
				verify(pieces.size()>0,"Netzteile")
				for clip in stage.player.get_animation_list():
					stage.start_clip(clip)
					for tick in 8:
						sampled+=1
						stage.player.seek(stage.player.current_animation_length*tick*.125,true)
						stage.player.advance(0.)
						var points:PackedVector3Array=preload("res://models/native.gd").sample(stage.body)[Mesh.ARRAY_VERTEX]
						var local:=inv*points
						var ex:=0.
						var ey:=0.
						for v in local:
							ex=maxf(ex,absf(v.x))
							ey=maxf(ey,absf(v.y))
						largest=largest.max(Vector2(ex/half_x,ey/half_y))
						segments+=points.size()
	stage.transition_mode=true
	verify(largest.x<1. and largest.y<1. and sampled==864+144*Heritage.FORMS.size(),"Startansicht mit vollständigem Modell")
	print("Kameraprobe · ",sampled," Posen · ",segments," deformierte Punkte · größte relative Halbausdehnung ",largest)

func ui_test():
	await get_tree().process_frame
	await get_tree().process_frame
	verify(not config_error,"Konfiguration")
	var base:=row.duplicate(true)
	verify(core.validate(base),"Startprofil")
	print("Startprofil · ",base.first_name," ",base.last_name," · ",base.species," · ",base.age," · ",base.profession_id)
	inspect_layout()
	widgets.variant.pressed.emit()
	verify(row.seed==START_SEED+1 and row.id!=base.id,"Nächster Seed")
	widgets.seed.get_line_edit().text=str(START_SEED)
	widgets.apply_seed.pressed.emit()
	verify(row==base,"Wiederherstellung")
	var before:=stage.builds
	for i in SPECIES.size():
		_tap("species",i)
		var is_human:=i<2
		verify(row.species==SPECIES[i] and core.validate(row),"Art "+SPECIES[i])
		verify(widgets.combat_class.visible==is_human and widgets.outfit.visible==is_human,"Sichtbarkeit")
		widgets.age.value=0.
		verify(row.life_stage=="child" and not row.combat_active,"Jung")
		verify(widgets.profession_id.disabled,"Kind oder Tier")
		widgets.age.value=widgets.age.max_value
		verify(row.life_stage=="elder" and core.validate(row),"Alter")
		_tap("sex",i%2)
		if is_human:
			_tap("profession_id",1)
			_tap("combat_class",1)
			_tap("outfit",2)
			_tap("hair_style",3)
			verify(row.profession_id==core.cfg.professions[1] and row.combat_class==core.cfg.classes[0],"Rolle und Klasse")
		widgets.height.value=115
		widgets.body.value=80
		widgets.courage.value=44
		widgets.role_share.value=42
		verify(row.role_share==42 and row.individual_share==58,"Rollenanteil")
		widgets.skin.color=Color("f1c295")
		widgets.skin.color_changed.emit(widgets.skin.color)
		verify(row.skin=="f1c295" and is_equal_approx(row.body,.80) and row.courage==44 and core.validate(row),"Farben, Merkmale und Maße")
		_tap("lod",0)
		await get_tree().process_frame
		await get_tree().process_frame
		verify(stage.builds==before+1,"Zusammengefasste Vorschau")
		verify(stage.body.get_meta("rig_id")==row.rig_id and stage.tall>.15,"Rig")
		before=stage.builds
		var dense:int=stage.body.get_meta("triangles")
		_tap("clip",1 if is_human else 3)
		verify(stage.player.current_animation==("walk" if is_human else "graze"),"Profilclip "+SPECIES[i])
		widgets.play.pressed.emit()
		verify(not stage.player.is_playing(),"Pause")
		_tap("lod",1)
		await get_tree().process_frame
		await get_tree().process_frame
		verify(stage.body.get_meta("triangles")<dense and not stage.player.is_playing(),"LOD und Zeit")
		verify(stage.builds==before+1,"Ein Fernmodell")
		before=stage.builds
		widgets.play.pressed.emit()
		verify(stage.player.is_playing(),"Fortsetzen")
		inspect_layout()
		print("Vorschau · ",row.species," · ",row.rig_id," · ",dense," / ",stage.body.get_meta("triangles")," Dreiecke")
	for i in Heritage.FORMS.size():
		_tap("species",i+SPECIES.size())
		verify(row.lineage==Heritage.FORMS[i] and widgets.aspect.item_count==4,"Körpergruppe")
		for n in 3:
			_tap("aspect",n+1)
			_tap("climate",n+1)
			verify(row.aspect==n and core.validate(row) and row.climate==Heritage.CLIMATES[n+1],"Variante")
			inspect_layout()
		_tap("climate",0)
	_tap("species",0)
	verify(not row.has("lineage") and not row.has("aspect"),"Familienwechsel")
	_tap("face_style",4)
	verify(row.face_style==3,"Gesichtsform")
	_tap("face_style",0)
	verify(not row.has("face_style"),"Gesichtsform aus Seed")
	_tap("clip",2)
	verify(stage.player.current_animation=="run","Laufen")
	verify(row.courage==44 and row.hair_style==3 and row.skin=="f1c295","Entwurf je Körperfamilie")
	var wheel:=InputEventMouseButton.new()
	wheel.button_index=MOUSE_BUTTON_WHEEL_UP
	wheel.pressed=true
	stage._gui_input(wheel)
	verify(stage.zoom>1.,"Zoom")
	show_group()
	await get_tree().process_frame
	await get_tree().process_frame
	for tick in 90:
		if group_view and group_view.stream.active.size()>0:break
		await get_tree().process_frame
	verify(group_view and group_view.stream.active.size()>0,"Gruppe öffnen")
	show_group()
	await get_tree().process_frame
	verify(visible and row.courage==44,"Entwurf unverändert")
	await inspect_camera()
	widgets.view.pressed.emit()
	verify(stage.camera.transform.is_finite(),"Kamera")
	widgets.restore.pressed.emit()
	_tap("lod",0)
	widgets.first_name.text=""
	widgets.first_name.text_changed.emit("")
	verify(not core.validate(row),"Pflichtfeld")
	_tap("species",SPECIES.size()+3)
	_tap("aspect",2)
	_tap("climate",1)
	_tap("face_style",2)
	widgets.first_name.text="Probe"
	widgets.first_name.text_changed.emit("Probe")
	verify(row.first_name=="Probe" and core.validate(row),"Änderung")
	export_override=ProjectSettings.globalize_path("user://ui-test-"+str(Time.get_ticks_usec()))
	await write_out(false)
	var dst:=output_path
	var scene:=dst.path_join("model.scn")
	verify(FileAccess.file_exists(scene),"Szenenausgabe")
	if FileAccess.file_exists(scene):
		var readback:PackedScene=load(scene)
		var model:=readback.instantiate()
		verify(model.get_meta("profile_id")==row.id and model.get_node("AnimationPlayer").has_animation("walk"),"Modell erneut geladen")
		verify(ResourceLoader.get_dependencies(scene).is_empty(),"Lokale Ressourcen")
		model.free()
	reset_seed(83)
	verify(read_profile(dst.path_join("population.json")) and row.first_name=="Probe" and row.face_style==1 and row.get("aspect")==1 and row.get("climate")=="cold" and row.get("lineage")=="fox" and current_seed==START_SEED,"Einzelprofil laden")
	widgets.count.get_line_edit().text="13"
	await write_out(true)
	verify(dst!=output_path,"Zielordner")
	verify(not read_profile(output_path.path_join("population.json")) and row.first_name=="Probe","Massenimport abgewiesen")
	for target in [dst,output_path]:
		var expected:=1 if target==dst else 13
		var file:String=target.path_join("population.json")
		if FileAccess.file_exists(file):
			var rows:Array=JSON.parse_string(FileAccess.get_file_as_string(file))
			verify(rows.size()==expected,"Anzahl beim Export")
			verify(rows[0].first_name==("Probe" if expected==1 else base.first_name),"Serie getrennt")
		else:verify(false,"Export "+file)
		if target!=export_override and target.begins_with(export_override+"/"):
			for key in ["model.scn","population.json","population.csv","population.tres","manifest.json"]:
				if FileAccess.file_exists(target.path_join(key)):
					DirAccess.remove_absolute(target.path_join(key))
			DirAccess.remove_absolute(target)
	DirAccess.remove_absolute(export_override)
	print("UI · ",checks," Prüfungen · ",failures," Fehler · 1280 × 800 · Szenenstart, Layout, Detailstufen, Profil und Serie")
	get_tree().quit(1 if failures>0 else 0)
