extends RefCounted
## Hand-authored shapes in metres. Only the four resulting surfaces live in the scene.
const X=Vector3.RIGHT
const Y=Vector3.UP
const Z=Vector3.BACK
const DARK=Color("4b3127")
const OAK=Color("875536")
const HONEY=Color("b67c47")
const GOLD=Color("e9ab4e")
const CREAM=Color("ffe3ae")
const SLATE=Color("3c5665")
const STONE=Color("938475")
const IRON=Color("45464a")
const INK=Color("263942")
const BRICK=Color("ad4630")
const LEAF=Color("57884b")
const PINE=Color("285542")

var rng:=RandomNumberGenerator.new()
var pts:=PackedVector3Array()
var idx:=PackedInt32Array()
var normals:=PackedVector3Array()
var colors:=PackedColorArray()
var mat:=StandardMaterial3D.new()

func batch(root:Node3D,label:String):
	var a:=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=pts
	a[Mesh.ARRAY_COLOR]=colors
	a[Mesh.ARRAY_NORMAL]=normals
	a[Mesh.ARRAY_INDEX]=idx
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	mesh.surface_set_material(0,mat)
	var view:=MeshInstance3D.new()
	view.name=label
	view.mesh=mesh
	root.add_child(view)
	pts.clear()
	normals.clear()
	colors.clear()
	idx.clear()

func push(p:Vector3,n:Vector3,c:Color):
	pts.append(p)
	normals.append(n)
	colors.append(c)

func face(i:int,j:int,k:int):
	idx.append(i)
	idx.append(j)
	idx.append(k)

func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,col:Color):
	var i:=pts.size()
	var n:=(b-a).cross(c-a).normalized()
	var shade:=col.darkened(.11)
	push(a,n,shade)
	push(b,n,shade)
	push(c,n,col)
	push(d,n,col)
	face(i,i+2,i+1)
	face(i,i+3,i+2)

func block(p:Vector3,w:float,h:float,d:float,col:Color,b:=Basis.IDENTITY):
	var l:=b.x*w*.5
	var u:=b.y*h*.5
	var f:=b.z*d*.5
	quad(p-l-u+f,p+l-u+f,p+l+u+f,p-l+u+f,col)
	quad(p+l-u-f,p-l-u-f,p-l+u-f,p+l+u-f,col)
	quad(p-l-u-f,p-l-u+f,p-l+u+f,p-l+u-f,col)
	quad(p+l-u+f,p+l-u-f,p+l+u-f,p+l+u+f,col)
	quad(p-l+u+f,p+l+u+f,p+l+u-f,p-l+u-f,col)
	quad(p-l-u-f,p+l-u-f,p+l-u+f,p-l-u+f,col)

func beam(a:Vector3,b:Vector3,w:float,d:float,col:Color):
	var u:=(b-a).normalized()
	var l:=u.cross(X if absf(u.z)>.94 else Z).normalized()
	block((a+b)*.5,w,a.distance_to(b),d,col,Basis(l,u,l.cross(u)))

func rod(a:Vector3,b:Vector3,r:float,c:Color,taper:=1.,n:=8):
	var u:=(b-a).normalized()
	var l:=u.cross(X if absf(u.z)>.94 else Z).normalized()
	var f:=l.cross(u)
	var i:=pts.size()
	for j in n:
		var t:=TAU*j/n
		var m:=l*sin(t)+f*cos(t)
		push(a+m*r,m,c.darkened(.16))
		push(b+m*r*taper,m,c)
		var k:=i+j*2
		var h:=i+((j+1)%n)*2
		face(k,k+1,h)
		face(h,k+1,h+1)
	for j in range(1,n-1):
		face(i,i+j*2,i+j*2+2)
		face(i+1,i+j*2+3,i+j*2+1)

