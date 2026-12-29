extends SceneTree
# Eigene Modellprobe mit verschiedenen Stufen, Serien und Extremen des Sliders.
const Maker=preload("res://models/factory.gd")
const Generator=preload("res://core/generator.gd")
var failures:=0
var count:=0
var samples:=0
var max_sink:=0.
var max_drift:=0.
var anim_total:=0
var max_food:={}
var min_food:={}
func test(b:bool,msg:String)->void:
	if b:return
	failures+=1
	if failures<12:printerr(msg)
func check_clip(m:Node3D,row:Dictionary,c:String)->void:
	var player:AnimationPlayer=m.get_node("AnimationPlayer")
	var anim:=player.get_animation(c)
	var paths:={}
	for j in anim.get_track_count():
		var key:=anim.track_get_path(j)
		test(m.has_node(key) and not paths.has(key),"Pfad "+str(key))
		paths[key]=true
		var first=anim.track_get_key_value(j,0)
		var last=anim.track_get_key_value(j,anim.track_get_key_count(j)-1)
		test(first.is_equal_approx(last),"Schleifengrenze")
	player.play(c)
	var points:={}
	var feet:=[]
	var ref:={}
	for x in m.find_children("Foot*","Node3D",true,false):feet.append(x)
	var legs:=2 if row.rig_id=="biped.v1" else 4
	test(feet.size()==legs,"Fußanzahl")
	var anchor_y:float=.096 if legs==2 else .1
	var stride:float=m.get_meta("stride_m")
	for i in 49:
		var q:=i/48.
		player.seek(q*anim.length,true)
		player.advance(0)
		for foot in feet:
			var p:Vector3=foot.global_transform*Vector3(0,-anchor_y,0)
			test(p.is_finite(),"Koordinaten")
			max_sink=maxf(max_sink,-p.y)
			var key:=str(foot.name)
			var phase:=q
			if key.ends_with("L"):phase+=.5
			if "Rear" in key:phase+=.212
			var ground:=c!="walk" or fposmod(phase,1.)<=.58
			if ground:
				var stable:=p+Vector3.BACK*(stride*q if c=="walk" else 0.)
				if not ref.has(key):ref[key]=stable
				max_drift=maxf(max_drift,stable.distance_to(ref[key]))
			else:ref.erase(key)
			samples+=1
		if c=="graze" and i%2==0:
			var shape:MeshInstance3D=m.get_node("Frame/Body/Neck/Head/Shape")
			var pts:PackedVector3Array=shape.global_transform*shape.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var low:=INF
			for p in pts:low=minf(p.y,low)
			min_food[row.species]=minf(min_food.get(row.species,INF),low)
			if i==24:max_food[row.species]=maxf(max_food.get(row.species,-INF),low)
	anim_total+=1

func _initialize()->void:
	call_deferred("run")
func run()->void:
	var factory:=Maker.new()
	var gen:=Generator.new()
	var people:=gen.generate(16,2026)
	var stamp:Node3D=factory.build_legacy(people[0],false)
	root.add_child(stamp)
	var unchanged:MeshInstance3D=stamp.find_children("*","MeshInstance3D",true,false)[0]
	var before:=unchanged.mesh.surface_get_arrays(0)
	for species in ["human","sylvan","ox","sheep","deer"]:
		var near_min:=1000000
		var near_max:=0
		var far_min:=1000000
		var far_max:=0
		for i in 12:
			var r:Dictionary=people[i].duplicate(true) if species in ["human","sylvan"] else gen.animal(species,i,2026)
			r.species=species
			r.age=[1,10,49,82][i%4] if species in ["human","sylvan"] else [0,5,8,22][i%4]
			r.sex="m" if i%5<3 else "f"
			r.hair_style=i%4
			r.outfit=i%3
			r.height=.85 if i%2==0 else 1.15
			r.body=.80 if i%2==1 else 1.2
			gen.sync_role(r)
			var near_count:=0
			for far in [false,true]:
				var m:=factory.build_legacy(r,far)
				root.add_child(m)
				var p:AnimationPlayer=m.get_node("AnimationPlayer")
				test(p.has_animation("idle") and p.has_animation("walk"),"Grundanimationen")
				test(m.get_meta("rig_id")==r.rig_id,"Profil")
				var n:=0
				for part in m.find_children("*","MeshInstance3D",true,false):
					var a=part.mesh.surface_get_arrays(0)
					n+=a[Mesh.ARRAY_INDEX].size()/3
					var vertices:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
					for val in vertices:test(val.is_finite(),"Punkt")
					for s in a[Mesh.ARRAY_INDEX]:test(s>=0 and s<vertices.size(),"Index")
					for norm in a[Mesh.ARRAY_NORMAL]:test(norm.is_normalized(),"Normale")
					test(part.owner==m,"Besitzverweis")
				test(n==m.get_meta("triangles") and n>0,"Geometrie")
				if not far:
					near_count=n
					near_min=mini(n,near_min)
					near_max=maxi(n,near_max)
				else:
					test(n<near_count*.65,"Fernstufe")
					far_min=mini(n,far_min)
					far_max=maxi(n,far_max)
				for clip in p.get_animation_list():check_clip(m,r,clip)
				test(unchanged.mesh.surface_get_arrays(0)==before and unchanged.global_transform.is_finite(),"Seiteneffekt")
				m.free()
				count+=1
		print(species," · Dreiecke nah ",near_min,"–",near_max," · fern ",far_min,"–",far_max)
	stamp.free()
	test(max_sink<.001 and max_drift<.003,"Stand")
	for n in min_food:test(min_food[n]>-.004 and max_food[n]<.15,"Bodenabstand "+n)
	print("Fressen · kleinster Abstand m ",min_food," · größter Abstand bei Zyklusmitte m ",max_food)
	print("Sohlenbezugspunkte · Einsinken mm ",1000*max_sink," · Standabweichung mm ",1000*max_drift)
	print("Modelle ",count," · abgespielte Clips ",anim_total," · Fußproben ",samples," · Fehler ",failures)
	quit(1 if failures>0 else 0)
