extends RefCounted

# Jede Instanz erhält ihre eigenen Posen, Meshes und Farben.
const Forms = preload("res://models/forms.gd")
const Citizen = preload("res://models/citizen.gd")
const Animal = preload("res://models/animal.gd")
var row:Dictionary
var root:Node3D
var base:Node3D
var parts:Dictionary
var far:bool
var clips:Dictionary
var skin:Color
var hair:Color
var cloth:Color
var accent:Color
var stage:String
var variant:int
var body:float

func add(id:String,parent:String,origin:Vector3)->Forms:
	var pivot:=Node3D.new()
	pivot.name=id
	var host:Node3D=base if parent=="" else parts[parent].owner_joint
	host.add_child(pivot)
	pivot.position=origin if parent=="" else origin-parts[parent].pivot
	var part:=Forms.new(pivot,origin,far)
	parts[id]=part
	return part

func clip(id:String,seconds:float)->Animation:
	var result:=Animation.new()
	result.length=seconds
	result.loop_mode=Animation.LOOP_LINEAR
	clips[id]=result
	return result

# Kurve gibt pro normierter Zyklusphase eine Rotation (XYZ) oder Verschiebung in Metern an.
# Crowd jobs can defer curve evaluation. All captures live only inside one
# off-tree construction. Explicit cancellation releases closures and nodes.
var scheduled:=false
var curves:Array=[]

func animate(anim:Animation,id:String,curve:Callable,is_position:bool=false,n:int=32)->void:
	if scheduled:
		curves.append([anim,id,curve,is_position,n])
		return
	bake(anim,id,curve,is_position,n)

func bake(anim:Animation,id:String,curve:Callable,is_position:bool,n:int,samples:PackedVector3Array=PackedVector3Array())->void:
	var joint:Node3D=parts[id].owner_joint
	var k:=anim.add_track(Animation.TYPE_POSITION_3D if is_position else Animation.TYPE_ROTATION_3D)
	anim.track_set_path(k,root.get_path_to(joint))
	for j in n+1:
		var y:Vector3=samples[j] if not samples.is_empty() else curve.call(float(j%n)/n)
		var time:=anim.length*float(j)/n
		if is_position:anim.position_track_insert_key(k,time,joint.position+y)
		else:anim.rotation_track_insert_key(k,time,Quaternion.from_euler(y))

# Gemeinsames Zweigelenkprofil für Schreitbewegungen. Mittels Fußziel wird die
# Stützphase an die zurückgelegte Strecke gebunden. Die Vorschau läuft am Ort.
func cycle(u:float,down:float,reach:float,l1:float,l2:float,h:float,sign_k:float)->Vector3:
	var z:float
	var lift:=0.
	const GROUND:=.58
	if u<=GROUND:
		z=reach*(1.-2.*u/GROUND)
	else:
		var swing:=(u-GROUND)/(1.-GROUND)
		lift=h*pow(sin(swing*PI),2)
		z=reach*(-1.+2.*smoothstep(0.,1.,swing))
	var dy:=down-lift
	var r:=clampf(sqrt(dy*dy+z*z),absf(l1-l2)+.0001,l1+l2-.000001)
	var knee:=sign_k*acos(clampf((r*r-l1*l1-l2*l2)/(2.*l1*l2),-1.,1.))
	var top:=atan2(-z,dy)-atan2(l2*sin(knee),l1+l2*cos(knee))
	return Vector3(top,knee,-top-knee)

# Optionales, lokales Angebot aus vertrauenswürdigem Projektcode. Keine Pfade im JSON.
var providers:Dictionary={}
func set_provider(rig_id:String,provider:Callable)->void:
	if provider.is_valid():providers[rig_id]=provider
	else:providers.erase(rig_id)

func _compatible(model:Node3D,key:String,simple:bool)->bool:
	for k in ["rig_id","lod","extent_m","center_m","height_m","triangles","stride_m"]:
		if not model.has_meta(k):return false
	if model.get_meta("rig_id")!=key or model.get_meta("lod")!=int(simple):return false
	for k in ["extent_m","center_m"]:
		var x:Variant=model.get_meta(k)
		if not x is Vector3 or not x.is_finite():return false
	var v:Vector3=model.get_meta("extent_m")
	if minf(v.x,minf(v.y,v.z))<=0.:return false
	for k in ["height_m","triangles","stride_m"]:
		var x:Variant=model.get_meta(k)
		if not (x is int or x is float) or not is_finite(float(x)) or x<=0:return false
	var p:=model.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if not p:return false
	for clip in (["idle","walk"] if key=="biped.v1" else ["idle","walk","graze"]):
		if not p.has_animation(clip) or p.get_animation(clip).length<=0:return false
	return true

