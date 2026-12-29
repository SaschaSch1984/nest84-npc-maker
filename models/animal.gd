extends RefCounted

# Paarhufer mit durchgehend identischen Gelenknamen, aber verschiedenen Halslängen,
# Hufgrößen und Gängen. Gemeinsamer Maßstab ist die Schulterhöhe des Grundkörpers.
const BONE=Color("e1cc9e")
const NOSE=Color("31242c")
const LIGHT=Color("f5e5c7")
const U=Vector3.UP
const Z=Vector3.BACK

var ox:bool
var sheep:bool
var deer:bool
var far:bool
var young:bool
var male:bool
var coat:Color
var mane:Color
var shadow:Color
var white:Color
var variant:int
var head:Vector3
var stride:float
var thick:float

func crown(b,d:float)->void:
	var size:=.81+(variant%11)*.036
	if young:size*=.38
	var p:=head+Vector3(.138*d,.119,.026)
	var col:=BONE.lerp(mane,.37)
	if ox:
		p.x*=1.34
		var point:=p+Vector3(.413*d,.342+.037*(variant%4),.117)*size
		var path:=[p,p+Vector3(.1*d,.033,-.015)*size,p+Vector3(.281*d,.042,-.043)*size,p+Vector3(.395*d,.153,-.024)*size,p+Vector3(.433*d,.273,.041)*size,point]
		b.tube(path,[.082,.071,.056,.04,.021,.002],col,12)
		if far:return
		for i in [1,2]:
			var r:float=.072-(i-1)*.014
			b.tube([path[i],path[i].lerp(path[i+1],.18)],[r,r-.001],col.darkened(.29),12)
		b.tube([path[4],point],[.022,.001],mane.darkened(.19))
	elif deer:
		if not male or young:return
		var p1:=p+Vector3(.067*d,.211,-.125)*size
		var p2:=p+Vector3(.212*d,.368,-.223)*size
		var p3:=p+Vector3(.256*d,.552,-.264)*size
		var tip:=p+Vector3(.24*d,.691,-.133)*size
		b.tube([p,p1,p2,p3,tip],[.047,.036,.027,.02,.001],col,10)
		b.tube([p.lerp(p1,.52),p1+Z*.129,p1+Z*.201+U*.147],[.026,.018,.001],col)
		b.tube([p2,p2+Vector3(.072*d,.09,.118),p2+Vector3(.06*d,.22,.141)],[.024,.018,.001],col)
		if variant%3!=0:b.tube([p3,p3+Vector3(.102*d,.132,.068)],[.019,.001],col)
		if not far:b.oval(p+U*.026,Vector3(.049,.021,.052),mane)
	elif male and not young:
		var pts:=[]
		var radii:=[]
		for j in 17:
			var u:=float(j)/16.
			var a:=u*TAU*.86-.43
			var r:=(.214-.118*u)*size
			var q:=p+Vector3((.02+.155*u)*d,r*cos(a)-.082,-r*sin(a))
			pts.append(q)
			radii.append(.075-.068*u)
			if not far and j!=0:
				b.tube([q,q.lerp(pts[j-1],.24)],.077-.067*u,col.darkened(.171))
		b.tube(pts,radii,col,11)