func bud(p:Vector3,r:Vector3,col:Color,n:=6):
	var i:=pts.size()
	push(p-Y*r.y, -Y,col.darkened(.28))
	for k in 2:
		for j in n:
			var a:=(j+k*.46)*TAU/n
			var normal:=Vector3(.874*sin(a),k*.86-.43,.874*cos(a))
			push(p+normal*r,(normal/r).normalized(),col.lightened(.11*k).darkened(.14*(1-k)+rng.randf()*.04))
	push(p+Y*r.y,Y,col.lightened(.12))
	for j in n:
		var a:=i+j+1
		var b:=i+1+(j+1)%n
		face(i,a,b)
		face(a,a+n,b)
		face(b,a+n,b+n)
		face(i+1+n*2,b+n,a+n)

func meadow():
	var broad:=Color("718847")
	var w:=104
	var h:=72
	for j in h+1:
		for i in w+1:
			var z:=j*.25-10.
			var x:=i*.25-13.
			var n:=sin(.64*x+cos(z*2.))*.11+.103*sin(2.4*z)+.045*sin(x*5.+z*2.)
			var track:=minf(absf(z+n),minf(absf(z+3.68+n),absf(z-4.1-.22*cos(x*.85)-n)))
			if z>1. and absf(x)<5.4:track+=.25
			track=minf(track,absf(absf(x+n)-6.1))
			track=minf(track,absf(x-.82*sin(z*1.35)-n)+.17)
			track=minf(track,sqrt((x/1.94)**2+((z+.92)/1.62)**2)-.33)
			var trail:=1.-smoothstep(.26,.96,track+n*.42)
			var field:=smoothstep(8.,8.18,-x)*(1.-smoothstep(2.65,2.95,absf(z+.55)))
			var col:=Color("738f44").lerp(Color("acc64b"),.44+.2*sin(x*1.4+z*.91)+.1*cos(2.1*z)+n)
			col=col.lerp(Color("d4a970").lerp(Color("ecd395"),.35+.75*n),trail)
			col=col.lerp(Color("704333"),field)
			col=col.darkened(.42*smoothstep(3.8,5.,-z)+.18*smoothstep(8.,10.,absf(x)))
			col=col.darkened(.47*(1.-smoothstep(.43,1.18,Vector2(x,z+1.05).length())))
			var edge:=maxf(smoothstep(11.,13.,absf(x)),smoothstep(7.,9.,absf(z+1.)))
			push(Vector3(x,-.006,z),Y,col.darkened(.073*rng.randf()).lerp(broad,edge))
			if i and j:
				var k:=pts.size()-1
				face(k-w-2,k-w-1,k)
				face(k-w-2,k,k-1)
	# Four wide apron quads carry the ground to the horizon.
	for rect in [[-80.,80.,-80.,-10.],[-80.,80.,8.,80.],[-80.,-13.,-10.,8.],[13.,80.,-10.,8.]]:
		quad(Vector3(rect[0],-.006,rect[3]),Vector3(rect[1],-.006,rect[3]),Vector3(rect[1],-.006,rect[2]),Vector3(rect[0],-.006,rect[2]),broad)
	for i in 300:
		var x:=rng.randf_range(-8.,8.)
		var z:=rng.randf_range(-4.5,5.6)
		var stone:=absf(z)<.5 or absf(absf(x)-6.)<.6 or absf(z+3.6)<.47
		var off:=Vector3(x,-.004,z)
		var u:=X*rng.randf_range(.017,.068)
		var g:=Z*rng.randf_range(.006,.032)
		quad(off-u+g,off+u+g*.8,off+u*.85-g,off-u*.24-g,Color("c0935e") if stone else Color("94a94b"))

	# Flat scatter keeps all soles on the same plane. Short stones guide
	# the eye from the compacted road to each front door.
	for door in [-6,0,6]:
		for i in 4:
			for j in 3:
				var p:=Vector3(door+(j-1)*.434+.051*(i%2),-.002,-4.58+i*.245)
				var u:=X*rng.randf_range(.178,.202)
				var g:=Z*rng.randf_range(.093,.112)
				quad(p-u+g,p+u+g*.8,p+u*.85-g,p-u*.94-g,Color("d4b389").lightened(rng.randf()*.18))
	for z:float in [-1.84,1.93,2.77]:
		for x:float in [-4.7,-2.87,2.78,4.41]:
			for i in 13:
				var p:=Vector3(x+rng.randf_range(-.675,.675),-.002,z+rng.randf_range(-.5,.5))
				var u:=X*.074
				var g:=Z*.04
				quad(p-u+g,p+u+g*.8,p+u*.85-g,p-u*.94-g,Color("749333"))
				if i%2==0:
					quad(p+Y*.001-u*.31+g,p+Y*.001+u*.21+g,p+Y*.001+u*.33-g,p+Y*.001-u*.18-g,CREAM if i%4==0 else GOLD)

