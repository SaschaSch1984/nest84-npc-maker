extends SceneTree
# Select one example of each input stage and lineage, inspect skin deformation, then free.
const Bridge=preload("res://population/adapter.gd")
const Factory=preload("res://models/factory.gd")
const Skinner=preload("res://models/native.gd")
var bad:=0

func _initialize():
	call_deferred("_test")

func _test():
	var args:=OS.get_cmdline_user_args()
	var bridge:=Bridge.new()
	if not bridge.load_jsonl(args[0] if args else "res://population/sample.jsonl"):
		print(bridge.error)
		quit(2)
		return
	var stages:={}
	var lineages:={}
	var factory:=Factory.new()
	var built:=0
	var clips:=0
	var proxies:=0
	var vertices:=0
	for q in bridge.rows:
		if stages.has(q.source_stage) and lineages.has(q.source_lineage):continue
		stages[q.source_stage]=true
		lineages[q.source_lineage]=true
		if q.fallback:proxies+=1
		var bones:=[]
		for far in [false,true]:
			var model:=factory.build_rig(q,far)
			root.add_child(model)
			var rig:=model.get_node("Rig") as Skeleton3D
			var player:=model.get_node("AnimationPlayer") as AnimationPlayer
			var signature:=[]
			var roots:=0
			for i in rig.get_bone_count():
				signature.append([rig.get_bone_name(i),rig.get_bone_parent(i)])
				if rig.get_bone_parent(i)<0:roots+=1
			if roots!=1 or rig.get_bone_count()<10 or (far and signature!=bones):bad+=1
			bones=signature
			for name in ["idle","walk","run"]:
				if not player.has_animation(name):
					bad+=1
					continue
				player.play(name)
				player.seek(player.current_animation_length*.35,true)
				player.advance(0)
				var result:=Skinner.sample(model)
				var points:PackedVector3Array=result[Mesh.ARRAY_VERTEX]
				if points.is_empty():bad+=1
				for point in points:
					if not point.is_finite():bad+=1
				vertices+=points.size()
				clips+=1
			built+=1
			model.free()
		if stages.size()==bridge.stats().stages.size() and lineages.size()==bridge.stats().distinct_source_lineage:break
	print("Catalogue rows ",bridge.rows.size()," / stages ",stages.size()," / lineage labels ",lineages.size()," / sample records ",int(built/2.)," including proxies ",proxies)
	print("Native near and far scenes ",built," / clip samples ",clips," / skinned vertices sampled ",vertices," / errors ",bad)
	quit(1 if bad>0 else 0)
