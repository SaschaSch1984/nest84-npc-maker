extends SceneTree
# Exercise the real workshop, file chooser, export and both rig levels.
# Run the same script with -- --baseline on a separate, unchanged 0.4 copy.
var checks:=0
var failures:=0
var ui
var initial:=false

func _initialize():
	call_deferred("_probe")

func check(v:bool,what:String):
	checks+=1
	if not v:
		failures+=1
		if failures<=10:printerr("FAIL ",what)

func settle():
	await process_frame
	await process_frame

func chooser():
	ui.widgets.read.pressed.emit()
	await settle()
	check(ui.dialog.visible,"dialog opened")
	check(ui.dialog.current_file==ui.dialog.current_path.get_file(),"filename/path")
	return ui.dialog.current_file

func measurement(level:int)->String:
	ui._tap("lod",level)
	await settle()
	check(ui.is_far==(level==1) and ui.stage.body.get_meta("lod")==level,"real LOD")
	return ui.widgets.stats.text.split("·")[1].strip_edges().split(" m")[0]

func fleece()->float:
	# Measure the detailed rest mesh independently of the workshop value.
	var body:Node3D=ui.stage.body
	var rig:Skeleton3D=body.get_node("Rig")
	var vertices:PackedVector3Array=rig.get_node("Surface").mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var bounds:Vector2i=body.get_meta("joint_ranges")["Body"]
	var high=0.
	for j in range(bounds.x,bounds.y):high=maxf(high,vertices[j].y)
	return high*rig.scale.y

func _probe():
	initial=OS.get_cmdline_user_args().has("--baseline")
	ui=load("res://ui/main.tscn").instantiate()
	root.add_child(ui)
	await settle()
	ui._tap("species",3)
	var draft=ui.row.duplicate(true)
	var near_text=await measurement(0)
	var near_raw=ui.stage.tall
	var far_text=await measurement(1)
	var far_raw=ui.stage.tall
	check(ui.row.id=="n84.sheep.84.000000" and ui.row==draft,"seed 84, unchanged")
	check(near_text=="0,58" and far_text==("0,55" if initial else "0,58"),"seed 84 readout")
	check(is_equal_approx(near_raw,.58345569) and is_equal_approx(far_raw,.55437138),"unaltered geometry")
	print("Seed 84 sheep · LOD 0/1 · shown ",near_text," / ",far_text," m · raw ",near_raw," / ",far_raw," m")
	ui._tap("species",4)
	ui.widgets.first_name.text="Probe"
	ui.widgets.first_name.text_changed.emit("Probe")
	await settle()
	var saved=ui.row.duplicate(true)
	var directory=ProjectSettings.globalize_path("user://ui05-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()])
	ui.export_override=directory
	await ui.write_out(false)
	check(ui.output_path.begins_with(directory+"/"),"own export path")
	if failures>0 and not ui.output_path.begins_with(directory+"/"):
		ui.free()
		quit(1)
		return
	ui.reset_seed(85)
	await settle()
	var other=ui.row.duplicate(true)
	check(other!=saved,"distinct seed")
	var selected=await chooser()
	check(selected==("manifest.json" if initial else "population.json"),"default file")
	check(not ui.dialog.get_ok_button().disabled,"confirmation enabled")
	ui.dialog.get_ok_button().pressed.emit()
	await settle()
	var restored:bool=ui.row==saved
	check(not ui.dialog.visible and restored!=initial,"default choice outcome")
	print("Deer · default ",selected," · restored by confirmation ",restored)
	if initial:
		check(ui.row==other and ui.read_profile(ui.output_path.path_join("population.json")),"manual recovery")
	else:
		check(not ui.read_profile(ui.output_path.path_join("manifest.json")) and ui.row==saved,"reject manifest")
		var before=ui.output_path.path_join("population.json")
		var renamed=ui.output_path.path_join("individual.json")
		check(DirAccess.rename_absolute(before,renamed)==OK,"move test file")
		check(await chooser()=="" and ui.dialog.get_ok_button().disabled,"no stale filename")
		ui.dialog.hide()
		check(ui.read_profile(renamed) and ui.row==saved,"renamed JSON still valid")
		check(DirAccess.rename_absolute(renamed,before)==OK,"restore test file")
		check(await chooser()=="population.json","reopened chooser")
		ui.dialog.hide()
		print("Manifest rejected · absent profile clears selection · reopened chooser restored")
	for name in ["model.scn","manifest.json","population.csv","population.tres","population.json"]:
		check(DirAccess.remove_absolute(ui.output_path.path_join(name))==OK,"remove test file")
	check(DirAccess.remove_absolute(ui.output_path)==OK,"remove test export")
	check(DirAccess.remove_absolute(directory)==OK,"remove test folder")
	if not initial:
		var pairs=0
		var heights={}
		for age in [0,5,12]:
			for sex in [0,1]:
				for value in [85,100,115]:
					ui.reset_seed(84+pairs)
					ui._tap("species",3)
					ui.widgets.age.value=age
					ui._tap("sex",sex)
					ui.widgets.height.value=value
					# Enter far first on every other pair to catch stale measurements.
					var a=await measurement(pairs%2)
					var peak=fleece() if pairs%2==0 else 0.
					var b=await measurement(1-pairs%2)
					if pairs%2==1:peak=fleece()
					check(a==b and a==("%.2f"%peak).replace(".",","),"calibrated fleece")
					heights[a]=true
					pairs+=1
		check(heights.size()>=6,"size responds to growth and height")
		print("Sheep · ",pairs," near/far pairs · ",heights.size()," distinct labels · age/sex/height varied")
	ui.free()
	print("Workshop ",("baseline" if initial else "candidate")," · checks ",checks," · failures ",failures)
	quit(int(failures>0))