func blossom(p:Vector3,c:Color):
	bud(p,Vector3(.055,.058,.052),c,5)
	bud(p+Z*.038+Y*.018,Vector3.ONE*.022,GOLD,4)

func casement(p:Vector3,shutters:Color,planter:=false):
	block(p,.86,1.06,.105,DARK)
	block(p+Z*.07,.734,.923,.062,Color("475260"))
	for d:float in [-1,1]:
		var f:=p+X*(.176*d)+Z*.113
		for i:float in [-1,1]:
			var q:=f+Y*.223*i
			block(q,.304,.395,.028,Color("f7c77f") if i<0 else Color("93b3b0"))
			beam(q-X*.117-Y*.185+Z*.025,q+X*.117+Y*.185+Z*.025,.018,.02,CREAM)
		block(p+X*.574*d,.25,.934,.09,shutters)
		for y in [-.29,.29]:block(p+X*.574*d+Y*y+Z*.052,.245,.053,.04,OAK)
	block(p-Y*.551+Z*.044,1.02,.087,.24,HONEY)
	block(p+Y*.56,.99,.1,.195,OAK)
	if planter:
		block(p-Y*.58+Z*.166,.93,.21,.206,OAK)
		for j in 7:
			var f:=p-X*.4+X*j*.134-Y*.446+Z*.18
			bud(f,Vector3(.124,.1,.12),Color("38723d"),5)
			blossom(f+Y*.091+Z*.039,Color("eb6653") if j%2==0 else CREAM)

func gable(p:Vector3,w:float,rise:float,depth:float,col:Color):
	for d:float in [-1.,1.]:
		var z:=Z*depth*.5*d
		var i:=pts.size()
		push(p-X*w*.5+z,Z*d,col.darkened(.11))
		push(p+X*w*.5+z,Z*d,col.darkened(.11))
		push(p+Y*rise+z,Z*d,col)
		if d>0:face(i,i+2,i+1)
		else:face(i,i+1,i+2)

func roof(p:Vector3,w:float,rise:float,depth:float,col:Color,tiles:bool):
	var rows:=9 if tiles else 4
	var edge:=sqrt(rise*rise+w*w*.25)
	for d:float in [-1.,1.]:
		var a:=p+Y*rise
		var b:=p+X*d*w*.5
		var tilt:=Basis(Z,-d*atan2(rise,w*.5))
		block((a+b)*.5,edge,.158,depth,col.darkened(.3),tilt)
		for j in rows:
			var slope:=a.lerp(b,(j+.53)/rows)+tilt.y*.106
			block(slope,edge/rows*1.045,.073,depth+.025,col.lightened(.046*(j%3)),tilt*Basis(Z,.069*d))
			if tiles:
				for k in floori(depth/.58):
					var z:=depth*.5-.33-(k+.38*(j%2))*.58
					block(slope+tilt.y*.032+Z*z,edge/rows*.94,.032,.529,col.lightened(rng.randf()*.088).darkened(rng.randf()*.12),tilt*Basis(Z,.069*d))
		for s:float in [-1.,1.]:
			var fascia:=Z*s*(depth*.5+.066)
			beam(a+fascia+Y*.059,b+fascia-Y*.009,.218,.153,DARK)
			beam(a+fascia+Y*.095+Z*.084*s,b+fascia+Y*.027+Z*.084*s,.055,.035,HONEY)
		block(b, .162,.218,depth+.22,OAK)
	rod(p+Y*(rise+.116)-Z*depth*.52,p+Y*(rise+.116)+Z*depth*.52,.112,col.darkened(.09))

