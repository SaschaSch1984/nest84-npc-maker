extends SceneTree
# Integration test for deterministic authoring, import and intent adapter.
const Generator = preload("res://core/generator.gd")
const Scheduler = preload("res://core/scheduler.gd")
const Notes = preload("res://core/knowledge.gd")
const PIN := "e8df826e0dbb4ad6130138b5555c5e11f3a539a219c9b5caad634ff624dc4443"
var checked:=0
var faults:=0
var tmp: String
var g:=Generator.new()
var accepted: Array=[]
var permit:=true
var current:={}

func check(ok: bool, label: String) -> void:
	checked+=1
	if not ok:
		faults+=1
		if faults<12:printerr("FAIL · ",label)

func population(rows: Array) -> void:
	var ids:={}
	var roles:={}
	var homes:={}
	var stages:={}
	var children:=0
	var mixed:=0
	var names:={}
	var peers:={}
	for row in rows:
		ids[row.id]=row
		stages[row.life_stage]=stages.get(row.life_stage,0)+1
		if row.master_id!="":roles[row.master_id]=true
		homes[row.household_id]=true
		var named:String=row.household_id+":"+row.first_name
		check(not names.has(named),"Vorname im Haushalt")
		names[named]=true
		if row.life_stage=="child":
			check(row.combat_class=="" and row.profession_id=="Lernen" and row.master_id=="","Kinder")
		if row.family_role=="offspring":
			children+=1
			var a:Dictionary=ids[row.parent_a]
			var b:Dictionary=ids[row.parent_b]
			check(a.household_id==b.household_id and b.household_id==row.household_id and mini(a.age,b.age)-row.age>=g.cfg.adult_age,"Bezüge")
			if a.species!=b.species:mixed+=1
		var fingerprint:=[row.sex,row.skin,row.hair,row.cloth,row.outfit,row.hair_style,row.body,row.height]
		peers[fingerprint]=true
	check(g.validate_batch(rows),g.error)
	check(rows.size()==5000 and ids.size()==5000 and stages.size()==3 and roles.size()==32 and mixed>0,"Umfang")
	check(g.generate(127,84)==rows.slice(0,127),"Präfix")
	check(g.generate(3,85)!=rows.slice(0,3),"anderer Seed")
	check(not g.validate_batch([rows[0],rows[0]]),"Doppelte ID")
	var child: Dictionary=rows.filter(func(r):return r.family_role=="offspring")[0].duplicate()
	check(not g.validate_batch([child]) and g.validate_batch([child],true),"Externe Bezüge")
	child.age=rows[0].age
	child.parent_a=child.id
	check(not g.validate(child),"Selbstbezug")
	var minor:Dictionary=rows[1].duplicate()
	minor.age=0
	g.sync_role(minor)
	check(minor.family_role=="member" and minor.combat_class=="" and g.validate(minor),"Editor Alterswechsel")
	for count in [0,-1,100001]:check(g.generate(count,1).is_empty(),"Grenzwerte")
	check(g.animal("wolf",0,1).is_empty(),"Unbekannte Tierart")
	var invalid:Dictionary=rows[0].duplicate()
	for mutation in [["skin","ABC"],["body",INF],["height",2.0],["sex","unknown"],["age",1.33],["first_name","=1"],["first_name"," +CMD"],["age",101],["outfit",3]]:
		var bad:=invalid.duplicate()
		bad[mutation[0]]=mutation[1]
		check(not g.validate(bad),"Ungültiges Feld "+mutation[0])
	print("Profile ",rows.size()," · eindeutige IDs ",ids.size()," · Haushalte ",homes.size()," · Master ",roles.size()," · Altersstufen ",stages)
	print("Elternpaare referenziert in ",children," Zeilen, davon gemischt ",mixed," · verschiedene Merkmalskombinationen ",peers.size())

