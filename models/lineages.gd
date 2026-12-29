extends RefCounted
## Procedural humanoid shapes. No game identifiers or character data.
const GOLD=Color("dfb46f")
const LINEN=Color("eadbc4")
const BONE=Color("f7e9c9")
const U=Vector3.UP
const F=Vector3.BACK
# Relative reference silhouettes. Applied to the whole frame before stride calibration.
const BUILDS={
	"woodelf":Vector3(.961,1.04,.97), "dwarf":Vector3(1.13,.804,1.13),
	"orc":Vector3(1.123,1.049,1.08), "fox":Vector3(.962,.974,.96),
	"cat":Vector3(.955,.96,.96), "dragon":Vector3(1.02,1.02,1.02),
	"demon":Vector3(1.,1.02,1.)
}
var kind:String
var climate:String
var aspect:int
var fur:Color
var special_ears:=false
var skip_beard:=false
var temples:=1.
var jaw:=1.
var nose:=1.
var tip:=0.
var chin:=0.
var brow:=0.
var canthus:=0.
var pupil:=.56
var scale:=Vector3.ONE
var growth:=1.

func prepare(c,ctx)->void:
	kind=ctx.row.get("lineage","")
	climate=ctx.row.get("climate","temperate")
	if not BUILDS.has(kind):return
	aspect=clampi(int(ctx.row.get("aspect",absi((str(ctx.row.id)+"/aspect").hash())%3)),0,2)
	scale=BUILDS[kind]
	ctx.base.scale*=scale
	growth=lerpf(.61,.96,clampf(float(ctx.row.get("age",10))*.055,0.,1.)) if c.child else 1.
	special_ears=kind in ["woodelf","orc","fox","cat"]
	skip_beard=kind in ["orc","fox","cat","dwarf"]
	match kind:
		"woodelf":
			jaw=.913
			temples=.97
			canthus=.003
			c.width-=.006
			c.waist-=.006
			c.shoulder-=.008
		"dwarf":
			temples=1.033
			jaw=1.103
			nose=1.10
			tip=.003
			brow=.0014
			chin=-.003
			c.width+=.009
			c.waist+=.012
			c.shoulder+=.008
		"orc":
			temples=1.046
			jaw=1.119
			nose=1.24
			brow=.001
			canthus=-.001
			c.skin=c.skin*Color(.64,1.0975,.735)
			c.shoulder+=.018
			c.width+=.011
		"fox","cat":
			jaw=.95
			temples=.981
			canthus=.002
			nose=.93
			if kind=="fox":fur=[c.hair.lerp(Color("cb602c"),.5),Color("eee8e0"),Color("7c7b8b")][aspect]
			else:
				fur=[c.hair,Color("d9b178"),Color("29212f")][aspect]
				pupil=.27
		"dragon":
			canthus=.002
			pupil=.27
		"demon":
			jaw=.974
	ctx.root.set_meta("lineage",kind)
	ctx.root.set_meta("aspect",aspect)