func lantern(p:Vector3):
	block(p,.19,.075,.36,IRON)
	rod(p+Z*.125,p+Z*.125-Y*.144,.018,IRON)
	var f:=p+Z*.125-Y*.29
	block(f,.17,.265,.17,Color("ffd174"))
	for i:float in [-1,1]:
		block(f+Y*.131*i,.213,.057,.214,IRON)
		block(f+X*.081*i+Z*.082,.026,.26,.026,IRON)

func entrance(p:Vector3,col:Color):
	block(p+Y*1.033,1.21,2.066,.14,DARK)
	for i in 6:
		block(p+Y*.885+Z*.096+X*(i-2.5)*.167,.16,1.77,.079,col.lightened(i%2*.063))
	block(p+Y*1.884+Z*.095,.996,.188,.053,GOLD)
	for i:float in [-1,0,1]:
		block(p+Y*1.884+Z*.132+X*.253*i,.029,.212,.04,OAK)
	block(p+Y*2.09,1.35,.122,.235,OAK)
	for y in [.29,1.391]:block(p+Y*y+Z*.143-X*.339,.335,.072,.036,IRON)
	rod(p+X*.331+Y*.93+Z*.127,p+X*.331+Y*.93+Z*.192,.051,GOLD)
	lantern(p+X*.825+Y*1.84+Z*.08)


