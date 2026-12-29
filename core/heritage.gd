extends RefCounted
## Model attributes only. Profile species selects the rig family.
const FORMS:=["woodelf","dwarf","orc","fox","cat","dragon","demon"]
const LABELS:=["Waldelf","Zwerg","Ork","Fuchsvolk","Katzenvolk","Drachenblut","Dämon"]
const CLIMATES:=["temperate","cold","hot","wet"]
const ASPECTS:=[
	["Klassisch","Hoch","Lang"],["Jade","Saphir","Ohne"],
	["Mittel","Kurz","Lang"],["Rotfuchs","Polarfuchs","Silberfuchs"],
	["Haarfarbe","Creme","Schwarz"],["Bernstein","Eisblau","Glutrot"],
	["Weinrot","Elfenbein","Nachtlila"]
]
const FEATURES:=["Ohren","Stirnreif","Hauer","Fell","Fell","Hörner","Hörner"]

static func form(label:String)->String:
	var i:=LABELS.find(label)
	if i>=0:return FORMS[i]
	return label if label in FORMS else ""

static func family(code:String)->String:
	return "sylvan" if code=="woodelf" else "human"

static func valid(r:Dictionary)->bool:
	if r.has("lineage"):
		if not r.lineage is String or not r.lineage in FORMS or r.species!=family(r.lineage):return false
	if r.has("aspect"):
		var a:Variant=r.aspect
		if not r.has("lineage") or not (a is float or a is int) or a<0 or a>2 or a!=int(a):return false
	if r.has("climate"):
		if not r.climate is String or not r.climate in CLIMATES or not r.species in ["human","sylvan"]:return false
	return true

static func neutral(row:Dictionary,i:int):
	if row.species not in ["human","sylvan"]:return
	var n:=posmod(i,8)
	if n>0:
		row.lineage=FORMS[n-1]
		row.species=family(row.lineage)
		row.aspect=posmod(i*5+floori(i/8.),3)
	else:
		row.erase("lineage")
		row.erase("aspect")
		row.species="human"
	row.climate=CLIMATES[posmod(floori(i/8.)+i,4)]
