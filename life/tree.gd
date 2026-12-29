extends RefCounted
## Optional LimboAI adapter. Loaded on request when the provider is available.
## HSM states reflect authoritative host observations, never a separate save.
const MODES:=["Routine","ReturnCargo","Regroup"]
const EVENTS:=[&"normal",&"loaded",&"separated"]
const KEYS:=["animal","away","carrying","known","herd_ready","supplies"]
var _agents:={}
var _container:Node
var _tree:Variant
var _success:int
var _switches:=0
var _updates:=0
var _counts:={}

func _value(v:Variant)->Variant:
	var bb=ClassDB.instantiate("BBVariant")
	bb.set_type(typeof(v))
	bb.set_saved_value(v)
	return bb

func _rule(selector:Variant,predicate:Dictionary,result:String,reason:String)->void:
	var rule=ClassDB.instantiate("BTSequence")
	for key in predicate:
		var test=ClassDB.instantiate("BTCheckVar")
		test.set_variable(key)
		test.set_check_type(ClassDB.class_get_integer_constant("LimboUtility","CHECK_EQUAL"))
		test.set_value(_value(predicate[key]))
		rule.add_child(test)
	for pair in [["result",result],["branch",reason]]:
		var set_value=ClassDB.instantiate("BTSetVar")
		set_value.set_variable(pair[0])
		set_value.set_value(_value(pair[1]))
		rule.add_child(set_value)
	selector.add_child(rule)

func open(parent:Node,rows:Array)->bool:
	for type in ["BehaviorTree","BTSelector","BTCheckVar","BTSequence","BTSetVar","BTInstance","Blackboard","LimboState","LimboHSM","BBVariant"]:
		if not ClassDB.class_exists(type):return false
	if not Engine.has_singleton("LimboUtility"):return false
	_success=3 # Godot 4.8 extension 1.9.0. Confirm the enum before dispatch.
	if Engine.get_singleton("LimboUtility").get_status_name(_success)!="SUCCESS":return false
	if rows.size()>32 or rows.is_empty():return false
	var ids:={}
	for row in rows:
		if not row is Dictionary or not row.get("id") is String or row.id=="" or ids.has(row.id):return false
		ids[row.id]=true
	_container=Node.new()
	_container.name="RoleStudy"
	parent.add_child(_container)
	_tree=ClassDB.instantiate("BehaviorTree")
	var selector=ClassDB.instantiate("BTSelector")
	_rule(selector,{"mode":"Regroup"},"follow","separation")
	_rule(selector,{"mode":"ReturnCargo"},"deliver","loaded")
	_rule(selector,{"animal":true,"supplies":true},"graze","grazing")
	_rule(selector,{"animal":true},"follow","depleted")
	for master in ["farming","forestry","processor"]:
		var jobs={"farming":"harvest","forestry":"chop","processor":"bake"}
		_rule(selector,{"master":master,"supplies":true},jobs[master],master)
		_rule(selector,{"master":master},"visit","unavailable")
	_rule(selector,{"master":"hunting","known":true},"track","trace_known")
	_rule(selector,{"master":"hunting"},"visit","trace_absent")
	_rule(selector,{"master":"animal_husbandry","herd_ready":true},"herd","herd_ready")
	_rule(selector,{"master":"animal_husbandry"},"visit","waiting")
	_rule(selector,{},"visit","other_role")
	_tree.set_root_task(selector)
	for id in ids:
		var owner:=Node.new()
		owner.name="Actor"+str(_agents.size())
		_container.add_child(owner)
		var hsm=ClassDB.instantiate("LimboHSM")
		hsm.set_update_mode(ClassDB.class_get_integer_constant("LimboHSM","MANUAL"))
		var states:=[]
		for mode in MODES:
			var group=ClassDB.instantiate("LimboState")
			group.name=mode
			hsm.add_child(group)
			states.append(group)
		hsm.set_initial_state(states[0])
		for src in states:
			for i in states.size():
				if src!=states[i]:hsm.add_transition(src,states[i],EVENTS[i])
		owner.add_child(hsm)
		hsm.initialize(owner)
		hsm.set_active(true)
		var board=ClassDB.instantiate("Blackboard")
		var task=_tree.instantiate(owner,board,owner,owner)
		_agents[id]={"hsm":hsm,"states":states,"board":board,"task":task}
	return true

func choose(id:String,master:String,s:Dictionary)->String:
	if not _agents.has(id) or not is_instance_valid(_container):return ""
	var agent:Dictionary=_agents[id]
	var hsm=agent.hsm
	if not is_instance_valid(hsm):return ""
	var mode:=0
	if s.get("animal",false):
		if s.get("away",false):mode=2
	elif s.get("carrying",false):mode=1
	if hsm.get_active_state()!=agent.states[mode]:
		hsm.dispatch(EVENTS[mode])
		_switches+=1
	# Each call processes one decision event. No physical time is simulated here.
	hsm.update(0.0)
	var observed=agent.states.find(hsm.get_active_state())
	if observed!=mode:return ""
	var board=agent.board
	board.set_var("mode",MODES[observed])
	board.set_var("master",master)
	for key in KEYS:board.set_var(key,s.get(key,false))
	board.set_var("result","")
	board.set_var("branch","")
	var status:int=agent.task.update(0.0)
	_updates+=1
	var branch:String=board.get_var("branch","")
	if status!=_success or branch.is_empty():return ""
	_counts[branch]=_counts.get(branch,0)+1
	return board.get_var("result","")

func diagnostics()->Dictionary:
	return {"branches":_counts.duplicate(),"updates":_updates,"transitions":_switches}

func close()->void:
	for agent in _agents.values():
		if is_instance_valid(agent.hsm):agent.hsm.set_active(false)
		agent.task=null
	_agents.clear()
	if is_instance_valid(_container):_container.free()
	_container=null
	_tree=null