# A closed ear with a recessed bowl, raised helix and vertex-coloured lining.
# The same spine and rim positions drive the distant and close versions.
func ear(c,b,d:float)->void:
	var fuzzy:=kind in ["fox","cat"]
	var root:=Vector3(.09*d,1.589,.002)
	var end:=Vector3(.215*d,1.65,-.064)
	var width:=.043
	var depth:=.028
	if fuzzy:
		root=Vector3(.085*d,1.688,.023)
		end=Vector3(.192*d,1.937,-.011) if kind=="fox" else Vector3(.149*d,1.878,-.018)
		width=.080 if kind=="fox" else .069
		depth=.052
	elif kind=="woodelf":
		end=[Vector3(.262*d,1.701,-.075),Vector3(.22*d,1.785,-.059),Vector3(.304*d,1.651,-.089)][aspect]
		width=.04
	var up:=(end-root).normalized()
	var sideways:=up.cross(F).normalized()
	var front:=sideways.cross(up)
	var rings:=6 if c.far else 11
	var n:=8 if c.far else 16
	var start:int=b.v.size()
	var outside:Color=fur if fuzzy else c.skin
	var lining:Color=c.skin.lerp(Color("ac5849"),.39 if fuzzy else .25)
	for k in rings:
		var t:=float(k)/(rings-1)
		var center:=root.lerp(end,t)+front*(.021 if fuzzy else .009)*sin(PI*t)
		var span:=maxf(.013,(1.-t*t)*lerpf(.65,1.,smoothstep(0.,.26,t)))
		var dark_tip:=smoothstep(.76,.97,t) if fuzzy else 0.
		for j in n:
			var a:=TAU*float(j)/n
			var x:=sin(a)
			var z:=cos(a)
			var cavity:=maxf(z,0.)
			var fold:=1.-.68*pow(cavity,4)
			var offset:=sideways*(x*width)+front*(z*fold*depth)
			var normal:Vector3=sideways*(x*depth/width)+front*(z*1.12)+up*(.58*t*t)
			if z>0:normal-=sideways*(1.4*x*z*z)
			var tint:=outside.lerp(lining,smoothstep(.43,.88,z))
			tint=tint.lightened(.16*exp(-pow((z-.4)*6.,2.))).lerp(Color("281f2a"),dark_tip*.76)
			b.v.append(center+offset*span-b.pivot)
			b.no.append(normal.normalized())
			b.c.append(tint)
		if k>0:b._seam(n)
	b._cap(start,n,false)
	b._cap(b.v.size()-n,n,true)
	if c.far:return
	var bead:=root.lerp(end,.39)+front*(.038 if fuzzy else .022)+sideways*(width*.81*d)
	if fuzzy:
		for i in 5:
			var unit:=float(i)/4.
			var at:=root.lerp(end,.265)+sideways*((unit-.5)*.064)+front*.037
			var h:=.031+.018*sin(PI*unit)+.006*cos(i*7.7)
			b.tube([at,at+up*h*.65+front*.016,at+up*h+sideways*(.013*d)+front*.021],[.014,.009,.0004],fur.lerp(BONE,.52+.1*sin(i*1.93)),6,.68)
		for j in 3:
			var x:float=.091-.007*j
			var y:=1.593-.008*j
			b.tube([c.on_face(x*d,y),c.on_face((x-.013)*d,y-.004),c.on_face((x-.023)*d,y-.006)],[.0014,.0025,.00025],fur.lerp(c.skin,.30),5)
		hoop(b,bead,.012)
		hoop(b,bead+up*.016,.0085)
	elif kind=="woodelf":
		hoop(b,bead,.011)
		b.oval(bead-U*.022,Vector3(.006,.011,.005),Color("26a992"),Vector3.ZERO,7,5)
		var spine:=root.lerp(end,.44)+front*.022+sideways*(-width*.8*d)
		b.tube([spine,spine+up*.019-U*.002,spine+up*.05+sideways*(-.015*d)],[.003,.003,.001],GOLD,6)
	else:hoop(b,bead,.0135)

func hoop(b,p:Vector3,r:float)->void:
	var points:=[]
	for i in 11:
		points.append(p+Vector3(sin(i*TAU/10.),cos(i*TAU/10.),0.)*r)
	b.tube(points,.0025,GOLD,5)

# Continuous colour rings on a changing radius. No separate material per ridge.
func gradient(b,path:Array,sizes:Array,start_tint:Color,mid:Color,end_tint:Color,flutes:float=0.)->void:
	var n:=5 if b.far else 10
	var first:int=b.c.size()
	b.tube(path,sizes,start_tint,n)
	for j in path.size():
		var t:=float(j)/(path.size()-1)
		var x:=start_tint.lerp(mid,smoothstep(.08,.72,t)).lerp(end_tint,smoothstep(.62,1.,t))
		x=x.darkened(flutes*(.5+.5*cos(j*PI)))
		for k in n:b.c[first+j*n+k]=x

