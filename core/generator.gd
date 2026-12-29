extends RefCounted
## Pure data. An index belongs to its own random stream, independent of the viewport.
const Writer = preload("res://core/writer.gd")
const VERSION := "nest84.profile/1"
const HUMAN := ["human", "sylvan"]
const ANIMAL := ["ox", "sheep", "deer"]
const PERSONAL := ["courage", "diligence", "sociability", "curiosity", "empathy", "ambition"]
const COAT := {
	"ox": ["a9613b","70402f","b78e69","e0d1b3","433737","78493a"],
	"sheep": ["f2e7d0","bda58c","6c5a51","d9d4c7","a89785"],
	"deer": ["af7040","9d5a31","865337","b7855c","715140"]
}
const HAIR := ["291d22","754532","b77242","d3ad79","392d30","562f23","985238"]
const SKIN := ["edbd9c","d89d77","b57651","91573e","75483b","553329","e5b492"]
const CLOTHES := [
	["235964","e3b65e"],["904637","e9c78e"],["43517a","d6b17c"],["32594d","da9e64"],
	["733e50","d6a158"],["785732","c1ceb3"],["53476b","dfb984"],["34516b","df9466"]
]
const HOBBIES := ["Töpfern","Tanzen","Klettern","Malen","Singen","Lesen","Gärtnern","Flechten"]
const GIVEN := {
	"f": ["Jela","Metta","Rina","Fenna","Leona","Anika","Mara","Edna","Alva","Naila","Jora","Farah","Merit","Enna","Vina","Ronja"],
	"m": ["Alwin","Irko","Bero","Keno","Bennet","Nils","Jonah","Luan","Aron","Olli","Eli","Jarno","Sami","Tom","Fin","Remo"]
}
const FAMILY_A := ["Korn","Birn","Ried","Moos","Tann","Rot","Eich","Fels","Amsel","Erlen","West","Lind","Dorn","Sommer","Hain","Sand","Rosen","Winter","Holz","Kiesel"]
const FAMILY_B := ["bach","feld","hain","busch","grund","tal","berg","steg","bruch","holz","rain","wiese","hoff","wald","anger","garten","horst","mann","ufer","ried"]
const BASE := {
	"adult_age":18,"elder_age":65,"max_age":92,
	"household_size":5,"masters":true,"role_share":75,
	"animal_ages":{"ox":[3,15,24],"sheep":[2,10,16],"deer":[2,13,22]},
	"professions":["Weberei","Backstube","Gerberei","Küferei","Schäferei","Mühle","Schmiede","Fischerei",
		"Buchbinderei","Schreinerei","Schneiderei","Gärtnerei","Bergbau","Imkerei","Handel","Fährdienst",
		"Steinmetzerei","Glasbläserei","Färberei","Seilerei","Dachdeckerei","Keramik","Wachdienst","Pflege",
		"Landbau","Fuhrdienst","Kartografie","Kochkunst","Botenwesen","Schreibstube","Forstarbeit","Musik"],
	"classes":["Schild","Bogen","Klinge","Stab","Speer","Axt","Armbrust","Heilkunst"]
}
const TASKS := ["weave","bake","tan_hide","make_barrel","watch_flock","grind","forge","fish",
	"bind_book","join_wood","sew","tend_garden","mine","inspect_hives","trade","ferry",
	"cut_stone","shape_glass","dye","twist_rope","repair_roof","shape_clay","patrol","care",
	"cultivate","transport","map","cook","carry_letter","transcribe","tend_forest","perform"]
var cfg: Dictionary = BASE.duplicate(true)
var error := ""

func fail(why: String) -> bool:
	error = why
	return false

static func _integer(v: Variant, lo: int, hi: int) -> bool:
	return (v is int or v is float) and v >= lo and v <= hi and int(v) == v

func _band(a: Array) -> bool:
	return a.size()==3 and _integer(a[0],1,500) and _integer(a[1],2,999) and _integer(a[2],3,1000) and a[0]<a[1] and a[1]<=a[2]

func _names(values: Array, allow_empty: bool) -> bool:
	if values.size()>128 or (not allow_empty and values.is_empty()):
		return false
	var seen := {}
	for v in values:
		if not (v is String) or v=="Lernen" or seen.has(v) or not Writer.clean(v) or v=="":
			return false
		seen[v] = true
	return true