func house(x:float,kind:int):
	var w:float=[4.56,4.66,4.8][kind]
	var h:float=[3.04,3.55,3.18][kind]
	var rise:float=[1.56,1.96,1.74][kind]
	var col:Color=[Color("f0c485"),Color("eeddb5"),Color("b26939")][kind]
	var tiles:Color=[BRICK,Color("3b6378"),Color("427668")][kind]
	var paint:Color=[Color("347268"),Color("a5462f"),Color("663c2d")][kind]
	var p:=Vector3(x,0,-5.015)
	var span:=w*.5
	var mid:=p-Z*1.98
	block(mid+Y*h*.5,w,h,3.96,col)
	gable(mid+Y*h,w,rise,3.96,col)
	roof(mid+Y*(h-.059),w+.64,rise+.155,4.68,tiles,true)
	block(mid+Y*.172,w+.058,.344,4.026,STONE)
	for j in 10:
		block(p-X*span+X*(j+.5)*w/10.+Y*.192+Z*.041,w/10.-.012,.27,.12,STONE.lightened(rng.randf()*.3))
	for y in [.395,2.411,h]:
		block(mid+Y*y,w+.177,.136,4.1,DARK)
	for side:float in [-1,1]:
		var corner:=p+X*(span-.047)*side
		for frac in [1.,.4]:
			var q:=p.lerp(corner,frac)
			block(q+Y*h*.5,.16,h,.172,DARK)
			block(q+Y*.318,.244,.63,.24,STONE.lightened(.23))
			beam(q+Y*(h-.521)+Z*.09,q+Y*h-X*(.469*side)+Z*.09,.109,.106,OAK)
		block(corner-Z*3.94+Y*h*.5,.181,h,.17,DARK)
		block(corner-Z*2.+Y*h*.5,.16,h,.169,DARK)
		for j in 2:
			var pane:=corner-Z*(1.+j*2.)+Y*1.46+X*.089*side
			block(pane,.09,1.05,.936,DARK)
			block(pane+X*.061*side,.064,.925,.811,Color("afc4b8"))
			block(pane+X*.105*side,.033,.95,.05,DARK)
			block(pane+X*.1*side,.035,.057,.831,DARK)
		beam(p+Z*.046+Y*h+X*(span-.06)*side,p+Z*.046+Y*(h+rise),.129,.149,OAK)
		beam(p+Z*.083+Y*h+X*(span*.65)*side,p+Z*.083+Y*(h+rise*.55)+X*(span*.28)*side,.11,.14,DARK)
	if kind<2:
		entrance(p,paint)
		for side:float in [-1,1]:
			casement(p+X*span*.665*side+Y*1.473,paint,kind==0)
		if kind==0:
			casement(p+Y*3.441+Z*.083,paint,true)
			block(mid+X*1.455+Y*3.833,.543,2.44,.54,STONE)
			block(mid+X*1.455+Y*5.002,.668,.17,.68,BRICK)
			block(mid+X*1.455+Y*5.096,.381,.054,.4,INK)
		else:
			var badge:=p+Y*3.185+Z*.127
			block(badge,1.376,.915,.163,DARK)
			for side:float in [-1,1]:
				var b:=badge+X*.255*side+Z*.116
				var tilt:=Basis(Z,.192*side)
				block(b-Y*.022,.535,.489,.071,GOLD,tilt)
				block(b+Z*.04,.49,.466,.044,CREAM,tilt)
				for k in [-1,0,1]:block(b+Y*.108*k+Z*.083,.33,.018,.02,OAK,tilt)
			block(badge+Y*1.158,.144,1.496,.125,DARK)
			var bell:=mid+Y*5.673+Z*.689
			block(bell-Y*.265,1.321,.14,1.297,DARK)
			for i:float in [-1,1]:
				for j in [-1,1]:
					block(bell+X*.46*i+Z*.46*j+Y*.227,.107,1.035,.112,HONEY)
			rod(bell+Y*.095,bell+Y*.591,.275,GOLD,.527)
			rod(bell+Y*.065,bell+Y*.171,.306,GOLD,.872)
			rod(bell+Y*.59,bell+Y*.73,.047,IRON)
			bud(bell+Y*.024,Vector3.ONE*.065,DARK)
			roof(bell+Y*.724,1.51,.611,1.51,SLATE,false)
			rod(bell+Y*1.3,bell+Y*2.332,.029,IRON)
			quad(bell+Y*1.835,bell+Y*1.833+X*.687,bell+Y*2.094+X*.975,bell+Y*2.275,BRICK)
			bud(bell+Y*2.337,Vector3.ONE*.059,GOLD)
	else:
		block(p+Y*1.21,2.135,2.42,.254,DARK)
		for i in 12:
			block(p+Y*1.143+X*(i-5.5)*.164+Z*.176,.153,2.29,.085,paint.lightened((i%3)*.053))
		for s:float in [-1.,1.]:
			var pad:=p+X*.49*s+Z*.232
			for i in [-.435,.435]:block(pad+X*i+Y*1.12,.068,2.23,.083,HONEY)
			for j in [.105,2.188]:block(pad+Y*j,.879,.089,.08,HONEY)
			beam(pad+X*.387+Y*.173,pad-X*.387+Y*2.122,.094,.072,HONEY)
			beam(pad-X*.387+Y*.173,pad+X*.387+Y*2.122,.094,.072,HONEY)
			lantern(p+X*1.318*s+Y*2.19+Z*.118)
		block(p+Y*3.736,1.073,.933,.142,DARK)
		for k in 6:block(p+Y*(3.401+k*.13)+Z*.106,.94,.085,.076,HONEY,Basis(X,-.295))
		for k in 9:
			var a:=p+X*(k-4)*.43+Y*2.57
			var b:=a-Y*.207+Z*.493
			var stripe:=CREAM if k%2==0 else BRICK
			beam(a,b,.439,.085,stripe)
			block(b-Y*.066,.43,.191,.064,stripe)
			bud(b-Y*.137,Vector3(.228,.091,.044),stripe)