func spiral(c,b,d:float)->void:
	var shade:Color=[Color("8b455e"),Color("faecd2"),Color("6b4892")][aspect]
	var stem:Color=[Color("361d2d"),Color("996949"),Color("251e40")][aspect]
	var point:Color=[Color("dc9961"),BONE,Color("9470db")][aspect]
	var path:=[]
	var radii:=[]
	var rings:=12 if c.far else 25
	var size:=.81+growth*.19
	for j in rings:
		var t:=float(j)/(rings-1)
		var u:=-2.56+5.88*t
		var r:=(.110-.056*t)*size
		var p:=Vector3((.197+sin(u)*r)*d,1.722+cos(u)*r,-.008-.058*sin(t*PI)+.121*t*t)
		path.append(p)
		radii.append(maxf(.001,(.048-.022*t)*(1.-smoothstep(.69,1.,t))*size*(1.+.037*cos(PI*j))))
	gradient(b,path,radii,shade,stem,point,.115)
	if c.far:return
	for i in [8,10]:
		var radius:float=radii[i]*1.075
		b.tube([path[i].lerp(path[i-1],.22),path[i].lerp(path[i+1],.22)],radius,GOLD,11)
	b.tube([c.on_face(0.,1.642),c.on_face(.009*d,1.652),c.on_face(.013*d,1.665)],[.001,.0025,.0003],shade,5)

func crest(c,b,d:float)->void:
	var root:Color=[Color("925434"),Color("245380"),Color("792b30")][aspect]
	var tip_col:Color=[Color("fac765"),Color("cbefff"),Color("ff8133")][aspect]
	var crest_col:Color=[Color("467878"),Color("4cbfc9"),Color("c14334")][aspect]
	var points:=[]
	var radii:=[]
	var start:=Vector3(.098*d,1.702,.007)
	var apex:=Vector3(.172*d,1.796+.124*growth,-.199*growth)
	var count:=6 if c.far else 14
	for j in count:
		var t:=float(j)/(count-1)
		points.append(start.bezier_interpolate(Vector3(.171*d,1.805,.071),Vector3(.194*d,1.853,-.086),apex,t))
		radii.append(.043*(1.-t)+.0018)
	gradient(b,points,radii,root,root.lerp(tip_col,.41),tip_col,.16)
	gradient(b,[points[roundi(count*.4)],Vector3(.201*d,1.815,-.053),Vector3(.225*d,1.822+.039*growth,-.147*growth)],[.023,.013,.001],root,tip_col,BONE)
	for i in 3:
		var p:=Vector3(.114*d,1.647-.037*i,.007)
		var end:=Vector3((.201-.009*i)*d,1.687-.053*i,-.102)
		b.tube([p,p.lerp(end,.5)+F*.011,end],[.016,.016,.001],crest_col.lerp(c.eye,float(i)*.27),7,.68)
	if c.far:return
	for row in 3:
		for j in 3:
			var x:=.096-.01*j-.005*row
			var y:=1.597-.011*row-.004*j
			var p:Vector3=c.on_face(x*d,y,.001)
			var tint:Color=crest_col.lerp(c.eye,.24*float((row+j)%3))
			b.oval(p,Vector3(.005,.007,.004),tint,Vector3(0.,.75*d,-.47*d),6,4)
			b.oval(p+F*.002+U*.001,Vector3(.002,.003,.003),tint.lightened(.44),Vector3.ZERO,5,4)

