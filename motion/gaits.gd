extends RefCounted

# Factories use unscaled pivot coordinates. Distance becomes metres exactly once
# when the resulting model receives its own nonuniform scale.
static func angles(z:float,down:float,a:float,b:float,knee_sign:float,pitch:float=0.)->Vector3:
	var d2:=z*z+down*down
	var knee:=knee_sign*acos(clampf((d2-a*a-b*b)/(2.*a*b),-1.,1.))
	var top:=atan2(-z,down)-atan2(b*sin(knee),a+b*cos(knee))
	return Vector3(top,knee,pitch-top-knee)

# Use a flat sole in stance. At take-off / touchdown, swing velocity matches
# the belt speed. Return x = sagittal position, y = lift and z = toe angle.
static func path(u:float,duty:float,stride:float,lift:float,roll:float)->Vector3:
	if u<=duty:return Vector3(stride*(.5*duty-u),0,0)
	var a:=(u-duty)/(1.-duty)
	var envelope:=sin(PI*a)
	var h:=envelope*envelope
	var z:=stride*(smoothstep(0.,1.,a)+.5*duty-u)
	return Vector3(z,lift*h,roll*h*cos(PI*a))

# Stride is authored in rig space. Dwarves are broad but have shorter
# legs, so Z scaling alone would produce an implausibly long stride.
# Per-form values are [stride ratio, cycle duration ratio, arm swing ratio].
const ADJUSTMENTS={
	"woodelf":Vector3(1.,1.014,.96), "dwarf":Vector3(.774,.907,.86),
	"orc":Vector3(.97,1.036,1.06), "fox":Vector3(.98,.966,.985),
	"cat":Vector3(.966,.951,.936), "dragon":Vector3(.985,1.021,.975),
	"demon":Vector3(1.,1.018,.952)
}

func install(f)->void:
	var species:=str(f.row.species)
	var person:=species in ["human","sylvan"]
	# order R L for bipeds, ForeR ForeL RearR RearL for animals.
	var stride:=1.29
	var duty:=.352
	var period:=.59
	var height:=.168
	var drop:=.064
	var bounce:=.025
	var offsets:=[0.,.5]
	var walk_offsets:=[0.,.5]
	var style:="alternating"
	var names:=["R","L"]
	var walk_stride:=float(f.root.get_meta("base_stride"))
	if not person:
		names=["ForeR","ForeL","RearR","RearL"]
		walk_offsets=[0.,.5,.212,.712]
		match species:
			"ox":
				style="heavy trot"
				offsets=[0.,.5,.5,1.]
				stride=1.16
				duty=.426
				height=.117
				period=.762
				bounce=.014
			"sheep":
				style="light trot"
				offsets=[0.,.5,.46,.96]
				stride=1.085
				duty=.369
				height=.138
				period=.514
				bounce=.022
			"deer":
				style="bound"
				offsets=[0.,.164,.47,.605]
				stride=1.49
				duty=.288
				height=.218
				period=.498
				bounce=.029
				drop=.073
	elif species=="sylvan":
		stride=1.33
		height=.183
		period=.568
	if f.stage=="child":
		period*=.848
		stride*=.926
	elif f.stage=="elder":
		period*=1.143
		stride*=.882
		bounce*=.7
		height*=.84
	var adjust:Vector3=ADJUSTMENTS.get(f.row.get("lineage",""),Vector3.ONE) if person else Vector3.ONE
	stride*=adjust.x
	period*=adjust.y
	walk_stride*=adjust.x
	f.root.set_meta("base_stride",walk_stride)
	# A consistent rest-sole height and limb calibration are required for
	# continuous foot locking when switching between speeds.
	var meta:={"species":species,"style":style,"names":names,"person":person,
		"walk_offset":walk_offsets,"run_offset":offsets,"walk_stride":walk_stride,
		"run_stride":stride,"walk_duty":.58,"run_duty":duty,
		"walk_lift":.073 if person else .084,"run_lift":height,
		"walk_roll":.126 if person else .1,"run_roll":.351 if person else .218,
		"a":.412 if person else .43,"b":.384 if person else .37,
		"sole":.096 if person else .1,"origin":.892 if person else .9,
		"scale_z":float(f.base.scale.z)}
	f.root.set_meta("motion_v2",meta)
	f.root.set_meta("base_run_stride",stride)
	var walk_time:=float(f.clips.walk.length)*adjust.y
	for mode in ["walk","run"]:
		var run:bool=mode=="run"
		var clip:Animation=f.clip(mode,period if run else walk_time)
		var pulse:float=bounce if run else (.008 if person else .005)
		var crouch:float=drop if run else .045
		var cycle_count:float=1. if run and species=="deer" else 2.
		var bob:=func(q):return -crouch-pulse*cos(TAU*cycle_count*(q-(.15 if run else .024)))
		f.animate(clip,"Hip" if person else "Body",func(q):return Vector3.UP*bob.call(q),true,64)
		if person:
			var lean:float=(.19 if run else .054)+(.06 if f.stage=="elder" else .0)
			var twist:float=.155 if run else .088
			f.animate(clip,"Chest",func(q):return Vector3(lean+.019*cos(TAU*q*2.),twist*cos(TAU*q+.18),.028*sin(TAU*q)))
			f.animate(clip,"Head",func(q):return Vector3(-lean*.74+.017*sin(TAU*q*2.),-.78*twist*cos(TAU*q+.26),-.018*sin(TAU*q)))
			for i in 2:
				var side:=1.-i*2.
				var arm:float=(.614 if run else .32)*adjust.z
				var bent:float=.993 if run else .256
				var offset:float=.345 if run else .043
				f.animate(clip,"Upper"+names[i],func(q):return Vector3(offset+side*arm*cos(TAU*q-.193),.077*side,.047*side*cos(TAU*q)))
				f.animate(clip,"Lower"+names[i],func(q):return Vector3(-bent+.159*side*cos(TAU*q+.38),0,0))
		else:
			var pitch:float={"deer":.184,"ox":.114,"sheep":.145}[species] if run else .032
			f.animate(clip,"Neck",func(q):return Vector3(pitch*(.48+cos(TAU*q*cycle_count+.17)),.053*sin(TAU*q),0))
			f.animate(clip,"Head",func(q):return Vector3(-pitch*.65*cos(TAU*q*cycle_count-.29),.076*sin(TAU*q-.4),.02*sin(TAU*q)))
			f.animate(clip,"Tail",func(q):return Vector3(-pitch+.112*sin(TAU*q*2),0.,.269*sin(TAU*q)))
			for i in 2:
				var direction:=i*2.-1.
				f.animate(clip,"Ear"+names[i].right(1),func(q):return Vector3(.126*sin(TAU*q*cycle_count),direction*.064*sin(TAU*q*3),.149*direction*cos(TAU*q)))
		for i in names.size():
			var off:float=meta[mode+"_offset"][i]
			var d:float=meta[mode+"_duty"]
			var distance:float=meta[mode+"_stride"]
			var clearance:float=meta[mode+"_lift"]
			var pitch:float=meta[mode+"_roll"]
			var sample:=func(q):
				var u:=fposmod(q+off,1.)
				var foot:=path(u,d,distance,clearance,pitch)
				return angles(foot.x,meta.a+meta.b+bob.call(q)-foot.y,meta.a,meta.b,-1. if names[i].begins_with("Fore") else 1.,foot.z)
			for j in 3:
				f.animate(clip,["Thigh","Shin","Foot"][j]+names[i],func(q):return Vector3(sample.call(q)[j],0,0),false,96)