func well():
	var p:=Vector3(0,0,-1.05)
	for h in 4:
		for j in 12:
			var a:=TAU*(j+h*.5)/12.
			var rot:=Basis(Y,a)
			block(p+Y*(.083+h*.17)+rot.z*.429,.213,.16,.147 if h<3 else .18,STONE.lightened(.063*(j%3)+.24*float(h==3)),rot)
	rod(p+Y*.495,p+Y*.511,.369,Color("317290"),1.,18)
	for s:float in [-1,1]:
		var b:=p+X*s*.435
		block(b+Y*1.164,.106,1.65,.118,DARK)
		for y in [.814,1.34,1.791]:block(b+Y*y,.142,.054,.151,HONEY)
	rod(p+Y*1.521-X*.508,p+Y*1.521+X*.508,.063,HONEY)
	for n in 6:rod(p+Y*1.521-X*.112+X*n*.032,p+Y*1.521-X*.086+X*n*.032,.084,CREAM)
	rod(p+Y*1.531+Z*.072,p+Y*.995+Z*.072,.016,CREAM)
	rod(p+Y*.755+Z*.072,p+Y*1.021+Z*.072,.093,OAK,1.3)
	for j in 2:rod(p+Y*(.783+j*.18)+Z*.072,p+Y*(.814+j*.18)+Z*.072,.108+j*.017,IRON)
	# Low shingled cap, kept inside the 55 cm protected radius.
	rod(p+Y*1.911,p+Y*2.331,.537,Color("338071"),.116,12)
	rod(p+Y*1.863,p+Y*1.931,.54,OAK,1.,12)
	bud(p+Y*2.327,Vector3.ONE*.071,GOLD)

func fence(a:Vector3,b:Vector3,n:int):
	for i in n+1:
		var p:=a.lerp(b,float(i)/n)
		block(p+Y*.362,.13,.772,.129,OAK)
		block(p+Y*.752,.152,.069,.151,HONEY)
		rod(p+Y*.781,p+Y*.893,.103,HONEY,.25,4)
	for h in [.244,.578]:beam(a+Y*h,b+Y*h,.119,.074,HONEY)

func tree(p:Vector3,h:float,shade:Color):
	var base:=p+Y*h*.66
	rod(p,base,.061*h,DARK,.58)
	bud(base+Y*h*.125,Vector3(.305,.264,.295)*h,shade.lightened(.08),8)
	for i in 7:
		var a:=.8976*i
		var b:=base+Vector3(sin(a)*.256,rng.randf_range(-.077,.106),cos(a)*.232)*h
		rod(base-Y*h*.324,b,.035*h,OAK,.381,6)
		bud(b,Vector3(.204,.216,.213)*h,shade.darkened(rng.randf()*.19),7)
		bud(b+Y*h*.129,Vector3(.162,.16,.166)*h,shade.lightened(rng.randf()*.156),6)
	for i in 5:
		var a:=TAU*i/5.
		bud(p+Vector3(sin(a)*.251,.194,cos(a)*.281),Vector3(.38,.34,.29),shade.darkened(.24))


func barrel(p:Vector3):
	rod(p,p+Y*.421,.271,OAK,1.19,12)
	rod(p+Y*.421,p+Y*.836,.322,HONEY,.842,12)
	for k in 4:
		var y:=.129+k*.195
		var r:=.324-absf(.42-y)*.12+.011
		rod(p+Y*y,p+Y*(y+.047),r,IRON,1.,12)

