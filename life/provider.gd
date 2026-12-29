extends RefCounted
## Pure role-choice interface. No direct stock updates, pathfinding or XP.
## Missing extension, opt-out or failed native dispatch leave one script proposal.
var native_enabled:=false
var native_calls:=0
var fallback_calls:=0
var recoveries:=0
var backend:RefCounted
const OPTIONAL_PATH:="res://life/tree.gd"

func start(parent:Node,rows:Array,requested:bool=false)->bool:
	close()
	native_calls=0
	fallback_calls=0
	recoveries=0
	if not requested or not is_instance_valid(parent) or not parent.is_inside_tree():return false
	if not ClassDB.class_exists("BehaviorTree") or not ResourceLoader.exists(OPTIONAL_PATH):return false
	var driver=load(OPTIONAL_PATH)
	if driver==null or not driver.can_instantiate():return false
	backend=driver.new()
	native_enabled=backend.open(parent,rows)
	if not native_enabled:close()
	return native_enabled

func _fallback(master:String,s:Dictionary)->String:
	if s.get("animal",false):
		return "follow" if s.get("away",false) or not s.get("supplies",false) else "graze"
	if s.get("carrying",false):return "deliver"
	match master:
		"farming":return "harvest" if s.get("supplies",false) else "visit"
		"forestry":return "chop" if s.get("supplies",false) else "visit"
		"processor":return "bake" if s.get("supplies",false) else "visit"
		"hunting":return "track" if s.get("known",false) else "visit"
		"animal_husbandry":return "herd" if s.get("herd_ready",false) else "visit"
	return "visit"

func choose(id:String,master:String,state:Dictionary)->String:
	if native_enabled:
		var action:String=backend.choose(id,master,state)
		if not action.is_empty():
			native_calls+=1
			return action
		recoveries+=1
	fallback_calls+=1
	return _fallback(master,state)

func diagnostics()->Dictionary:
	return backend.diagnostics() if native_enabled else {}

func close()->void:
	if backend!=null:backend.close()
	backend=null
	native_enabled=false
