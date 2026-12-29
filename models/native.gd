extends RefCounted
# Build the native representation from the exact authored local transforms and keys.
# One skin and one draw surface per actor. No per-frame mesh rebuilding.
# One off-tree builder per job. Its input root remains the job's property
# through all stages. Nothing is visible before finish() returns.
var actor:Node3D
var frame:Node3D
var nodes:Array[Node3D]=[]
var rig:Skeleton3D
var skin:Skin
var origins:=PackedVector3Array()
var points:=PackedVector3Array()
var normals:=PackedVector3Array()
var colors:=PackedColorArray()
var indices:=PackedInt32Array()
var joints:=PackedInt32Array()
var weights:=PackedFloat32Array()
var mat:Material
var seams:=0
var ranges:={}

func convert(source:Node3D)->Node3D:
	if not source.has_node("Frame") or source.has_node("Rig") or not source.has_meta("motion_v2"):return source
	# Keep this method reusable even if a tool calls it multiple times.
	var job=get_script().new()
	job.begin(source)
	for i in job.nodes.size():job.joint(i)
	return job.finish()

func begin(source:Node3D)->void:
	actor=source
	frame=actor.get_node("Frame")
	rig=Skeleton3D.new()
	rig.name="Rig"
	rig.transform=frame.transform
	actor.add_child(rig)
	rig.owner=actor
	for child in frame.find_children("*","Node3D",true,false):
		if child is MeshInstance3D:continue
		var idx:=rig.get_bone_count()
		rig.add_bone(child.name)
		if child.get_parent()!=frame:rig.set_bone_parent(idx,rig.find_bone(child.get_parent().name))
		rig.set_bone_rest(idx,child.transform)
		nodes.append(child)
	rig.reset_bone_poses()
	skin=Skin.new()
	for i in nodes.size():
		var absolute:=rig.get_bone_global_rest(i)
		skin.add_bind(i,absolute.affine_inverse())
		origins.append(absolute.origin)

func joint(j:int)->void:
	var part:=nodes[j].get_node_or_null("Shape") as MeshInstance3D
	if not part:return
	var mesh:=part.mesh
	if mat==null:mat=mesh.surface_get_material(0)
	var a:=mesh.surface_get_arrays(0)
	var start:=points.size()
	var p:PackedVector3Array=rig.get_bone_global_rest(j)*a[Mesh.ARRAY_VERTEX]
	points.append_array(p)
	normals.append_array(a[Mesh.ARRAY_NORMAL])
	colors.append_array(a[Mesh.ARRAY_COLOR])
	var ii:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	for k in ii.size():ii[k]+=start
	indices.append_array(ii)
	joints.resize(4*points.size())
	weights.resize(4*points.size())
	var name:=String(nodes[j].name)
	ranges[name]=Vector2i(start,points.size())
	var par:=rig.get_bone_parent(j)
	# Two-bone falloff at elbows, knees, upper arms, hips and neck.
	# Boots/hooves, extremities, decorations and face remain firm.
	var radius:=0.
	if name.begins_with("Shin") or name.begins_with("Lower"):radius=.122
	if name.begins_with("Upper") or name.begins_with("Thigh"):radius=.16
	if name=="Neck":radius=.145
	if name=="Chest":radius=.19
	if par<0:radius=0.
	for i in p.size():
		var off:=(start+i)*4
		joints[off]=j
		weights[off]=1.
		if radius>0.:
			var distance:float=p[i].distance_to(origins[j])
			if distance<radius:
				var f:=.43*(1.-smoothstep(.032,radius,distance))
				joints[off+1]=par
				weights[off]=1.-f
				weights[off+1]=f
				if f>.001:seams+=1

func finish()->Node3D:
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=points
	data[Mesh.ARRAY_NORMAL]=normals
	data[Mesh.ARRAY_COLOR]=colors
	data[Mesh.ARRAY_BONES]=joints
	data[Mesh.ARRAY_WEIGHTS]=weights
	data[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	mesh.surface_set_material(0,mat)
	var part:=MeshInstance3D.new()
	part.name="Surface"
	part.mesh=mesh
	part.skin=skin
	part.skeleton=NodePath("..")
	part.custom_aabb=mesh.get_aabb().grow(.87)
	rig.add_child(part)
	part.owner=actor
	var player:=actor.get_node("AnimationPlayer") as AnimationPlayer
	for key in player.get_animation_list():
		var clip:=player.get_animation(key)
		for t in clip.get_track_count():
			var old:=clip.track_get_path(t)
			var joint:=old.get_name(old.get_name_count()-1)
			assert(rig.find_bone(joint)>=0)
			clip.track_set_path(t,NodePath("Rig:"+String(joint)))
	frame.free()
	actor.set_meta("joint_ranges",ranges)
	actor.set_meta("skin_seams",seams)
	actor.set_meta("rig_variant","single_root.v2")
	return actor

# Read-only CPU sampling for bounds and geometric proofs. No impact on playback.
static func matrices(actor:Node3D)->Array[Transform3D]:
	var sk:=actor.get_node("Rig") as Skeleton3D
	var surface:=sk.get_node("Surface") as MeshInstance3D
	sk.force_update_all_bone_transforms()
	var mats:Array[Transform3D]=[]
	for i in sk.get_bone_count():
		mats.append(sk.global_transform*sk.get_bone_global_pose(i)*surface.skin.get_bind_pose(i))
	return mats

static func sample(actor:Node3D,with_normals:bool=false)->Array:
	var surface:=actor.get_node("Rig/Surface") as MeshInstance3D
	var a:=surface.mesh.surface_get_arrays(0)
	var mats:=matrices(actor)
	var ns:Array[Basis]=[]
	if with_normals:
		for m in mats:ns.append(m.basis.inverse().transposed())
	var verts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var no:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
	var joints:PackedInt32Array=a[Mesh.ARRAY_BONES]
	var weights:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
	for i in verts.size():
		var j:=4*i
		var a0:=joints[j]
		var a1:=joints[j+1]
		var w:=weights[j+1]
		var v:=verts[i]
		var pt:=mats[a0]*v
		if w>0.:pt=pt.lerp(mats[a1]*v,w)
		verts[i]=pt
		if with_normals:
			var n:=ns[a0]*no[i]
			if w>0.:n=n.lerp(ns[a1]*no[i],w)
			no[i]=n.normalized()
	a[Mesh.ARRAY_VERTEX]=verts
	a[Mesh.ARRAY_NORMAL]=no
	return a