func face(ctx)->void:
	var b=ctx.add("Head","Neck",head)
	var base:Color=coat if not sheep else mane.lerp(coat,.23)
	var w:=.248 if ox else (.154 if sheep else .132)
	var muzzle:=Vector3(0,-.209,.361) if ox else (Vector3(0,-.204,.299) if sheep else Vector3(0,-.128,.297))
	b.oval(head,Vector3(w,.212 if ox else .177,.19 if ox else .159),base,Vector3(.33,0,0),20,10)
	b.tube([head-U*.028,head+muzzle*.46,head+muzzle*.76,head+muzzle],[w*.93,w*.773,w*.64,w*.534],base,16,.91)
	var snout:=head+muzzle
	b.oval(snout,Vector3(.173 if ox else .084,.101 if ox else .07,.113 if ox else .083),white if not sheep else base.lightened(.139),Vector3(.511,0,0),14,9)
	var tip:=snout+Z*(.063 if ox else .06)+U*.008
	b.oval(tip,Vector3(.158 if ox else .066,.072 if ox else .041,.074 if ox else .036),NOSE,Vector3(.42,0,0))
	b.tube([head+Vector3(.0,-.123,.207),snout-U*.041,snout-U*.033+Z*.019],[.059,.047,.03],base.darkened(.174))
	if not far:
		for d in [-1.,1.]:
			b.oval(tip+Vector3(d*(.083 if ox else .028),.02,.051 if ox else .022),Vector3(.032 if ox else .012,.013,.012),Color("130f19"),Vector3(0,.134*d,.32*d))
	var blaze_width:=.039+.006*(variant%4)
	if ox or (deer and variant%2==1):
		b.tube([head+Vector3(0,.132,.113),head+Vector3(0,.054,.152),head+Vector3(0,-.044,.194),head+Vector3(0,-.094,muzzle.z*.85),snout],[.068,blaze_width,.044,.026,.008],white,12)
	if not far and not deer:
		for i in 7:
			var u:=i/6.
			b.oval(head+Vector3(.24*(u-.5),.133+.021*cos(u*TAU),.065+.032*sin(u*15)),Vector3(.074,.086,.091) if sheep else Vector3(.041,.114,.05),coat.lightened(.06*(i%3)) if sheep else mane,Vector3(-.48,.0,-.3))
	for d in [-1.,1.]:
		var ep:=head+Vector3(w*d*.784,.03,.118 if ox else .094)
		var rot:=Vector3(-.06,.83*d,.15*d)
		b.oval(ep,Vector3(.061,.041,.027),base.darkened(.34),rot)
		var eye:=ep+Vector3(.013*d,-.004,.012)
		b.oval(eye,Vector3(.04,.029,.024),NOSE,rot)
		if not far:
			b.oval(eye+Vector3(.011*d,-.006,.015),Vector3(.025,.022,.011),Color("916035"),rot)
			b.oval(eye+Vector3(.013*d,-.004,.017),Vector3(.019,.019,.012),Color("1b1923"),rot)
			b.oval(eye+Vector3(.016*d,.007,.026),Vector3(.007,.007,.007),Color("fff3dc"),rot,8,6)
			b.tube([ep+Vector3(.035*d,.048,-.034),ep+Vector3(-.018*d,.052,.028),ep+Vector3(-.041*d,.028,.052)],[.007,.019,.003],base.lightened(.124),7)
		var ear:=head+Vector3(.88*w*d,.054,-.057)
		var e=ctx.add("Ear"+("L" if d>0 else "R"),"Head",ear)
		var to:=Vector3(.239*d,.018 if ox else -.136,-.092)
		if deer:to=Vector3(.18*d,.209,-.063)
		var inner:=mane.lerp(Color("d58479"),.53)
		e.tube([ear,ear+to*.29,ear+to*.63,ear+to],[.029,.064,.071,.009],base,10,.48)
		if not far:e.tube([ear+to*.08+Z*.016,ear+to*.56+Z*.032,ear+to*.92+Z*.012],[.004,.039,.004],inner,9,.338)
		crown(b,d)