func farm():
	for i in 12:
		for j in 19:
			var p:=Vector3(-8.33-i*.263,0,-3.18+j*.258+rng.randf_range(-.082,.082))
			var bend:=Vector3(rng.randf_range(-.131,.154),rng.randf_range(.43,.745),rng.randf_range(-.091,.055))
			var straw:=GOLD.lightened(rng.randf()*.35)
			quad(p-X*.021,p+X*.021,p+bend+X*.016,p+bend-X*.016,GOLD)
			quad(p-Z*.021,p+Z*.021,p+bend+Z*.016,p+bend-Z*.016,straw)
			rod(p+bend,p+bend*1.35,.067,straw,.36,4)
			for s:float in [-1,1]:
				var q:=p+bend*.48
				var t:=p+bend*.81+X*s*.17
				quad(q-Z*.06,q+Z*.06,t+Z*.011,t-Z*.011,Color("be9e31"))
	for j in 4:
		for i in 6-j:
			var cap:=Vector3(8.35+(i+j*.5)*.406,.203+j*.355,rng.randf_range(.58,.854))
			rod(cap-Z*2.59,cap,.199,OAK.darkened(rng.randf()*.24))
			rod(cap,cap+Z*.014,.165,Color("d9995b"))
			rod(cap+Z*.014,cap+Z*.023,.092,HONEY)
	for j in 3:
		var p:=Vector3(8.5+j*.855,0,-2.61)
		rod(p,p+Y*.647,.35,DARK,.82)
		rod(p+Y*.647,p+Y*.65,.253,HONEY)
	var stump:=Vector3(8.51,.71,-2.61)
	block(stump,.299,.218,.092,IRON,Basis(Z,-.413))
	beam(stump+Y*.066-X*.193,stump+X*.516+Y*.625,.071,.074,HONEY)
	barrel(Vector3(8.42,0,-3.96))
	barrel(Vector3(9.03,0,-4.026))
	barrel(Vector3(8.73,0,-3.41))
	for s:float in [-1,1]:
		fence(Vector3(s*8.351,0.,2.611),Vector3(s*8.351,0.,5.577),3)
		# Set the entrance rails back from the reach of a grazing ox.
		var apron:=7.16 if s<0. else 5.95
		fence(Vector3(s*6.66,0.,apron),Vector3(s*11.51,0.,apron),4)
		fence(Vector3(s*8.724,0.,-4.613),Vector3(s*12.35,0.,-4.613),3)
		for j in 6:
			var center:=Vector3(s*rng.randf_range(8.39,10.),0,2.38+j*.588)
			for i in 9:
				var p:=center+X*rng.randf_range(-.33,.33)+Z*rng.randf_range(-.211,.211)
				bud(p+Y*.128,Vector3(.119,.197,.133),LEAF.darkened(rng.randf()*.25),4)
				blossom(p+Y*rng.randf_range(.232,.327),[Color("e6644f"),CREAM,Color("ecd557")][j%3])

func grove():
	for j in 8:
		var p:=Vector3(j*7.7-27.,-.434,-23.-rng.randf()*6.)
		bud(p,Vector3(15.,rng.randf_range(4.,12.),9.),Color("57876b").lightened(rng.randf()*.22),10)
	for j in 10:
		var p:=Vector3(-19.+j*4.,0,-13.-rng.randf()*1.23)
		tree(p,rng.randf_range(5.2,8.7),PINE.lightened(rng.randf()*.18))
	for s:float in [-1.,1.]:
		tree(Vector3(s*10.65,0,-6.8),5.24,Color("719333"))
		tree(Vector3(s*12.17,0,-2.7),6.88,LEAF)
		tree(Vector3(s*12.06,0,3.8),4.97,Color("507b39"))
		bud(Vector3(s*25.,-1.,-4.),Vector3(10.,6.2,15.),Color("628f5e"),10)

func build()->Node3D:
	rng.seed=84104
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.roughness=.92
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	var root:=Node3D.new()
	root.name="Farm"
	meadow()
	batch(root,"Meadow")
	for i in 3:house(i*6.-6.,i)
	batch(root,"Houses")
	well()
	farm()
	batch(root,"Yard")
	grove()
	batch(root,"Trees")
	return root