func load_config(absolute_json_path: String) -> bool:
	error=""
	if not absolute_json_path.is_absolute_path() or not FileAccess.file_exists(absolute_json_path):
		return fail("Konfigurationsdatei fehlt")
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(absolute_json_path))!=OK or not json.data is Dictionary:
		return fail("Konfiguration muss ein JSON-Objekt sein")
	var next := BASE.duplicate(true)
	for key in json.data:
		if not next.has(key):
			return fail("Unbekanntes Feld "+key)
		var v: Variant=json.data[key]
		if next[key] is int:
			if not _integer(v,0,1000):
				return fail("Ganzzahl erwartet für "+key)
			next[key]=int(v)
		elif typeof(v)!=typeof(next[key]):
			return fail("Falscher Typ für "+key)
		else:
			next[key]=v
	if not _band([next.adult_age,next.elder_age,next.max_age]) or next.adult_age<2:
		return fail("Altersgrenzen ungültig")
	if next.household_size<1 or next.household_size>12 or next.role_share>100:
		return fail("Haushaltsgröße oder Rollenanteil ungültig")
	if not _names(next.professions,false) or not _names(next.classes,true):
		return fail("Berufe oder Klassen ungültig")
	if next.animal_ages.size()!=ANIMAL.size():
		return fail("Tieraltersgruppen fehlen")
	for species in ANIMAL:
		var bounds: Variant=next.animal_ages.get(species)
		if not bounds is Array or not _band(bounds):
			return fail("Tieralter ungültig für "+species)
		next.animal_ages[species]=[int(bounds[0]),int(bounds[1]),int(bounds[2])]
	cfg=next
	return true

func species_stage(species: String, age: int) -> String:
	var cuts: Array=cfg.animal_ages.get(species,[cfg.adult_age,cfg.elder_age,cfg.max_age])
	return "child" if age<cuts[0] else ("elder" if age>=cuts[1] else "adult")

func _job(id: String) -> String:
	var i := BASE.professions.find(id)
	return TASKS[i] if i>=0 else "work"

func sync_role(row: Dictionary) -> void:
	var kind := str(row.species)
	row.life_stage=species_stage(kind,int(row.age))
	var young: bool=row.life_stage=="child"
	row.master_id=""
	row.animal_role=""
	row.herd_id=""
	row.rig_id="biped.v1" if kind in HUMAN else kind+".v1"
	row.animation_profile=row.rig_id
	row.role_share=clampi(int(row.get("role_share",cfg.role_share)),0,100)
	row.individual_share=100-row.role_share
	if kind in HUMAN:
		if young:
			if row.get("family_role")=="partner":row.family_role="member"
			row.profession_id="Lernen"
			row.combat_class=""
		else:
			if not row.profession_id in cfg.professions:
				row.profession_id=cfg.professions[0]
			if not row.combat_class in cfg.classes:
				row.combat_class=""
		row.task_kind="learn" if young else _job(row.profession_id)
		if cfg.masters and not young and row.task_kind!="work":
			row.master_id="role."+row.task_kind
	else:
		row.profession_id=""
		row.combat_class=""
		row.herd_id=row.household_id
		row.animal_role="wild" if kind=="deer" else "flock"
		if kind=="ox" and row.life_stage=="adult":
			row.animal_role="draught"
		row.task_kind="graze"
	row.combat_active=not row.combat_class.is_empty()

# A fresh RNG per entity and household. The global Godot RNG is never mutated.
func _stream(seed_value: int, tag: String) -> RandomNumberGenerator:
	var rng:=RandomNumberGenerator.new()
	rng.seed=(str(seed_value)+"/"+tag).sha256_text().left(15).hex_to_int()
	return rng

func _pick(rng: RandomNumberGenerator, values: Array) -> Variant:
	return values[rng.randi_range(0,values.size()-1)]

func _base(id: String, kind: String, age: int, seed_value: int, rng: RandomNumberGenerator) -> Dictionary:
	var palette: Array=_pick(rng,CLOTHES)
	var row: Dictionary={
		"schema_version":VERSION,"id":id,"seed":seed_value,"species":kind,"age":age,
		"sex":"f" if rng.randi()%2==0 else "m",
		"body":rng.randi_range(80,120)/100.0,"height":rng.randi_range(85,115)/100.0,
		"skin":_pick(rng,SKIN),"hair":_pick(rng,HAIR),"cloth":palette[0],"accent":palette[1],
		"hair_style":rng.randi_range(0,3),"outfit":rng.randi_range(0,2),
		"first_name":"","last_name":"","profession_id":"","combat_class":"","household_id":"",
		"parent_a":"","parent_b":"","family_role":"","hobby":"",
		"animal_role":"","animation_profile":"","combat_active":false,"herd_id":"",
		"individual_share":100-cfg.role_share,"life_stage":"","master_id":"","rig_id":"",
		"role_share":cfg.role_share,"task_kind":""
	}
	for key in PERSONAL:
		row[key]=rng.randi_range(0,100)
	return row