func temple(c,b,d:float)->void:
	if special_ears:ear(c,b,d)
	match kind:
		"dragon":crest(c,b,d)
		"demon":spiral(c,b,d)
		"orc":
			var h:float=[.039,.021,.055][aspect]*growth
			var start:Vector3=c.on_face(.033*d,1.538,.0005)
			b.tube([start,start+Vector3(.003*d,.26*h,.011),start+Vector3(.006*d,.63*h,.014),start+Vector3(.009*d,h,.013)],[.011*growth,.009*growth,.0057*growth,.0007],BONE,9)
		"dwarf":
			if not c.child and not c.female:
				var end:=Vector3(.031*d,1.343+.024*float(c.variant%3),.287 if climate!="temperate" else .224)
				var start:=Vector3((c.brow_width-.01)*d,1.579,.052)
				var knot:=Vector3(.037*d,1.49,.153)
				b.tube([start,Vector3(c.throat_width*d,1.516,.074),knot,end],[.017,.026,.037,.016],c.hair,9)
				b.tube([Vector3(.002*d,1.56,.135),Vector3(.031*d,1.554,.136),Vector3(.048*d,1.541,.111),knot],[.005,.014,.017,.024],c.hair)
				if not c.far:
					for k in 3:
						var braid:=[]
						for j in 14:
							var t:=float(j)/13.
							var a:=t*TAU*1.8+TAU*k/3.
							braid.append(knot.lerp(end,t)+Vector3(cos(a),0.,sin(2.*a)*.74)*(.022-.007*t))
						b.tube(braid,.013,c.hair.lerp(BONE,k*.097),6)
				b.tube([end+U*.016,end+U*.002+F*.007],.03,GOLD,9)
				b.tube([end,end-U*.029+F*.017],[.02,.007],c.hair,8)
			if aspect!=2 and not c.far:
				var p:=Vector3((c.brow_width+.013)*d,1.56,.008)
				hoop(b,p,.016)
				b.oval(p-U*.023,Vector3(.006,.009,.006),Color("d48138"),Vector3.ZERO,7,5)

func features(c,b)->void:
	if kind=="dwarf" and not c.child and not c.female:
		var r:float=c.throat_width
		b.loft([[1.437,0.,.157,.012,.017,c.hair],[1.488,0.,.091,r*.7,.067,c.hair],[1.513,0.,.054,r,.083,c.hair],[1.524,0.,.038,r,.09,c.hair]],12)
	if kind=="dwarf" and aspect!=2:
		var trim:Color=GOLD if aspect==0 else Color("daebf9")
		var metal:Color=Color("894729") if aspect==0 else Color("36475b")
		var gem:Color=Color("1a8570") if aspect==0 else Color("435bb2")
		var x:float=c.brow_width+.029
		b.loft([[1.657,0.,.003,x,.155,trim],[1.662,0.,.003,x,.157,trim],[1.671,0.,.003,x,.161,metal],[1.685,0.,.003,x,.162,metal],[1.691,0.,.003,x,.164,trim]],22)
		b.oval(Vector3(0.,1.674,.17),Vector3(.023,.026,.012),trim,Vector3.ZERO,8,5)
		b.oval(Vector3(0.,1.674,.178),Vector3(.015,.021,.009),gem,Vector3.ZERO,7,5)
		if not c.far:
			for i in [-4,-3,-2,-1,1,2,3,4]:
				b.oval(Vector3(x*sin(i*.228),1.675,.004+.162*cos(i*.228)),Vector3(.009,.009,.007),trim,Vector3.ZERO,6,4)
	if kind=="demon" and not c.far:
		b.oval(c.on_face(0.,1.645,.002),Vector3(.003,.007,.002),GOLD,Vector3.ZERO,6,4)
# A tucked sweep behind the leg envelope, with a different section profile
# for a fox's brush and a cat's banded tail. The hip carries the entire curve.
func tail(c,b)->void:
	if kind not in ["fox","cat"]:return
	var fox:=kind=="fox"
	var path:=[]
	var section:=[]
	var first:int=b.c.size()
	var rings:=11 if c.far else 27
	var n:=5 if c.far else 11
	var side:=1. if c.variant%2==0 else -1.
	var last:=Vector3(.665*side,.925,-.59) if fox else Vector3(.479*side,1.103,-.633)
	var curve:=Vector3(.429*side,.311,-.754) if fox else Vector3(.71*side,.515,-.81)
	for i in rings:
		var t:=float(i)/(rings-1)
		path.append(Vector3(0.,.946,-.094).bezier_interpolate(Vector3(0.,.789,-.48),curve,last,t))
		var r:=.03-.009*t
		if fox:r=.032+.092*sin(t*t*.78*PI+.08)
		section.append(r*(1.-.96*smoothstep(.79 if fox else .943,1.,t)))
	b.tube(path,section,fur,n)
	for j in rings:
		for k in n:
			var t:=float(j)/(rings-1)
			var mark:=sin(k*TAU*3./n+t*17.)
			var color:=fur.lerp(BONE.lightened(.42),smoothstep(.72,.76,t+mark*.032)) if fox else fur.darkened(.24*smoothstep(-.32,.36,cos(t*PI*10.)))
			b.c[first+j*n+k]=color.darkened(.026*(1.-mark))