func chest(ctx)->void:
	var b=ctx.add("Body","",Vector3(0,.9,0))
	var length:=.889 if ox else (.794 if sheep else .751)
	var deep:=.438 if ox else (.401 if sheep else .298)
	b.oval(Vector3(0,1.005,-.017),Vector3(thick,deep,length),coat,Vector3.ZERO,24,12)
	b.oval(Vector3(0,1.052,-length*.524),Vector3(.952*thick,.939*deep,length*.569),coat,Vector3(.12,0,0),16,10)
	b.oval(Vector3(0,1.066,length*.568),Vector3(.91*thick,deep*1.05,length*.498),coat,Vector3(.18,0,0),16,10)
	if ox:
		b.oval(Vector3(0,1.36,.427),Vector3(.296,.187,.417),shadow,Vector3(-.14,0,0),16,9)
		for d in [-1.,1.]:
			b.oval(Vector3(thick*.907*d,1.038,-.163),Vector3(.043,.235,.333),mane,Vector3(.16,-.164*d,.017))
			b.oval(Vector3(thick*.822*d,1.156,.22),Vector3(.048,.15,.136),mane,Vector3(.31,.22*d,-.43*d))
	if deer:
		b.oval(Vector3(0,.871,-.032),Vector3(.198,.166,.48),white)
		b.oval(Vector3(0,1.052,-.711),Vector3(.144,.18,.114),white)
		if not far:
			for d in [-1.,1.]:
				for j in 10:
					var z:float=-.54+j*.114
					var t:float=.412+.105*sin(j*4.74)
					var w:=sqrt(maxf(.01,1.-pow(z/length,2)))
					var p:=Vector3(d*thick*w*cos(t),1.006+deep*w*sin(t),z)
					var size:=.026 if young else .017
					b.oval(p,Vector3(size,size*.8,size*1.34),white,Vector3.ZERO,7,5)
	var origin:=Vector3(0,.978,.429)
	var neck=ctx.add("Neck","Body",origin)
	var radius:=.284 if ox else (.219 if sheep else .145)
	neck.tube([origin,origin.lerp(head,.41),origin.lerp(head,.794),head],[radius*1.074,radius,radius*.791,radius*.69],coat,16)
	if deer:
		neck.tube([origin+Z*.163,origin.lerp(head,.554)+Vector3(0,-.051,.109),head-U*.09],[.091,.089,.056],white)
	else:
		neck.tube([origin+Z*.185,origin.lerp(head,.5)+Vector3(.0,-.12,.148),head-Vector3(.0,.109,.002)],[.11,.142,.082],shadow)
	if ox:
		neck.tube([origin.lerp(head,.52),origin.lerp(head,.64)],[.29,.266],Color("604536"),24)
		neck.oval(origin.lerp(head,.58)+Vector3(0,-.24,.187),Vector3(.07,.077,.068),Color("c69b58"))
	var tailroot:=Vector3(0,1.206,-length*.864)
	var tail=ctx.add("Tail","Body",tailroot)
	if ox:
		var point:=tailroot+Vector3(0,-.777,-.15)
		tail.tube([tailroot,tailroot+Vector3(0,-.113,-.103),point+Vector3(0,.223,-.04),point],[.049,.043,.027,.021],coat)
		tail.oval(point,Vector3(.066,.145,.058),mane)
	else:
		tail.oval(tailroot+Vector3(0,-.08,-.107),Vector3(.072,.144,.069),coat if sheep else white,Vector3(.55,0,.0))

func _wool(ctx,part:int)->void:
	if not sheep or far:return
	var b=ctx.parts.Body
	var deep:=.401
	for j in range(part*2,part*2+2):
		var z:=j*.171-.616
		var scale:=sqrt(1.-pow(z/.86,2))
		for k in 10:
			var a:=TAU*k/10.+.15*sin(3.*j)
			var p:=Vector3(thick*.893*scale*sin(a),1.028+deep*.929*scale*cos(a),z)
			var r:=.145+.019*sin(k*2.+j)
			b.oval(p,Vector3(r,r*1.09,r),coat.lerp(white,.121*(j%3)),Vector3.ZERO,9,6)

func limb(ctx,d:float,front:bool,tag:String)->void:
	var x:=thick*.631*d
	var z:float=.486 if front else -.493
	if not ox:z*=.82
	var width:float=.073 if ox else (.056 if sheep else .039)
	var high:float=.205 if ox else (.152 if sheep else .119)
	var p=ctx.add("Thigh"+tag,"Body",Vector3(x,.9,z))
	p.oval(Vector3(x,.94,z),Vector3(high*.906,high*1.88,high*1.178),coat,Vector3(-.141 if front else .156,0,0),14,9)
	p.tube([Vector3(x,.446,z),Vector3(x,.612,z),Vector3(x,.868,z)],[width,width*1.24,high*.84],shadow if sheep else coat,12)
	var k=ctx.add("Shin"+tag,"Thigh"+tag,Vector3(x,.47,z))
	var mark:=white if variant%3==0 or (d>0 and front) else mane
	k.tube([Vector3(x,.083,z),Vector3(x,.167,z),Vector3(x,.344,z),Vector3(x,.475,z),Vector3(x,.514,z)],[width*.791,width*.928,width*.806,width*1.141,width*.779],mane if sheep else shadow,11)
	k.tube([Vector3(x,.091,z),Vector3(x,.169,z),Vector3(x,.258,z)],[width*.899,width*.952,width*.904],mark,10)
	var f=ctx.add("Foot"+tag,"Shin"+tag,Vector3(x,.1,z))
	var hoof:=width*1.315
	for side in [-1.,1.]:
		var dx:float=x+side*.51*hoof
		f.loft([[0,dx,z+.027,hoof*.46,hoof*1.32,NOSE],[.04,dx,z+.027,hoof*.507,hoof*1.38,NOSE],[.096,dx,z+.004,hoof*.419,hoof*.852,Color("58483c")],[.12,dx,z,hoof*.351,hoof*.741,mane]],10)