func _id(seed_value: int, kind: String, index: int) -> String:
	return "n84.%s.%d.%06d" % [kind,seed_value,index]

func generate(count: int, seed_value: int) -> Array:
	error=""
	var out: Array=[]
	if count<0 or count>100000 or (seed_value < -2147483647 or seed_value>2147483647):
		fail("Anzahl oder Seed außerhalb des Bereichs")
		return out
	var serial:=0
	while out.size()<count:
		var hid:=_id(seed_value,"home",serial)
		serial+=1
		var shared:=_stream(seed_value,hid)
		var size:=shared.randi_range(1,cfg.household_size)
		var surname: String=_pick(shared,FAMILY_A)+_pick(shared,FAMILY_B)
		var kind: String=_pick(shared,HUMAN)
		var partner_kind: String=_pick(shared,HUMAN) if shared.randi()%3==0 else kind
		var age_a:=shared.randi_range(cfg.adult_age,cfg.max_age)
		var age_b:=clampi(age_a+shared.randi_range(-7,7),cfg.adult_age,cfg.max_age)
		# Older pairs can have grown children. Their age gap stays at least adult_age.
		var max_child:=mini(age_a,age_b)-int(cfg.adult_age)
		var next_child:=mini(max_child, maxi(0,maxi(age_a,age_b)-shared.randi_range(cfg.adult_age,cfg.adult_age+20)))
		var start:=out.size()
		var first_names:={}
		for place in range(mini(count-start,size)):
			var id:=_id(seed_value,"person",out.size())
			var rng:=_stream(seed_value,id)
			var age:=age_a if place==0 else age_b
			var species:=kind if place==0 else partner_kind
			var child:=place>=2 and next_child>=0
			if child:
				age=next_child
				next_child-=shared.randi_range(1,5)
				species=kind if rng.randi()%2==0 else partner_kind
			elif place>=2:
				age=rng.randi_range(cfg.adult_age,cfg.max_age)
				species=_pick(rng,HUMAN)
			var row:=_base(id,species,age,seed_value,rng)
			var pool: Array=GIVEN[row.sex]
			var offset:=rng.randi_range(0,pool.size()-1)
			while first_names.has(pool[offset]):
				offset=(offset+1)%pool.size()
			row.first_name=pool[offset]
			first_names[row.first_name]=true
			row.last_name=surname
			row.household_id=hid
			row.family_role="member" if place>=2 or size==1 else "partner"
			if child:
				row.family_role="offspring"
				row.parent_a=out[start].id
				row.parent_b=out[start+1].id
				for key in ["skin","hair","height"]:
					if shared.randi()%5!=0:
						var parent: Dictionary=out[start+int(shared.randi()%2)]
						if key!="hair" or parent.life_stage!="elder":
							row[key]=parent[key]
			if place>=2 and not child:
				row.last_name=_pick(rng,FAMILY_A)+_pick(rng,FAMILY_B)
			if age>=cfg.elder_age:
				row.hair=_pick(rng,["ded8ca","9c9284","b6b2ac","706d6c"])
			row.profession_id=_pick(rng,cfg.professions)
			if not cfg.classes.is_empty() and rng.randi()%4==0:
				row.combat_class=_pick(rng,cfg.classes)
			row.hobby=_pick(rng,HOBBIES)
			sync_role(row)
			out.append(row)
	return out

func animal(kind: String,index: int,seed_value: int) -> Dictionary:
	error=""
	if not kind in ANIMAL or index<0 or index>999999 or (seed_value < -2147483647 or seed_value>2147483647):
		fail("Unbekannte Tierart, ungültiger Index oder Seed")
		return {}
	var id:=_id(seed_value,kind,index)
	var rng:=_stream(seed_value,id)
	var age:=rng.randi_range(0,cfg.animal_ages[kind][2])
	var row:=_base(id,kind,age,seed_value,rng)
	row.first_name={"deer":"Hirsch","ox":"Rind","sheep":"Schaf"}[kind]+" %03d"%(index+1)
	row.skin=_pick(rng,COAT[kind])
	row.hair=_pick(rng,["302927","5c4135","815537","44352e"])
	row.household_id=_id(seed_value,"herd."+kind,floori(index/8.))
	row.family_role="member"
	sync_role(row)
	return row