func export_check(rows: Array) -> void:
	for folder in ["run1","run2"]:
		check(g.save_batch(rows,tmp.path_join(folder)),g.error)
	var base:=tmp.path_join("run1")
	var other:=tmp.path_join("run2")
	var meta: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(base.path_join("manifest.json")))
	check(not g.save_batch(rows.slice(0,10),base),"Vorhandene Daten geschützt")
	for k in ["population.tres","population.json","population.csv","manifest.json"]:
		var sha:=FileAccess.get_sha256(base.path_join(k))
		check(sha!="" and sha==FileAccess.get_sha256(other.path_join(k)),k)
		if k!="manifest.json":check(meta.sha256[k]==sha,"Hash "+k)
		if k=="population.json":check(sha==PIN,"Fixwert 4.8")
		print(k," · ",sha)
	var loaded: Resource=ResourceLoader.load(base.path_join("population.tres"),"",ResourceLoader.CACHE_MODE_IGNORE)
	check(loaded!=null and loaded.get_meta("rows")==rows,"TRES-Rücklesen")
	var parsed: Array=JSON.parse_string(FileAccess.get_file_as_string(base.path_join("population.json")))
	check(parsed.size()==5000 and g.validate_batch(parsed),"JSON-Rücklesen")
	var csv:=FileAccess.open(base.path_join("population.csv"),FileAccess.READ)
	var keys:=csv.get_csv_line(";")
	var csv_ok:=true
	for row in rows:
		var record:=csv.get_csv_line(";")
		if record.size()!=keys.size():csv_ok=false;break
		for i in keys.size():
			if str(row[keys[i]])!=record[i]:csv_ok=false
	check(csv_ok and csv.get_position()==csv.get_length(),"CSV-Rücklesen")
	csv.close()

func configure() -> void:
	var alt:=Generator.new()
	check(alt.load_config(ProjectSettings.globalize_path("res://core/example.json")),alt.error)
	check(alt.species_stage("human",19)=="child" and alt.species_stage("human",20)=="adult" and alt.species_stage("human",62)=="elder","Altersgrenzen")
	var prior:Dictionary=alt.cfg.duplicate(true)
	var path:=tmp.path_join("bad.json")
	for change in [{"classes":["A","A"]},{"professions":[]},{"max_age":0},{"adult_age":80},{"role_share":150},{"animal_ages":{}},{"unknown":1},{"classes":["+x"]}]:
		var f:=FileAccess.open(path,FileAccess.WRITE)
		f.store_string(JSON.stringify(change))
		f.close()
		check(not alt.load_config(path) and alt.cfg==prior,"Fehlerhafte Konfiguration")
	var rows:=alt.generate(400,55)
	check(alt.validate_batch(rows),"Sonderregeln")
	alt.cfg.masters=false
	alt.cfg.classes=[]
	var plain:=alt.generate(400,55)
	check(plain.all(func(r):return r.master_id=="" and r.combat_class==""),"Ohne Master und Klassen")
	print("Eigene Altersgrenzen, ungültige Konfigurationen, optionale Klassen und Master geprüft")

func context(_id: String, _near: bool) -> Dictionary:
	return current
func validate(_proposal: Dictionary) -> bool:
	return permit
func submit(proposal: Dictionary) -> bool:
	accepted.append(proposal)
	return true

func decision(profile: Dictionary, c: Dictionary) -> String:
	current=c
	accepted.clear()
	var s:=Scheduler.new()
	check(s.register([profile]),"Testprofil")
	s.step(0,context,validate,submit)
	return "" if accepted.is_empty() else accepted[0].action