func build(data:Dictionary,simple:bool=false)->Node3D:
	var key:=str(data.get("rig_id",""))
	var method:Callable=providers.get(key,Callable())
	if method.is_valid():
		var result:Variant=method.call(data.duplicate(true),simple)
		if result is Node and not result.get_parent():
			if result is Node3D and _compatible(result,key,simple):return result
			result.free()
	return _generate(data,simple)

func build_rig(data:Dictionary,simple:bool=false)->Node3D:
	return preload("res://models/native.gd").new().convert(build(data,simple))

func build_legacy(data:Dictionary,simple:bool=false)->Node3D:
	return _generate(data,simple,false)

func _generate(data:Dictionary,simple:bool=false,movement:bool=true)->Node3D:
	prepare_draw(data,simple)
	if data.species in ["human","sylvan"]:Citizen.new().draw(self)
	else:Animal.new().draw(self)
	if movement:
		preload("res://motion/gaits.gd").new().install(self)
	return finish_draw()

func prepare_draw(data:Dictionary,simple:bool)->void:
	# row ist bei Übergabe bereits vom Generator validiert.
	row=data
	far=simple
	parts={}
	clips={}
	root=Node3D.new()
	root.name="Model"
	base=Node3D.new()
	base.name="Frame"
	root.add_child(base)
	skin=Color.from_string(str(data.skin),Color("bb8557"))
	hair=Color.from_string(str(data.hair),Color("5a3824"))
	cloth=Color.from_string(str(data.cloth),Color("326e72"))
	accent=Color.from_string(str(data.accent),Color("e9ab65"))
	stage=data.life_stage
	body=clampf(data.body,.8,1.2)
	var height:=clampf(data.height,.85,1.15)
	variant=absi(str(data.id).hash())
	var human:bool=data.species in ["human","sylvan"]
	if stage=="child":height*=.721 if human else .67
	if stage=="elder":height*=.965
	base.scale=Vector3(body,1.,sqrt(body))*height

# Surface uploads stay on the main thread. The group builder can yield after
# each segment. Only the direct workshop path drains this queue immediately.
var uploads:Array=[]
var upload_index:=0
var triangles:=0
var bounds:=AABB()
var mat:StandardMaterial3D

func upload_segment()->bool:
	if uploads.is_empty():
		mat=StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo=true
		mat.vertex_color_is_srgb=true
		mat.roughness=.765
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		uploads=parts.values()
		triangles=0
		upload_index=0
		bounds=AABB()
	if upload_index<uploads.size():
		var part=uploads[upload_index]
		upload_index+=1
		var count:int=part.finish(mat)
		if count:
			var m:MeshInstance3D=part.owner_joint.get_node("Shape")
			var box:AABB=Transform3D(Basis.IDENTITY,part.pivot)*m.get_aabb()
			bounds=box if triangles==0 else bounds.merge(box)
			triangles+=count
	return upload_index==uploads.size()

func finish_draw()->Node3D:
	while not upload_segment():pass
	return finish_uploaded()

func finish_uploaded()->Node3D:
	assert(upload_index==uploads.size() and triangles>0)
	uploads.clear()
	mat=null
	var rig_id:="biped.v1" if row.species in ["human","sylvan"] else str(row.species)+".v1"
	var player:=AnimationPlayer.new()
	player.name="AnimationPlayer"
	var lib:=AnimationLibrary.new()
	for id in clips:lib.add_animation(id,clips[id])
	player.add_animation_library("",lib)
	root.add_child(player)
	root.set_meta("rig_id",rig_id)
	root.set_meta("lod",1 if far else 0)
	root.set_meta("extent_m",bounds.size*base.scale)
	root.set_meta("height_m",bounds.end.y*base.scale.y)
	root.set_meta("center_m",bounds.get_center()*base.scale)
	root.set_meta("triangles",triangles)
	root.set_meta("stride_m",float(root.get_meta("base_stride",0.))*base.scale.z)
	root.remove_meta("base_stride")
	if root.has_meta("base_run_stride"):
		root.set_meta("run_stride_m",float(root.get_meta("base_run_stride"))*base.scale.z)
		root.remove_meta("base_run_stride")
	# Volle Eigentümerschaft für direkten PackedScene-Export im Editor.
	for part in root.find_children("*","",true,false):part.owner=root
	var result:=root
	parts={}
	clips={}
	root=null
	base=null
	row={}
	return result
