extends SceneTree
# Each series changes one selector. Vertex positions, never colours, are compared.
const Factory=preload("res://models/factory.gd")
const Generator=preload("res://core/generator.gd")
var factory:=Factory.new()
var generator:=Generator.new()
var errors:=0
var builds:=0

func expect(ok:bool,msg:String)->void:
	if not ok:
		errors+=1
		printerr(msg)

func fingerprint(row:Dictionary,far:bool,segment:String)->String:
	var actor=factory.build_rig(row,far)
	builds+=1
	var rig:Skeleton3D=actor.get_node("Rig")
	var part:MeshInstance3D=rig.get_node("Surface")
	var a:=part.mesh.surface_get_arrays(0)
	var span:Vector2i=actor.get_meta("joint_ranges")[segment]
	var points:PackedVector3Array=a[Mesh.ARRAY_VERTEX].slice(span.x,span.y)
	var hash_ctx:=HashingContext.new()
	hash_ctx.start(HashingContext.HASH_SHA256)
	hash_ctx.update(points.to_byte_array())
	for p in points:
		expect(p.is_finite(),"Invalid point")
	expect(points.size()>20,"Empty segment")
	expect(rig.get_bone_parent(rig.find_bone("Head"))==rig.find_bone("Chest"),"Neck")
	expect(rig.get_bone_global_rest(rig.find_bone("Head")).origin.is_equal_approx(Vector3(0,1.483,0)),"Head anchor")
	expect(rig.get_bone_global_rest(rig.find_bone("Hip")).origin.is_equal_approx(Vector3(0,.892,0)),"Hip anchor")
	actor.free()
	return hash_ctx.finish().hex_encode()

func _initialize():
	var row:Dictionary=generator.generate(1,84)[0]
	row.age=39
	row.species="human"
	row.face_style=0
	generator.sync_role(row)
	for lod in [false,true]:
		for spec in [["face_style",[0,1,2,3],"Head"],["hair_style",[0,1,2,3],"Head"],["outfit",[0,1,2],"Chest"],["age",[6,14,39,75],"Head"],["species",["human","sylvan"],"Head"],["body",[.8,1.,1.2],"Chest"]]:
			var seen:={}
			for value in spec[1]:
				var copy:=row.duplicate(true)
				copy[spec[0]]=value
				generator.sync_role(copy)
				var h:=fingerprint(copy,lod,spec[2])
				expect(not seen.has(h),"Repeated geometry "+str(spec[0])+" "+str(value))
				seen[h]=true
		var copy:=row.duplicate(true)
		copy.erase("face_style")
		expect(fingerprint(copy,lod,"Head")==fingerprint(copy,lod,"Head"),"Unstable default face")
		var base:=fingerprint(copy,lod,"Head")
		copy.hair="00bff1"
		copy.skin="d09062"
		expect(base==fingerprint(copy,lod,"Head"),"Colour altered form")
	print("Appearance · ",builds," native models, two LOD · 4 faces, 4 hairstyles, 3 outfits, 4 ages, 2 species, 3 body settings · failures ",errors)
	quit(1 if errors>0 else 0)