func validate(row: Dictionary) -> bool:
	error=""
	for key in ["schema_version","id","species","life_stage","sex","skin","hair","cloth","accent","first_name","last_name","profession_id","combat_class","household_id","master_id","parent_a","parent_b","family_role","hobby","herd_id","animal_role","rig_id","animation_profile","task_kind"]:
		if not row.get(key) is String or not Writer.clean(row[key]):
			return fail("Ungültiges Textfeld "+key)
	if row.schema_version!=VERSION or row.id=="" or row.first_name=="" or row.household_id=="":
		return fail("Profilversion, Name, ID oder Haushalt ungültig")
	var kind: String=row.species
	if (not kind in HUMAN and not kind in ANIMAL) or not row.sex in ["f","m"]:
		return fail("Unbekannte Spezies oder Körperform")
	var high:=int(cfg.max_age) if kind in HUMAN else int(cfg.animal_ages[kind][2])
	if not _integer(row.get("age"),0,high) or not _integer(row.get("seed"),-2147483647,2147483647):
		return fail("Alter oder Seed ungültig")
	if not preload("res://core/heritage.gd").valid(row):return fail("Ungültige Körpergruppe oder Klimakleidung")
	if row.has("face_style") and (kind in ANIMAL or not _integer(row.face_style,0,3)):
		return fail("Gesichtsform ungültig")
	if not _integer(row.get("outfit"),0,2) or not _integer(row.get("hair_style"),0,3):
		return fail("Stilindex ungültig")
	if not _integer(row.get("role_share"),0,100) or not _integer(row.get("individual_share"),0,100):
		return fail("Rollenanteile ungültig")
	for key in PERSONAL:
		if not _integer(row.get(key),0,100):
			return fail("Merkmal ungültig "+key)
	for key in ["skin","hair","cloth","accent"]:
		if row[key].length()!=6 or not row[key].is_valid_hex_number(false) or not Color.html_is_valid(row[key]):
			return fail("Farbwert ungültig "+key)
	for key in ["body","height"]:
		var x: Variant=row.get(key)
		var lim:=.2 if key=="body" else .15
		if not (x is int or x is float) or not is_finite(float(x)) or absf(float(x)-1.)>lim+.000001:
			return fail("Proportion ungültig "+key)
	if not row.get("combat_active") is bool or not row.family_role in ["member","partner","offspring"] or (kind in ANIMAL and row.family_role!="member"):
		return fail("Status oder Familienrolle ungültig")
	var matched: bool=row.parent_a!="" and row.parent_b!="" and row.parent_a!=row.parent_b
	if row.family_role=="offspring":
		if not matched or kind in ANIMAL or row.id in [row.parent_a,row.parent_b]:
			return fail("Elternbezug ungültig")
	elif row.parent_a!="" or row.parent_b!="":
		return fail("Unerwarteter Elternbezug")
	var expected:=row.duplicate()
	sync_role(expected)
	for key in ["life_stage","family_role","master_id","task_kind","animation_profile","rig_id","profession_id","combat_class","combat_active","herd_id","animal_role","individual_share"]:
		if row[key]!=expected[key]:
			return fail("Abhängiges Feld inkonsistent "+key)
	return true

func validate_batch(rows: Array, allow_external: bool=false) -> bool:
	error=""
	if rows.is_empty():
		return fail("Leere Auswahl")
	var by_id:={}
	for row in rows:
		if not row is Dictionary:
			return fail("Profilobjekt erwartet")
		if not validate(row):
			return false
		if by_id.has(row.id):
			return fail("Doppelte ID "+row.id)
		by_id[row.id]=row
	for row in rows:
		if row.family_role!="offspring":
			continue
		for parent in [row.parent_a,row.parent_b]:
			if not by_id.has(parent):
				if allow_external: continue
				return fail("Fehlender Elternbezug "+parent)
			var other: Dictionary=by_id[parent]
			if other.household_id!=row.household_id or not other.species in HUMAN or other.age-row.age<cfg.adult_age:
				return fail("Haushalt oder Altersabstand passt nicht "+parent)
	return true

func save_batch(rows: Array, absolute_outdir: String) -> bool:
	if not validate_batch(rows,rows.size()==1):
		return false
	var why:=Writer.write(rows,absolute_outdir,cfg)
	return true if why=="" else fail(why)
