extends RefCounted

# Cooperative, main-thread-only. This job keeps ownership of exactly one
# off-tree root. Cancellation is synchronous even during curve generation.
const Factory=preload("res://models/factory.gd")
const Native=preload("res://models/native.gd")
const Gaits=preload("res://motion/gaits.gd")
const Citizen=preload("res://models/citizen.gd")
const Animal=preload("res://models/animal.gd")
enum Stage { BODY, MOTION, TRACK, SURFACES, RESTS, WEIGHTS, BIND }

var draft=Factory.new()
var native=Native.new()
var artist
var gait=Gaits.new()
var stage:=Stage.BODY
var index:=0
var track:=0
var row_index:int
var lod:int
var key:String
var cost_us:=0
var actor:Node3D
var clip_key:String
var hit:=false
var prepared:Dictionary
var samples:Array=[]
var master_clips:Array

func _init(i:int,data:Dictionary,detail:int,cache:Dictionary):
	row_index=i
	lod=detail
	key=str(data.id)+"/"+str(lod)
	prepared=cache
	# Clip curves in this version vary by species, lineage and life stage only.
	# Scale and absolute placement are carried in per-actor metadata.
	clip_key=str(data.species)+"/"+str(data.life_stage)+"/"+str(data.get("lineage",""))
	draft.scheduled=true
	draft.prepare_draw(data,lod==1)
	actor=draft.root
	artist=Citizen.new() if data.species in ["human","sylvan"] else Animal.new()

func cancel():
	draft.curves.clear()
	actor.free()
	actor=null

# No step returns control in the middle of mutating a scene resource.
func advance()->Node3D:
	match stage:
		Stage.BODY:
			var done:bool=artist.step(draft,index)
			index+=1
			if done:
				stage=Stage.MOTION
				index=0
		Stage.MOTION:
			gait.install(draft)
			# install() replaces the provisional walk. Skip the discarded curves.
			hit=prepared.has(clip_key)
			if hit:samples=prepared[clip_key]
			master_clips=draft.clips.values()
			stage=Stage.TRACK
		Stage.TRACK:
			var task:Array=draft.curves[index]
			index+=1
			if master_clips.has(task[0]):
				if not hit:
					var v:=PackedVector3Array()
					v.resize(task[4]+1)
					for j in v.size():v[j]=task[2].call(float(j%task[4])/task[4])
					samples.append(v)
				draft.bake(task[0],task[1],task[2],task[3],task[4],samples[track])
				track+=1
			if index==draft.curves.size():
				draft.curves.clear()
				if not hit:prepared[clip_key]=samples
				stage=Stage.SURFACES
				index=0
		Stage.SURFACES:
			if draft.upload_segment():
				draft.finish_uploaded()
				stage=Stage.RESTS
		Stage.RESTS:
			native.begin(actor)
			stage=Stage.WEIGHTS
		Stage.WEIGHTS:
			native.joint(index)
			index+=1
			if index==native.nodes.size():stage=Stage.BIND
		Stage.BIND:
			return native.finish()
	return null
