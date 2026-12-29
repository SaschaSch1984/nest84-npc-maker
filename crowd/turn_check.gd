extends SceneTree
const Turn=preload("res://crowd/turn.gd")
func _initialize():call_deferred("run")
func run():
	var gen=preload("res://core/generator.gd").new()
	var fac=preload("res://models/factory.gd").new()
	var max_slip:=0.
	var floor_error:=0.
	var samples:=0
	var max_delta:=0.
	for kind in ["human","sylvan","ox","sheep","deer"]:
		var person:bool=kind in ["human","sylvan"]
		for far in [false,true]:
			var r:Dictionary=gen.generate(1,84)[0] if person else gen.animal(kind,0,84)
			r.body=1.2 if far else .8
			r.species=kind
			gen.sync_role(r)
			var body:Node3D=fac.build_rig(r,far)
			root.add_child(body)
			var driver=preload("res://motion/controller.gd").new()
			driver.bind(body)
			var sk:Skeleton3D=driver.rig
			var prev:={}
			var fixed:={}
			var duration:=2.46 if person else 3.92
			for i in range(-1,ceili(60*duration)+2):
				var u:=clampf(i/(60.*duration),0.,1.)
				driver.step(1./60.)
				body.rotation.y=Turn.yaw(u)
				if u>0 and u<1:Turn.pose(driver,u)
				for k in driver.meta.names.size():
					var p:=Turn.placement(u,k,person)
					var foot:int=driver._legs[k][2]
					var sole:Vector3=sk.global_transform*sk.get_bone_global_pose(foot)*Vector3(0,-driver.meta.sole,0)
					if prev.has(k):max_delta=maxf(max_delta,sole.distance_to(prev[k]))
					prev[k]=sole
					if p.y<.00000001:
						if not fixed.has(k):fixed[k]=sole
						max_slip=maxf(max_slip,sole.distance_to(fixed[k]))
						floor_error=maxf(floor_error,absf(sole.y))
						samples+=1
					else:fixed.erase(k)
			body.free()
	print("Five species, two detail levels · planted samples ",samples," · peak anchor drift mm ",max_slip*1000," · floor error mm ",floor_error*1000," · largest foot travel per 60 Hz tick mm ",max_delta*1000)
	quit(0 if max_slip<.0005 and floor_error<.0005 and max_delta<.08 else 1)
