extends SceneTree
# Prove identity and role independence. Only this process holds imported rows.
const Bridge=preload("res://population/adapter.gd")
const H=preload("res://core/heritage.gd")
var failed:=0
var n:=0
func check(ok:bool,what:String):
	n+=1
	if not ok:
		failed+=1
		if failed<8:printerr(what)
func _initialize():call_deferred("run")
func run():
	var source=Bridge.new()
	var path:="user://map-"+str(OS.get_process_id())+"-"+str(Time.get_ticks_usec())+".json"
	var base=JSON.parse_string(FileAccess.get_file_as_string("res://population/sample.jsonl").split("\n")[0])
	var labels:=["Mensch"]+H.LABELS
	for i in labels.size():
		var a=base.duplicate(true)
		a.race=labels[i]
		a.source_race_index=i
		a.region_id="coast"
		source.climates={"coast":"wet"}
		check(source._reason(a).is_empty(),"Matching index")
		var one=source._project(a)
		check(one.climate=="wet" and not one.fallback and H.valid(one),"Layer mapping")
		a.climate="cold"
		var two=source._project(a)
		check(two.climate=="cold","Explicit override")
		one.erase("climate")
		two.erase("climate")
		check(one==two,"Unrelated RNG changed")
		if i:
			check(two.get("lineage")==H.FORMS[i-1],"Lineage")
			for v in 3:
				a.aspect=v
				check(source._reason(a)=="" and source._project(a).aspect==v,"Aspect selection")
			a.aspect=3
			check(not source._reason(a).is_empty(),"Range")
			a.erase("aspect")
		a.source_race_index=(i+1)%8
		check(not source._reason(a).is_empty(),"Conflict")
		a.source_race_index=i
		a.climate="winter?"
		check(not source._reason(a).is_empty(),"Invalid weather")
	var layer_file:=FileAccess.open(path,FileAccess.WRITE)
	layer_file.store_string('{"coast":"winter?"}')
	layer_file.close()
	check(not source.load_climates(path) and source.climates=={"coast":"wet"},"Failed map must leave previous config intact")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var bad:=preload("res://core/generator.gd").new().animal("deer",1,84)
	bad.lineage="cat"
	check(not H.valid(bad),"Biped on animal")
	bad.erase("lineage")
	bad.climate="cold"
	check(not H.valid(bad),"Animal weather")
	print("Lineage indices and climate layers · checks ",n," · failures ",failed)
	quit(1 if failed>0 else 0)