func mantle(c,b)->void:
	if climate=="temperate":return
	var w:float=c.shoulder
	var col:Color=c.cloth
	var fold:Color=c.dark
	var edge:Color=c.trim
	if climate=="cold":
		var wool:=LINEN.lerp(col,.24)
		b.loft([[1.314,0.,.01,w+.066,.208,fold],[1.339,0.,.011,w+.082,.211,col],[1.393,0.,.006,w+.078,.198,col],[1.445,0.,0.,w+.043,.184,wool.darkened(.22)],[1.485,0.,-.015,.142,.155,wool],[1.495,0.,-.016,.117,.127,wool]],19)
		if not c.far:
			for i in 16:
				var a:=i*TAU/16.
				var p:=Vector3((w+.012)*sin(a),1.439-.027*cos(a),.177*cos(a))
				b.oval(p,Vector3(.056,.05,.058),wool.darkened(.047*(i%3)),Vector3.ZERO,8,5)
		b.oval(Vector3(.083,1.337,.218),Vector3(.032,.025,.013),GOLD)
	elif climate=="wet":
		var wax:=col.darkened(.17)
		b.loft([[1.212,0.,-.012,w+.054,.224,wax],[1.232,0.,-.015,w+.059,.228,edge],[1.252,0.,-.014,w+.057,.232,wax],[1.354,0.,-.011,w+.09,.24,wax],[1.398,0.,-.008,w+.088,.231,col],[1.478,0.,-.017,.125,.166,fold]],18)
		b.loft([[1.189,0.,-.16,.062,.105,wax],[1.341,0.,-.157,.176,.107,col],[1.454,0.,-.109,.163,.096,wax],[1.49,0.,-.102,.125,.06,fold]],14)
		b.tube([Vector3(-.072,1.219,.207),Vector3(-.042,1.316,.226),Vector3(.047,1.39,.225),Vector3(.079,1.428,.193)],.009,edge,7)
		for j in 3:
			b.oval(Vector3(-.017+.023*j,1.321+.019*j,.227),Vector3(.009,.009,.009),GOLD,Vector3.ZERO,7,5)
	elif climate=="hot":
		var gauze:=LINEN.lerp(edge,.103)
		b.loft([[1.331,0.,.052,.137,.157,gauze.darkened(.21)],[1.392,0.,.026,w+.02,.181,gauze],[1.451,0.,0.,w-.037,.154,gauze],[1.474,0.,-.015,.102,.127,gauze.darkened(.04)]],16)
		for s in [-1.,1.]:
			b.tube([Vector3(.135*s,1.413,-.111),Vector3(.116*s,1.438,.035),Vector3(.093*s,1.394,.177),Vector3(.026*s,1.351,.205)],[.032,.044,.035,.024],gauze.darkened(.039),9,.57)
		b.tube([Vector3(.007,1.36,.196),Vector3(.114,1.265,.16),Vector3(.128,1.148,.13),Vector3(.154,1.099,.091)],[.025,.046,.048,.045],gauze,10,.39)
		b.oval(Vector3(.01,1.354,.212),Vector3(.026,.02,.014),edge)

func cuff(c,b,d:float,w:float,e:float)->void:
	if climate=="cold" or climate=="wet":
		var edge:Color=LINEN.lerp(c.cloth,.24) if climate=="cold" else c.trim
		b.tube([Vector3(w,.802,.059),Vector3(w-.006*d,.856,.046),Vector3(e+.007*d,.997,.025)],[.054,.065,.082],c.cloth,10)
		b.tube([Vector3(w,.8,.056),Vector3(w-.004*d,.836,.051)],[.061,.066],edge,11)
		if climate=="cold":b.tube([Vector3(e,.976,.017),Vector3(e,1.025,.014)],.081,c.dark,11)
	elif climate=="hot":
		b.tube([Vector3(w,.817,.053),Vector3(w-.003*d,.847,.051)],.059,LINEN,10)
