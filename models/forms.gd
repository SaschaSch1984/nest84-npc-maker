extends RefCounted

# Ein Netz je bewegtem Segment. Die Maße im Entwurf sind absolute Meter der Ruhepose.
var v:=PackedVector3Array()
var no:=PackedVector3Array()
var c:=PackedColorArray()
var ix:=PackedInt32Array()
var far:bool
var owner_joint:Node3D
var pivot:Vector3
const X=Vector3.RIGHT
const Y=Vector3.UP
const Z=Vector3.BACK

func _init(joint:Node3D,origin:Vector3,simple:bool)->void:
	owner_joint=joint
	pivot=origin
	far=simple

func _seam(n:int)->void:
	var q:=v.size()-2*n
	for j in n:
		var a:=q+j
		var b:=q+(j+1)%n
		ix.append(a)
		ix.append(a+n)
		ix.append(b)
		ix.append(b)
		ix.append(a+n)
		ix.append(b+n)

func _cap(start:int,n:int,up:bool)->void:
	for j in range(1,n-1):
		ix.append(start)
		ix.append(start+j+(1 if up else 0))
		ix.append(start+j+(0 if up else 1))

# Querschnitte von unten nach oben. Höhe, Mitte X/Z, zwei Radien und Farbwert.
func loft(shape:Array,n:int=20)->void:
	if far:n=mini(n,7)
	var first:=v.size()
	for i in shape.size():
		var a:Array=shape[i]
		var lo:Array=shape[maxi(0,i-1)]
		var hi:Array=shape[mini(i+1,shape.size()-1)]
		for j in n:
			var u:=float(j)*TAU/n
			var x:=sin(u)
			var z:=cos(u)
			var tangent:=Vector3(a[3]*z,0,-a[4]*x)
			var step:=Vector3(hi[1]-lo[1]+(hi[3]-lo[3])*x,hi[0]-lo[0],hi[2]-lo[2]+(hi[4]-lo[4])*z)
			v.append(Vector3(a[1]+a[3]*x,a[0],a[2]+a[4]*z)-pivot)
			no.append(tangent.cross(step).normalized())
			c.append(a[5])
		if i>0:_seam(n)
	_cap(first,n,false)
	_cap(v.size()-n,n,true)

func oval(p:Vector3,r:Vector3,col:Color,turn:Vector3=Vector3.ZERO,n:int=12,h:int=7)->void:
	if far:
		n=mini(6,n)
		h=mini(4,h)
	var basis:=Basis.from_euler(turn)
	var first:=v.size()
	for i in h+1:
		var b:float=1.568*(float(i)*2.0/h-1.)
		var sh:Color=col.darkened(.13*(1.-sin(b)))
		for j in n:
			var a:=float(j)*TAU/n
			var axis:=Vector3(cos(b)*sin(a),sin(b),cos(b)*cos(a))
			v.append(p+basis*(r*axis)-pivot)
			no.append((basis*(axis/r)).normalized())
			c.append(sh)
		if i>0:_seam(n)
	_cap(first,n,false)
	_cap(v.size()-n,n,true)

func tube(points:Array,radii:Variant,col:Color,n:int=8,bias:float=1.)->void:
	if far:n=mini(n,5)
	var first:=v.size()
	var forward:=Z
	for i in points.size():
		var p:Vector3=points[i]
		var a:Vector3=points[maxi(i-1,0)]
		var b:Vector3=points[mini(i+1,points.size()-1)]
		var axis:Vector3=(b-a).normalized()
		if absf(axis.dot(forward))>.984:forward=X if absf(axis.x)<.94 else Y
		var right:=axis.cross(forward).normalized()
		forward=right.cross(axis).normalized()
		var r:float=radii[i] if radii is Array else radii
		for j in n:
			var t:=TAU*float(j)/n
			var normal:Vector3=right*sin(t)+forward*cos(t)
			v.append(p+(right*sin(t)+forward*cos(t)*bias)*r-pivot)
			no.append(normal)
			c.append(col)
		if i>0:_seam(n)
	_cap(first,n,false)
	_cap(v.size()-n,n,true)

func finish(mat:Material)->int:
	if v.is_empty():return 0
	var a:=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=v
	a[Mesh.ARRAY_NORMAL]=no
	a[Mesh.ARRAY_COLOR]=c
	a[Mesh.ARRAY_INDEX]=ix
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	mesh.surface_set_material(0,mat)
	var part:=MeshInstance3D.new()
	part.name="Shape"
	part.mesh=mesh
	owner_joint.add_child(part)
	return ix.size()/3