func actors(rows: Array) -> void:
	var herd: Array=[]
	for kind in Generator.ANIMAL:
		for i in 12:
			var a:=g.animal(kind,i,55)
			check(a.combat_class=="" and a.profession_id=="" and a.master_id=="" and a.species==kind,"Tierprofil")
			herd.append(a)
	check(g.validate_batch(herd),"Tierdaten")
	var draft:Dictionary=g.animal("ox",0,84)
	draft.age=6
	g.sync_role(draft)
	var harness:={"harnessed":true,"handler_ready":true}
	check(decision(draft,harness)=="pull","Zug")
	draft.age=0
	g.sync_role(draft)
	check(decision(draft,harness)=="follow_herd","Jungtier")
	var sheep:Dictionary=g.animal("sheep",0,84)
	sheep.age=5
	g.sync_role(sheep)
	check(decision(sheep,{"shepherd_call":true})=="follow_shepherd","Hirte")
	check(decision(sheep,{"herd_separated":true})=="rejoin_herd","Herde")
	check(decision(sheep,{"thirst":1})=="drink","Bedarf")
	check(decision(sheep,{"hunger":1})=="graze","Grasen")
	check(decision(sheep,{"fatigue":1})=="rest","Ruhe")
	check(decision(sheep,{"hour":"noon"})=="","Fehlerhafte Uhrzeit")
	check(decision(sheep,{"hunger":INF})=="","Keine unendlichen Werte")
	check(decision(sheep,{"shepherd_call":"no"})=="","Typprüfung")
	check(decision(rows[0],{"hour":23})=="sleep","Nacht")
	var deer:Dictionary=g.animal("deer",1,77)
	check(decision(deer,{"danger":true,"thirst":1})=="flee","Flucht")
	check(decision(deer,{"shepherd_call":true})!="follow_shepherd","Wild")
	accepted.clear()
	current={}
	var queue:=Scheduler.new()
	check(queue.register(rows),"Registrierung")
	check(not queue.register([deer,deer]),"Registrierung atomar")
	var nearby:=rows.slice(0,31).map(func(r):return r.id)
	queue.set_near(nearby)
	var info:=queue.step(0,context,validate,submit)
	check(info.examined==32 and info.near_examined==24 and info.distant_examined==8,"Budget")
	for i in 660:
		info=queue.step(0,context,validate,submit)
		check(info.examined<=32,"Budgetüberschreitung")
	check(accepted.size()==5000,"Abdeckung")
	var issued:={}
	for p in accepted:issued[p.request_id]=true
	check(issued.size()==5000,"Genau eine Absicht pro Slot")
	check(queue.step(1,context,validate,submit).decisions==24,"Fernkadenz")
	permit=false
	check(queue.step(10,context,validate,submit).decisions==0,"Validierung")
	permit=true
	accepted.clear()
	check(queue.register([rows[0]]),"Einzelprofil")
	queue.set_near([rows[0].id])
	for slot in 100:queue.step(slot,context,validate,submit)
	var count:=accepted.filter(func(v):return v.reason=="role").size()
	check(count==75 and accepted.size()==100,"Rollenanteil")
	queue.role_adapter=func(_p,_c,_t):return "extension"
	queue.step(100,context,validate,submit)
	check(accepted.back().action=="extension","Verhaltensadapter")
	current={"danger":true}
	queue.step(101,context,validate,submit)
	check(accepted.back().action=="seek_safety","Vorrang")
	current={}
	queue.max_attempts_per_frame=1
	queue.register(rows.slice(0,2))
	queue.set_near([rows[0].id])
	check(queue.step(0,context,validate,submit).near_examined==1,"Minimalbudget nah")
	check(queue.step(1,context,validate,submit).distant_examined==1,"Minimalbudget fern")
	var character: Dictionary=rows[0].duplicate()
	for share in [0,33,60,100]:
		character.role_share=share
		g.sync_role(character)
		queue.register([character])
		queue.set_near([character.id])
		accepted.clear()
		for slot in 100:queue.step(slot,context,validate,submit)
		check(accepted.filter(func(v):return v.reason=="role").size()==share,"Anteil "+str(share))
	print("36 Tierprofile · Hirte, Zug, Hunger/Flucht, Herde · Scheduler ",issued.size()," eindeutige Vorschläge · Rollenanteil ",count,"/100")

func memory() -> void:
	var notes:=Notes.new()
	var yes:=func(_a,_b,_topic):return true
	var no:=func(_a,_b,_topic):return false
	check(notes.observe("a","wind","Westwind","beobachtet",10,6),"Eintrag")
	check(not notes.observe("a","wind","Ostwind","beobachtet",9),"Älterer Eintrag")
	check(notes.recall("a","wind",9).is_empty() and notes.recall("b","wind",10).is_empty(),"Zeit und Isolation")
	check(not notes.share("a","b","wind",12,no),"Gespräch abgelehnt")
	check(notes.share("a","b","wind",12,yes),"Gespräch")
	var note:=notes.recall("b","wind",13)
	note.fact="Wolken"
	check(notes.recall("b","wind",14).fact=="Westwind" and notes.recall("b","wind",16).is_empty(),"Kopie und Ablauf")
	notes.forget("a")
	check(notes.recall("a","wind",13).is_empty(),"Vergessen")
	notes.limit=1
	notes.observe("a","wind","kalt","gesehen",12)
	notes.observe("a","rain","stark","gesehen",13)
	check(notes.recall("a","wind",13).is_empty() and not notes.recall("a","rain",13).is_empty(),"Speichergrenze")
	print("Gedächtnis · Isolation, Zeitgrenze, Quellen, Gesprächsfreigabe und Vergessen geprüft")

func _initialize() -> void:
	var args:=OS.get_cmdline_user_args()
	tmp=args[0] if not args.is_empty() else ProjectSettings.globalize_path("user://core-qa-"+str(Time.get_ticks_usec()))
	if not tmp.is_absolute_path() or DirAccess.dir_exists_absolute(tmp) or DirAccess.make_dir_recursive_absolute(tmp)!=OK:
		printerr("Frischen absoluten Prüfordner als Argument angeben")
		quit(2)
		return
	var rows:=g.generate(5000,84)
	population(rows)
	configure()
	actors(rows)
	memory()
	export_check(rows)
	print("Prüfungen ",checked," · Fehler ",faults)
	quit(0 if faults==0 else 1)
