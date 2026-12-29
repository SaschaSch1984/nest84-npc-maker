extends SceneTree
# Compare the first contact, not just an occupied/free answer.
const A=preload("res://parity06/reference05.gd")
const B=preload("res://life/traffic.gd")
var old=A.new()
var now=B.new()
var rng=RandomNumberGenerator.new()
var calls=0
var hits=0
var misses=0
var mismatches=0

func trial(path:PackedVector2Array,obstacles:Array,offset:int=0):
	old.tracks.clear()
	now.tracks.clear()
	for k in obstacles.size():
		var j=[10,13,6][k]
		var line=obstacles[k]
		old.tracks[j]={"start":0,"path":line}
		now.tracks[j]={"start":0,"path":line,"stride":B._stride(line)}
	for wait in [0,2,6,9,24]:
		var expected=old._interference(0,path,offset,wait)
		var actual=now._interference(0,path,offset,wait)
		calls+=1
		if expected!=actual:
			if mismatches<4:printerr("First-hit mismatch ",calls," ",expected," ",actual)
			mismatches+=1
		if expected.is_empty():misses+=1
		else:hits+=1

func line(n:int)->PackedVector2Array:
	var pts=PackedVector2Array()
	var p=Vector2(rng.randf_range(-6.,6.),rng.randf_range(-4.,4.))
	var velocity=Vector2.ZERO
	for j in n:
		if j%11==0:velocity=Vector2.from_angle(rng.randf_range(0,TAU))*rng.randf_range(0.,.39)
		if j%17==0:velocity=Vector2.ZERO
		if j%29==0 and j!=0:velocity=Vector2.from_angle(rng.randf_range(0,TAU))*.85
		p+=velocity
		p.x=clampf(p.x,-7.2,7.2)
		p.y=clampf(p.y,-4.,5.2)
		pts.append(p)
	return pts

func _initialize():
	rng.seed=6054950
	# Tangencies, strict crossing between buckets, stopped and unequal tails.
	for delta in [-.1,-.00015,-.000001,0.,.000001,.00015,.1]:
		var r=A.R[0]+A.R[10]+A.PAD+delta
		var cross=PackedVector2Array([Vector2(-3,r),Vector2(3,r)])
		var mid=PackedVector2Array([Vector2.ZERO,Vector2.ZERO])
		trial(mid,[cross])
		trial(cross,[mid])
		trial(PackedVector2Array([Vector2.ZERO]),[cross])
		trial(mid,[PackedVector2Array([Vector2(r,0.),Vector2(r,0.)])])
		trial(mid,[cross,mid,mid])
	# Bodies start far apart. An individual segment can move further than a
	# normal step. The bound is derived from the data, not a hard-coded speed.
	for i in 1800:
		var long_path=line(1+rng.randi_range(0,130))
		var others=[]
		for j in 1+i%3:others.append(line(1+rng.randi_range(1,150)))
		trial(long_path,others,(i%7)*6)
	print("SWEEP ",JSON.stringify({"trials":calls,"first_hits":hits,"clear":misses,"mismatches":mismatches,"seed":6054950}))
	quit(int(mismatches>0 or hits<100 or misses<100))