func animate(ctx)->void:
	for code in ["idle","walk","graze"]:
		var moving:bool=code=="walk"
		var feed:bool=code=="graze"
		var length:float=1.28 if ox else (.956 if sheep else .904)
		var anim:Animation=ctx.clip(code,length if moving else (5.7 if feed else 3.8))
		var fall:float=1.803 if deer else (1.614 if sheep else 1.445)
		var muzzle:float=0.872 if deer else (.80 if sheep else .54)
		var feed_curve:=func(q):return smoothstep(.018,.28,q)*smoothstep(.955,.733,q) if feed else 0.
		var bob:=func(q):return -.044+.005*sin(4*PI*q) if moving else -.006+.002*sin(TAU*q)
		ctx.animate(anim,"Body",func(q):return U*bob.call(q),true,48)
		ctx.animate(anim,"Neck",func(q):return Vector3(.033*cos(TAU*q)+fall*feed_curve.call(q),.061*sin(TAU*q),0))
		ctx.animate(anim,"Head",func(q):return Vector3((muzzle-fall)*feed_curve.call(q)-.045*cos(TAU*q*2),.098*sin(TAU*q-.4),.02*sin(TAU*q)))
		ctx.animate(anim,"Tail",func(q):return Vector3(-.084+.092*sin(TAU*q*2),0.,.26*sin(TAU*q)))
		for i in 2:
			var direction:=i*2.-1.
			var s:="R" if i==0 else "L"
			ctx.animate(anim,"Ear"+s,func(q):return Vector3(.104*sin(TAU*q),direction*.064*sin(TAU*q*3),.149*direction*cos(TAU*q)))
			for pos in 2:
				var tag:=("Fore" if pos==0 else "Rear")+s
				var sample:=func(q):return ctx.cycle(fposmod(q+.5*i+.212*pos,1.),.8+bob.call(q),stride if moving else 0.,.43,.37,.09 if moving else 0.,-1. if pos==0 else 1.)
				for j in 3:
					ctx.animate(anim,["Thigh","Shin","Foot"][j]+tag,func(q):return Vector3(sample.call(q)[j],0,0),false,48)
	ctx.root.set_meta("base_stride",2.*stride/.58)

func draw(ctx)->void:
	var phase:=0
	while not step(ctx,phase):phase+=1

# Author one section for an offline build or a cooperative crowd job.
func step(ctx,phase:int)->bool:
	match phase:
		0:_configure(ctx)
		1:chest(ctx)
		2,3,4,5:_wool(ctx,phase-2)
		6:face(ctx)
		7,8,9,10:
			var i:=floori((phase-7)*.5)
			var s:="R" if i==0 else "L"
			var front:=(phase-7)%2==0
			limb(ctx,i*2.-1.,front,("Fore" if front else "Rear")+s)
		_:
			animate(ctx)
			return true
	return false

func _configure(ctx)->void:
	ox=ctx.row.species=="ox"
	deer=ctx.row.species=="deer"
	sheep=ctx.row.species=="sheep"
	far=ctx.far
	young=ctx.stage=="child"
	male=ctx.row.sex=="m"
	variant=ctx.variant
	coat=ctx.skin.lerp(Color("dedaca"),.243) if ctx.stage=="elder" else ctx.skin
	mane=ctx.hair
	white=coat.lerp(LIGHT,.886)
	shadow=coat.darkened(.146)
	thick=.42 if ox else (.342 if sheep else .239)
	stride=.202 if ox else (.159 if sheep else .218)
	head=Vector3(0,1.247,.946) if ox else (Vector3(0,1.312,.94) if sheep else Vector3(0,1.532,.894))
	ctx.base.scale*=1.03 if ox else (.621 if sheep else .871)
