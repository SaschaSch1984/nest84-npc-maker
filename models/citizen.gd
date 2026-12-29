extends RefCounted

const Z=Vector3.BACK
const GOLD=Color("dfb46f")
const HIDE=Color("65422f")
const DARK=Color("362938")
const LINEN=Color("efdbc1")

var female:bool
var child:bool
var senior:bool
var sylvan:bool
var far:bool
var skin:Color
var hair:Color
var cloth:Color
var trim:Color
var dark:Color
var pants:Color
var face_mark:int
var eye:Color
var width:float
var waist:float
var style:int
var outfit:int
var variant:int
var shoulder:float

# All near facial detail is in the same mesh as the head. Placement follows the
# ellipses of the cheek and jaw instead of using a fixed plane in front of it.
var planes:Array
var preset:int
var years:float
var design=preload("res://models/lineages.gd").new()
var brow_width:float
var throat_width:float
var nose_size:float
var nose_z:float
var blush:Color
var shade_lip:Color
var shade_under:Color
const INK=Color("2d1f24")
const ANIMATE:=21

func surface(x:float,y:float)->float:
	var f:=1
	while f<planes.size()-1 and y>planes[f][0]:f+=1
	var low:Array=planes[f-1]
	var high:Array=planes[f]
	var a:float=low[2]+float(low[4])*sqrt(maxf(0.,1.-pow(x/low[3],2)))
	var c:float=high[2]+float(high[4])*sqrt(maxf(0.,1.-pow(x/high[3],2)))
	return lerpf(a,c,clampf(inverse_lerp(low[0],high[0],y),0.,1.))

func on_face(x:float,y:float,z:float=.001)->Vector3:
	return Vector3(x,y,surface(x,y)+z)

func eyes(b,d:float,inky:Color,deep:Color)->void:
	var x0:float=d*([.050,.047,.051,.046][preset]+.0007*(variant%5-2))
	var y0:float=1.616+(.0006*((variant/11)%5-2))-(.006 if child else .0)
	var slope:float=[.002,.0005,.005,.003][preset]+design.canthus
	var sx:float=[.027,.026,.026,.024][preset]+(.002 if child else 0.)
	var sy:float=[.0125,.0105,.0115,.011][preset]+(.0024 if child else 0.)-(.001 if senior else .0)
	if far:
		b.oval(on_face(x0,y0,.001),Vector3(.013,.009,.006),inky,Vector3(0,.43*d,0),6,4)
		return
	var brow:=hair.lerp(inky,.56)
	var top:=[]
	var bottom:=[]
	var line:=[]
	var first:int=b.v.size()
	# Lens is a shallow curved almond. The iris rests beneath the upper lash.
	for j in 13:
		var r:=(j-6.)/6.
		var curve:=maxf(.045,cos(.5*r*PI))
		var x:=x0+d*sx*r
		var y:=y0+slope*r
		var up:=y+sy*curve
		var down:=y-sy*.76*curve
		var z:=.0006+.0021*curve
		top.append(on_face(x,up,z))
		line.append(on_face(x,up+.005*curve,.0004))
		bottom.append(on_face(x,down,z))
		for k in 5:
			var u:=float(k)/4.
			var yy:=lerpf(down,up,u)
			b.v.append(on_face(x,yy,z+.0022*curve*sin(PI*u))-b.pivot)
			b.no.append(Vector3(x*8.,(u-.5)*.8,1.).normalized())
			b.c.append(Color("f3ebdc").lerp(deep,.07+.21*pow(u,4)))
		if j>0:
			for k in 4:
				var ii:int=first+(j-1)*5+k
				b.ix.append_array(PackedInt32Array([ii,ii+5,ii+1,ii+1,ii+5,ii+6] if d<0. else [ii,ii+1,ii+5,ii+1,ii+6,ii+5]))
	var rot:=Vector3(.04,.40*d,0)
	var cx:=x0-d*.0004
	var cy:=y0+.0014
	var center:=on_face(cx,cy,.0048)
	var radius:=sy*.94
	b.oval(center,Vector3(radius*1.10,radius,.0026),inky,rot,14,7)
	b.oval(center+Z*.0018,Vector3(radius*.9,radius*.85,.0024),eye,rot,12,6)
	b.oval(center+Z*.003,Vector3(radius*design.pupil,radius*.66,.002),inky,rot,11,6)
	b.oval(center+Vector3(-.0038,.0034,.0059),Vector3(.00225,.00225,.0013),Color("fffefa"),rot,7,5)
	b.tube(top,[.0009,.0015,.0018,.0021,.0024,.0025,.0026,.0027,.0028,.0027,.0025,.0021,.0011],inky,6)
	b.tube(bottom,.00135,deep,6)
	b.tube(line,.0012,deep,5)
	var bow:float=[.010,.004,.013,.008][preset]
	var rise:float=[.023,.022,.021,.024][preset]-.0025*years
	var w:float=.0046+design.brow+(.0018 if not female and not child else .0)
	var arch:=[]
	for i in 7:
		var u:=i/6.
		arch.append(on_face(x0+d*(.066*u-.029),y0+rise+bow*sin(PI*u)+.003*float(d>0)*u,.0009))
	b.tube(arch,[w*.45,w,w*.96,w*.89,w*.78,w*.48,w*.15],brow,7)
	if years>.15:
		for j in (2 if senior else 1):
			b.tube([on_face(x0+.010*d,y0-.011-j*.004),on_face(x0+.022*d,y0-.008-.007*j),on_face(x0+.034*d,y0-.003-.01*j)],[.0003,.0013,.0005],skin.lerp(deep,.24+years*.45),5)
	if face_mark==1:
		for j in 6:
			b.oval(on_face(x0+(.004*j-.006)*d,y0-.021-.004*((j*7)%3)),Vector3(.0016,.0016,.0013),deep,Vector3.ZERO,5,4)

func head(b)->void:
	var blushed:=skin.lerp(Color("bd614c"),.12 if not child else .21)
	var broad:=1.+.014*((variant/9)%5-2)+(.048 if not female and not child else 0.)
	var wide:float=design.temples*broad*[.126,.128,.120,.114][preset]
	var jaw:float=design.jaw*broad*[.083,.100,.067,.077][preset]
	if child:jaw*=.94
	var nose:float=design.nose*[.018,.021,.015,.017][preset]+.0005*(variant%5)+.001*years
	var tip:float=design.tip+[.155,.162,.161,.166][preset]-(.006 if child else .0)
	var lip:=skin.lerp(Color("8b3442"),.34 if not female else .44).darkened(.14)
	var deep:=blushed.darkened(.29)
	var shade:=skin.darkened(.16)
	var chin:float=design.chin+[.0,-.004,.003,-.009][preset]
	planes=[[1.485+chin,0.,.057,.029,.042,shade],[1.497+chin,0.,.041,jaw*.75,.076,skin],
	[1.516+chin,0.,.028,jaw,.097,skin],[1.543,0.,.014,lerpf(jaw,wide,.39),.116,skin],
	[1.578,0.,.008,wide*.93,.124,blushed],[1.598,0.,.002,wide,.134,skin],
	[1.617,0.,-.001,wide,.133,skin.darkened(.05)],[1.648,0.,-.004,wide*.992,.145,skin],
	[1.696,0.,-.009,wide*.97,.141,skin],[1.747,0.,-.01,wide*.85,.107,shade],[1.785,0.,-.006,.032,.037,shade]]
	brow_width=wide
	throat_width=jaw
	nose_size=nose
	nose_z=tip
	blush=blushed
	shade_lip=lip
	shade_under=deep
	b.loft(planes,36)
	for d in [-1.,1.]:
		if design.special_ears:continue
		if sylvan:
			b.tube([Vector3((wide-.023)*d,1.576,-.018),Vector3((wide+.02)*d,1.615,-.044),Vector3((wide+.076)*d,1.68,-.102)],[.028,.034,.002],blushed,9,.62)
			if not far:b.tube([Vector3((wide+.01)*d,1.603,-.016),Vector3((wide+.027)*d,1.628,-.028),Vector3((wide+.06)*d,1.661,-.076)],[.006,.014,.002],lip)
		else:
			b.oval(Vector3((wide-.003)*d,1.594,-.006),Vector3(.025,.045,.02),blushed,Vector3(.16,0,-.22*d))
			if not far:b.oval(Vector3((wide+.004)*d,1.596,.006),Vector3(.012,.024,.011),deep,Vector3(.12,.19*d,-.22*d),8)
		if not far and (sylvan or face_mark==0):
			b.oval(Vector3((wide+.007)*d,1.568,.01),Vector3(.008,.01,.008),GOLD)
			if not child and style==2:
				b.tube([Vector3((wide+.007)*d,1.567,.01),Vector3((wide+.009)*d,1.54,.013)],.002,GOLD)
				b.oval(Vector3((wide+.009)*d,1.54,.013),Vector3(.006,.011,.006),cloth)

func mouth_and_beard(b)->void:
	var wide:=brow_width
	var jaw:=throat_width
	var nose:=nose_size
	var tip:=nose_z
	var blushed:=blush
	var lip:=shade_lip
	var deep:=shade_under
	var fringe:=hair.lightened(.07)
	b.loft([[1.567,0,.130,.007,.008,deep],[1.573,0,.135,nose,.015,blushed],[1.58,0,.136,nose*.77,tip-.136,skin],[1.591,0,.13,.012,tip-.137,skin],[1.616,0,.126,.009,.016,skin],[1.644,0,.127,.013,.012,skin]],12)
	for d in [-1.,1.]:
		if not far:
			b.oval(Vector3(.72*nose*d,1.574,.139),Vector3(.008,.006,.007),blushed,Vector3.ZERO,8,5)
			b.oval(Vector3(.66*nose*d,1.571,.145),Vector3(.004,.002,.003),deep,Vector3.ZERO,7,4)
	var smile:float=.0025+.0013*((variant/7)%5)
	var w:float=.028+.002*(variant%4)
	var mouth:=[]
	for j in 9:
		var u:=(j-4.)/4.
		mouth.append(on_face(u*w,1.546+smile*u*u,.002))
	if not far:
		for d in [-1.,1.]:
			b.tube([on_face(0,1.548),on_face(.011*d,1.55),on_face(.023*d,1.548+smile*.55),mouth[8 if d>0 else 0]],[.003,.004,.002,.00045],lip,7)
		b.tube([on_face(-.023,1.545),on_face(0,1.543),on_face(.023,1.545)],[.001,.005,.001],skin.lerp(lip,.64),8)
	b.tube(mouth,[.0006,.0014,.0016,.0018,.0018,.0018,.0016,.0014,.0006],lip.darkened(.36),7)
	if not female and not child and not design.skip_beard and (senior or face_mark==2):
		b.loft([[1.45,0,.088,.015,.029,hair],[1.464,0,.075,.052,.054,fringe],[1.507,0,.015,jaw+.011,.113,hair],[1.528,0,.018,jaw+.011,.115,hair]])
		for d in [-1.,1.]:
			b.tube([Vector3(.005*d,1.56,.134),Vector3(.024*d,1.556,.13),Vector3(.05*d,1.542,.112),Vector3((jaw-.012)*d,1.495,.069)],[.006,.010,.014,.008],hair)
			b.tube([Vector3((wide-.012)*d,1.606,.04),Vector3(jaw*d,1.54,.062),Vector3((jaw-.02)*d,1.495,.083)],[.013,.018,.024],hair)
			if not far:
				for j in 6:
					var v:=j/6.
					b.tube([Vector3(d*(.005+.073*v),1.526,.13-.036*v*v),Vector3(d*.068*v,1.487,.133-.022*v*v),Vector3(d*.045*v,1.449+.017*v,.118-.008*v)],[.004,.009,.002],hair.lerp(fringe,float(j%3)*.43),6)

# A swept lock has a continuous spine and tapered ends. Reuse its guide for
# both detail levels. A small secondary twist is only visible up close.
func lock_mesh(b,control:Array,size:float,tint:Color,n:int=7)->void:
	var path:=[]
	var radius:=[]
	var steps:=4 if far else 8
	for j in steps+1:
		var t:=float(j)/steps
		var point:Vector3=control[0].bezier_interpolate(control[1],control[2],control[3],t)
		path.append(point)
		radius.append(size*maxf(.045,sin((t*.84+.16)*PI)))
	b.tube(path,radius,tint,n,.73)

func coiffure(b,wide:float)->void:
	var strand:=hair.lerp(Color("f0c99d"),.10)
	var root:=hair.darkened(.11)
	var vol:=wide+.011
	var long:bool=style in [1,2]
	b.oval(Vector3(0,1.684,-.041),Vector3(vol,.131,.163),root,Vector3(.32,0,.0),24,13)
	for d in [-1.,1.]:
		b.oval(Vector3((vol-.023)*d,1.682,-.028),Vector3(.034,.083,.086),hair,Vector3(.55,.14*d,-.11*d),12,8)
		if style!=3:
			var end_y:=1.52 if long else 1.601
			lock_mesh(b,[Vector3(.036*d,1.786,.049),Vector3(vol*d,1.758,.075),Vector3((wide-.007)*d,1.662,.074),Vector3((wide+.014)*d,end_y,.044)],.027,hair)
			if not far:
				lock_mesh(b,[Vector3(.076*d,1.762,.056),Vector3((wide+.007)*d,1.704,.082),Vector3((wide-.014)*d,1.655,.076),Vector3((wide+.019)*d,end_y-.006,.055)],.012,strand)

func style_hair(b,wide:float,portion:int)->void:
	var strand:=hair.lerp(Color("f0c99d"),.10)
	var root:=hair.darkened(.11)
	if style!=3 and portion>0:return
	if style==0:
		b.oval(Vector3(-.035,1.73,.085),Vector3(.111,.055,.061),hair,Vector3(-.03,.22,.21),16,9)
		b.oval(Vector3(.081,1.727,.084),Vector3(.062,.04,.034),hair,Vector3(.45,.19,-.59))
	elif style==1:
		b.oval(Vector3(.047,1.717,.106),Vector3(.094,.052,.043),hair,Vector3(.3,.4,-.426))
		var braid:=func(u:float)->Vector3:return Vector3(.031*sin(u*PI),1.66-u*.36,-.195-.031*u)
		if far:
			b.tube([braid.call(0.),braid.call(.5),braid.call(1.)],[.059,.047,.02],hair)
		else:
			for i in 3:
				var p:=[]
				var r:=[]
				for j in 28:
					var v:=float(j)/27.
					var angle:=v*TAU*1.94+i*TAU/3.
					var radius:=.028-.015*v
					p.append(braid.call(v)+Vector3(cos(angle),0,sin(angle*2.)*.59)*radius)
					r.append(.029-.014*v)
				b.tube(p,r,hair.lerp(strand,.45*i),7)
		b.oval(Vector3(0,1.306,-.226),Vector3(.029,.013,.028),GOLD)
		b.tube([Vector3(0,1.304,-.226),Vector3(.003,1.283,-.229),Vector3(.02,1.244,-.241)],[.018,.024,.004],hair)
	elif style==2:
		b.oval(Vector3(-.004,1.797,-.112),Vector3(.095,.086,.092),hair,Vector3.ZERO,19,10)
		b.tube([Vector3(.0,1.746,-.094),Vector3(.0,1.763,-.091)],[.111,.104],trim,16)
		b.tube([Vector3(-.145,1.771,-.105),Vector3(.164,1.838,-.105)],.005,GOLD)
		b.oval(Vector3(.148,1.835,-.108),Vector3(.015,.016,.018),trim)
		if not far:
			for j in 7:
				var a:=float(j)*TAU/7.
				var p:=[]
				for k in 8:
					var angle:=a+.15*k
					var t:=k*PI/8.
					p.append(Vector3(.095*sin(angle)*cos(t),1.797+.086*sin(t),-.112+.09*cos(angle)*cos(t)))
				b.tube(p,.014,hair.lerp(strand,.25*(j%4)),7)
	else:
		var count:=7 if far else 13
		for i in range(portion*7,mini(count,7+portion*7)):
			var a:=i*TAU/count
			var x:=wide*.86*sin(a)
			var y:=1.66+.066*cos(a)+.012*sin(a*3)
			var z:=-.032+.136*cos(a)
			var col:=hair.lerp(strand,.33*(i%3))
			b.oval(Vector3(x,y,z),Vector3(.062,.06,.062),col,Vector3.ZERO,11,7)
			if not far:
				var p:=[]
				var r:=[]
				for j in 12:
					var angle:=float(j)*PI/4.7
					var radius:=.052-.023*float(j)/11.
					var offset:=Vector3(radius*cos(a)*sin(angle),radius*cos(angle),-radius*sin(a)*sin(angle))
					p.append(Vector3(x+.043*sin(a),y,z+.043*cos(a))+offset)
					r.append(.012+.006*sin(.95*angle))
				b.tube(p,r,col.lerp(root,.26),6)

func finish_hair(b,wide:float)->void:
	var strand:=hair.lerp(Color("f0c99d"),.10)
	var vol:=wide+.011
	var side:=1. if style==1 else -1.
	if style==3 and not far:
		for j in 6:
			var theta:=float(j)*TAU/6.
			b.oval(Vector3(.069*sin(theta),1.746+.019*sin(theta*2.),-.044+.066*cos(theta)),Vector3(.073,.073,.073),hair.lerp(strand,.24*(j%3)),Vector3.ZERO,12,8)
	if style!=3:
		for j in (2 if far else 5):
			var u:float=j/4.
			var fringe:=hair.lerp(strand,.28+.21*(j%4))
			var x:=.127+.012*u
			lock_mesh(b,[Vector3(-.083*side,1.732+.034*u,.097-.058*u),Vector3(-.03*side,1.77+.082*u,.207-.115*u),Vector3(.097*side,1.65+.19*u,.16-.125*u),Vector3(x*side,1.626+.072*u,.046-.062*u)],.022+u*.012,fringe,8)
			if j==0:
				lock_mesh(b,[Vector3(-.057*side,1.744,.116),Vector3(-.008*side,1.741,.177),Vector3(.041*side,1.667,.157),Vector3(.096*side,1.664,.107)],.015,strand)
		if not far:
			for j in 9:
				var theta:float=(float(j)/8.-.5)*PI
				var x:=sin(theta)
				var z:=cos(theta)
				var col:=hair.lerp(strand,.18*(j%4))
				lock_mesh(b,[Vector3(.024*x,1.778,-.056),Vector3(vol*.84*x,1.873,-.035-.166*z),Vector3(vol*1.235*x,1.672,-.034-.21*z),Vector3(vol*.79*x,1.579-.05*z,-.043-.086*z)],.031,col)

func jacket(t)->void:
	var edging:=trim.lightened(.08)
	var lower:=.814 if outfit==0 else .846
	var hips:=waist+(.076 if outfit==1 else .113)
	t.loft([[lower,0,0,hips,.131 if outfit==1 else .204,dark],[lower+.022,0,.002,hips,.134 if outfit==1 else .206,trim],[lower+.032,0,.002,hips,.131 if outfit==1 else .205,cloth],
	[.97,0,.002,waist+.036,.132,cloth],[1.041,0,0,waist,.119,dark],
	[1.141,0,-.002,waist+.016,.13,cloth],[1.267,0,.011,width,.153,cloth.lightened(.044)],
	[1.355,0,.003,shoulder,.129,cloth],[1.411,0,0,width-.026,.113,cloth],[1.441,0,0,.079,.084,dark]],24)
	t.tube([Vector3(0,1.399,0),Vector3(0,1.533,0)],[.073,.066],skin,16)
	t.loft([[.976,0,0,waist+.052,.146,HIDE.darkened(.4)],[.986,0,0,waist+.052,.147,HIDE],[1.043,0,0,waist+.032,.14,HIDE],[1.052,0,0,waist+.034,.137,HIDE.lightened(.16)]],22)
	if outfit==1:
		t.loft([[.817,0,.119,hips,.114,HIDE.darkened(.35)],[.836,0,.117,hips,.11,HIDE],[.986,0,.081,waist+.038,.075,HIDE],[1.054,0,.071,waist+.025,.076,HIDE.darkened(.165)],[1.243,0,.134,.112,.041,HIDE],[1.343,0,.113,.108,.043,HIDE.lightened(.104)]])
		for d in [-1.,1.]:
			t.tube([Vector3(.128*d,1.385,-.082),Vector3(.118*d,1.431,.038),Vector3(.082*d,1.37,.136),Vector3(.076*d,1.337,.148)],.019,HIDE)
			t.oval(Vector3(.066*d,1.322,.159),Vector3(.011,.011,.008),GOLD)
		t.oval(Vector3(-.044,.913,.196),Vector3(.085,.061,.019),HIDE.darkened(.21))
		t.tube([Vector3(-.121,.933,.212),Vector3(.043,.933,.212)],.005,trim)
	else:
		t.tube([Vector3(0,lower+.022,.196),Vector3(0,.972,.14),Vector3(0,1.044,.124),Vector3(0,1.144,.13),Vector3(0,1.26,.162),Vector3(0,1.38,.13)],[.018,.016,.014,.014,.015,.018],dark)
		if outfit==2:
			for d in [-1.,1.]:
				t.tube([Vector3(.112*d,1.391,.109),Vector3(.119*d,1.29,.136),Vector3(.103*d,1.197,.122),Vector3(.091*d,1.056,.106)],[.013,.018,.016,.01],trim)
				for j in (2 if far else 4):
					var y:=1.108+.068*j
					t.tube([Vector3(.099*d,y+.034,.119+.009*j),Vector3(.057*d,y,.127+.011*j),Vector3(0.,y,.14+.013*j)],[.012,.011,.004],trim,6)
		else:
			t.tube([Vector3(-.164,1.425,.038),Vector3(-.133,1.334,.122),Vector3(-.04,1.228,.161),Vector3(.049,1.129,.134),Vector3(.135,1.047,.096)],.032,HIDE,10,.56)
			t.oval(Vector3(-.071,1.263,.169),Vector3(.025,.027,.014),GOLD)
	t.oval(Vector3(0,1.012,.159),Vector3(.049,.038,.019),GOLD)
	t.oval(Vector3(0,1.012,.175),Vector3(.03,.022,.007),HIDE)
	t.oval(Vector3(.177, .971,.073),Vector3(.082,.083,.061),HIDE)
	t.oval(Vector3(.175,1.003,.109),Vector3(.069,.043,.033),HIDE.lightened(.102))
	t.oval(Vector3(.172,.984,.145),Vector3(.01,.013,.008),GOLD)
	if outfit==0 and design.climate=="temperate":
		t.loft([[1.294,0,.074,.147,.117,dark],[1.342,0,.017,shoulder+.044,.186,trim.darkened(.18)],[1.412,0,0,shoulder+.051,.162,trim],[1.477,0,0,.113,.13,edging],[1.484,0,0,.107,.116,trim]])
		if not far:
			for j in 3:
				t.tube([Vector3(-shoulder,1.413+j*.01,.03),Vector3(-.127,1.383+j*.026,.157),Vector3(-.025,1.338+j*.034,.199-.012*j),Vector3(.094,1.341+j*.026,.181-.015*j),Vector3(shoulder,1.406,.067)],[.017,.02,.018,.014,.006],edging.darkened(.068*j))
			t.oval(Vector3(.154,1.385,.141),Vector3(.041,.045,.02),GOLD)
			t.oval(Vector3(.154,1.385,.157),Vector3(.024,.031,.013),cloth)
	else:
		t.tube([Vector3(0,1.382,.003),Vector3(0,1.415,.002),Vector3(0,1.463,.002)],[.151,.14,.108],LINEN if outfit==1 else dark,18,.91)
		t.tube([Vector3(0,1.45,.002),Vector3(0,1.468,.002)],[.118,.114],trim,18,.92)
	if far:return
	for d in [-1.,1.]:
		for j in 4:
			var a:float=.49+d*.126+j*.462
			t.oval(Vector3(sin(a)*(waist+.052)*d,1.015,.15*cos(a)),Vector3(.007,.007,.007),GOLD,Vector3.ZERO,7,5)
		for j in (0 if outfit==1 else 3):
			var s:=.311+.46*j
			t.tube([Vector3(d*hips*sin(s),lower+.035,.205*cos(s)),Vector3(d*(waist+.04)*sin(s),.945,.135*cos(s))],[.008,.002],dark,6)
	for j in 4:
		if outfit!=1:t.oval(Vector3(.0,1.105+j*.062,.151+.01*j),Vector3(.012,.012,.008),GOLD,Vector3.ZERO,8,6)

# Small details are rigidly attached to the appropriate cloth panel.
func tailoring(t)->void:
	var contrast:=cloth.lerp(trim,.55)
	var leather:=HIDE.lerp(cloth,.17)
	var inset:=GOLD.lerp(trim,.43)
	# A wider back panel keeps the seat covered on long strides.
	t.loft([[.85,0,-.071,.175,.091,dark],[.976,0,-.015,waist+.022,.121,cloth],[1.026,0,-.01,waist+.022,.122,cloth]],16)
	if far:return
	if outfit==1:
		# Folded scarf, rounded apron edge, tools in a stitched breast pocket.
		t.tube([Vector3(-.14,1.441,.012),Vector3(-.074,1.428,.121),Vector3(.003,1.384,.151),Vector3(.114,1.44,.072)],[.018,.032,.031,.016],cloth,9,.76)
		t.oval(Vector3(.028,1.396,.158),Vector3(.03,.022,.021),dark)
		for d in [-1.,1.]:
			t.tube([Vector3(.023,1.395,.16),Vector3(.024+.021*d,1.358,.162),Vector3(.05+.03*d,1.315,.17)],[.018,.021,.005],cloth.lightened(.05),8,.48)
			t.tube([Vector3(.107*d,1.33,.128),Vector3(.109*d,1.223,.139),Vector3((waist+.017)*d,1.044,.101),Vector3((waist+.054)*d,.832,.153)],[.004,.003,.004,.006],HIDE.lightened(.22),6)
		t.oval(Vector3(.033,1.21,.161),Vector3(.061,.047,.021),HIDE.darkened(.24))
		t.tube([Vector3(-.028,1.239,.172),Vector3(.086,1.239,.172)],.006,HIDE.lightened(.21))
		for j in 3:
			var x:=.015+j*.021
			t.tube([Vector3(x,1.221,.16),Vector3(x+.006,1.274+.011*(j%2),.168) ],.007,trim if j==1 else LINEN,7)
			t.oval(Vector3(x+.006,1.278+.011*(j%2),.168),Vector3(.007,.009,.007),GOLD,Vector3.ZERO,7,5)
		for j in 7:
			t.tube([Vector3(-.115+.022*j,.927,.211),Vector3(-.106+.022*j,.927,.211)],.0018,LINEN,5)
	elif outfit==2:
		# Split lapels, stitched side vents and a quatrefoil under the chin.
		for d in [-1.,1.]:
			t.tube([Vector3(.148*d,1.404,.003),Vector3(.09*d,1.424,.1),Vector3(.06*d,1.39,.131),Vector3(0,1.349,.153)],[.017,.026,.023,.009],dark,9,.49)
			t.tube([Vector3(.093*d,1.428,.091),Vector3(.055*d,1.396,.137),Vector3(0,1.356,.159)],[.006,.005,.005],inset,6)
			t.tube([Vector3(.17*d,.875,.16),Vector3(.141*d,.916,.134),Vector3(.114*d,.977,.12)],[.006,.005,.002],contrast,7)
		for i in 4:
			var a:=PI*.5*i+.785
			t.oval(Vector3(.011*sin(a),1.379+.011*cos(a),.154),Vector3(.009,.009,.006),GOLD,Vector3.ZERO,8,4)
		t.oval(Vector3(0,1.379,.16),Vector3(.01,.01,.006),cloth.lightened(.16),Vector3.ZERO,9,6)
	else:
		if design.climate!="temperate":return
		# Short, asymmetric shawl fringe and a shoulder pin.
		for i in 8:
			var x:=.048+i*.015
			var y:=1.333+.021*sin(.38*i)
			var z:=.208-.005*i-.0008*i*i
			t.tube([Vector3(x,y,z),Vector3(x+.007,y-.022-.006*(i%2),z-.003)],[.006,.002],trim.lerp(cloth,.18),6)
		for i in 6:
			var a:=TAU*i/6.
			t.oval(Vector3(.154+.027*sin(a),1.385+.031*cos(a),.157),Vector3(.004,.004,.004),LINEN,Vector3.ZERO,6,4)
			var q:float=i/5.
			var point:=Vector3(-.068+.122*q,1.269-.142*q,.184-.029*q)
			t.tube([point,point+Vector3(.013,-.012,-.003)],.0019,LINEN,6)
	# Folded belt, stitched pouch and hanging strap break up the waist.
	t.tube([Vector3(.086,1.037,.134),Vector3(.078,.976,.14),Vector3(.083,.923,.164)],[.018,.017,.013],leather,8,.65)
	t.oval(Vector3(.084,.923,.16),Vector3(.017,.015,.008),inset,Vector3.ZERO,9,5)
	t.tube([Vector3(.113,.998,.12),Vector3(.171,.963,.136),Vector3(.228,.988,.122)],.0046,HIDE.darkened(.45),6)
	for i in 6:
		var s:=float(i)/5.
		var p:=Vector3(.117+.098*s,.999-.028*sin(s*PI),.122+.016*sin(s*PI))
		t.tube([p,p+Vector3(.009,0,0)],.0017,LINEN,5)

func arm(ctx,d:float,s:String)->void:
	var x:=d*shoulder
	var e:=x+.084*d
	var w:=e+.058*d
	var b=ctx.add("Upper"+s,"Chest",Vector3(x,1.339,.0))
	var sleeve:=LINEN if outfit==1 else cloth
	b.loft([[1.037,e,.011,.06,.065,dark],[1.079,e,.012,.063,.071,sleeve],[1.213,e-.04*d,-.013,.08,.08,sleeve],
	[1.323,x,-.003,.09,.095,sleeve],[1.397,x,.0,.072,.077,sleeve],[1.42,x-.024*d,.0,.04,.044,dark]],14)
	b.tube([Vector3(e,1.067,.011),Vector3(e-.006*d,1.087,.01)],[.077,.077],trim,14)
	if outfit==2 and design.climate!="wet":
		b.oval(Vector3(x+.032*d,1.344,.004),Vector3(.105,.099,.111),dark)
		b.tube([Vector3(x+.045*d,1.297,.004),Vector3(x+.041*d,1.325,.004)],[.104,.112],trim,14)
	if not far:
		# Gathered cloth above the elbow.
		for j in 2:
			var u:=1.116+.026*j
			b.tube([Vector3(e-.009*d,u,-.01),Vector3(e-.017*d,u+.011,-.014)],[.072+.004*j,.073+.004*j],sleeve.lerp(dark,.12+.17*j),12)
		b.oval(Vector3(e,1.062,.009),Vector3(.061,.068,.064),sleeve,Vector3.ZERO,10,7)
		if outfit==2 and design.climate!="wet":
			b.oval(Vector3(x+.065*d,1.343,.105),Vector3(.017,.017,.007),GOLD,Vector3.ZERO,9,6)
	var f=ctx.add("Lower"+s,"Upper"+s,Vector3(e,1.061,.012))
	var cuff:Color=HIDE if outfit!=1 else trim
	f.loft([[.788,w,.055,.043,.043,skin],[.85,w-.008*d,.048,.045,.051,skin],[.995,e+.019*d,.019,.067,.067,skin if outfit==1 else sleeve],[1.072,e,.012,.06,.062,sleeve],[1.103,e,.008,.038,.046,sleeve]],14)
	if design.climate in ["wet","cold"]:
		pass
	elif outfit!=1:
		f.tube([Vector3(w,.834,.053),Vector3(e+.015*d,.996,.018)],[.056,.074],cuff,12)
		for u in [.866,.96]:
			f.tube([Vector3(w-d*(u-.834)*.27,u,.053-.22*(u-.834)),Vector3(w-d*(u-.834)*.27,u+.015,.05-.22*(u-.834))],.059+(u-.84)*.128,trim,12)
	else:
		f.tube([Vector3(w,.837,.049),Vector3(w,.86,.043)],[.051,.053],HIDE,12)
		f.tube([Vector3(e+.011*d,.976,.017),Vector3(e,1.04,.01)],[.079,.077],LINEN,12)
	if not far and outfit!=1 and design.climate=="temperate":
		for j in 3:
			var u:=.87+.04*j
			f.oval(Vector3(w-.012*j*d,u,.105-.003*j),Vector3(.005,.007,.005),GOLD,Vector3.ZERO,6,5)
	design.cuff(self,f,d,w,e)
	var h=ctx.add("Hand"+s,"Lower"+s,Vector3(w,.806,.055))
	h.oval(Vector3(w,.754,.071),Vector3(.041,.073,.053),skin,Vector3(-.32,0,-.06*d))
	h.oval(Vector3(w-.019*d,.763,.114),Vector3(.027,.043,.019),skin,Vector3(.19,0,-.143*d))
	if not far:
		for j in 4:
			h.oval(Vector3(w-.005*d,.713+.009*absf(1.-j),.051+.021*j),Vector3(.028,.036,.012),skin,Vector3(.0,.0,-.31*d),7,5)

func leg(ctx,d:float,s:String)->void:
	var x:=.113*d
	var boot:=HIDE.darkened(.18)
	var b=ctx.add("Thigh"+s,"Hip",Vector3(x,.892,0))
	b.tube([Vector3(x,.45,0),Vector3(x,.53,0),Vector3(x,.704,0),Vector3(x,.904,0)],[.073,.084,.103,.083],pants,16,1.12)
	if not far:b.oval(Vector3(x,.48,.002),Vector3(.073,.071,.074),pants,Vector3.ZERO,11,7)
	var k=ctx.add("Shin"+s,"Thigh"+s,Vector3(x,.48,0))
	k.loft([[.074,x,0,.067,.075,boot],[.142,x,0,.071,.074,boot],[.315,x,-.007,.083,.089,HIDE],[.401,x,0,.084,.087,HIDE],[.417,x,0,.081,.087,pants],[.505,x,0,.078,.084,pants],[.535,x,0,.066,.059,pants]],14)
	k.tube([Vector3(x,.353,.0),Vector3(x,.41,.0)],[.09,.098],boot,14)
	k.tube([Vector3(x,.39,.0),Vector3(x,.404,.0)],.098,trim,14)
	if not far:
		for j in 3:
			var y:=.19+.048*j
			k.tube([Vector3(x-.036,y-.01,.064),Vector3(x,y+.005,.081),Vector3(x+.036,y+.019,.064)],.0056,trim,6)
			k.tube([Vector3(x+.036,y-.01,.064),Vector3(x,y+.005,.081),Vector3(x-.036,y+.019,.064)],.0056,trim,6)
	var f=ctx.add("Foot"+s,"Shin"+s,Vector3(x,.096,0))
	f.loft([[0,x,.038,.075,.123,DARK],[.029,x,.041,.08,.136,DARK],[.041,x,.044,.078,.139,HIDE],[.084,x,.048,.075,.131,boot],[.118,x,.014,.067,.088,boot],[.16,x,.001,.056,.065,HIDE]],16)
	f.tube([Vector3(x,.132,0),Vector3(x,.151,0)],.076,boot,14)

func animate(ctx)->void:
	for moving in [false,true]:
		var anim:Animation=ctx.clip("walk" if moving else "idle",(.92 if not child else .74) if moving else 3.64)
		var pulse:=func(q):return .008*sin(TAU*q*2.-.42) if moving else .0024*cos(TAU*q)
		ctx.animate(anim,"Hip",func(q):return Vector3(0,(-.042 if moving else -.004)+pulse.call(q),0),true)
		ctx.animate(anim,"Chest",func(q):return Vector3((.084 if senior else .024)+(.046 if moving else 0.)+.012*sin(TAU*q),(.118 if moving else .021)*sin(TAU*q),.019*cos(TAU*q)))
		ctx.animate(anim,"Head",func(q):return Vector3(-.037+(.013 if moving else .025)*cos(TAU*q),(-.084 if moving else .147)*sin(TAU*q-.3),.028*sin(TAU*q)))
		for i in 2:
			var d:=2.*i-1.
			var s:="R" if i==0 else "L"
			ctx.animate(anim,"Upper"+s,func(q):return Vector3((.384*d*cos(TAU*q) if moving else -.027)+.034*sin(TAU*q),0.,d*.023*cos(TAU*q)))
			ctx.animate(anim,"Lower"+s,func(q):return Vector3(-.173+.059*d*sin(TAU*q),0,0))
			var gait:=func(q):return ctx.cycle(fposmod(q+.5*i,1.),.796+(-.042 if moving else -.004)+pulse.call(q),.188 if moving else .0,.412,.384,.071 if moving else 0.,1.)
			for j in 3:
				ctx.animate(anim,["Thigh","Shin","Foot"][j]+s,func(q):return Vector3(gait.call(q)[j],0,0),false,48)
	ctx.root.set_meta("base_stride",.376/.58)

func prepare(ctx)->void:
	child=ctx.stage=="child"
	senior=ctx.stage=="elder"
	female=ctx.row.sex=="f"
	sylvan=ctx.row.species=="sylvan"
	far=ctx.far
	skin=ctx.skin
	hair=ctx.hair.lerp(Color("dbd5c9"),.44) if senior else ctx.hair
	cloth=ctx.cloth
	trim=ctx.accent
	dark=cloth.darkened(.315)
	pants=cloth.lerp(DARK,.66)
	style=int(ctx.row.hair_style)%4
	outfit=int(ctx.row.outfit)%3
	variant=ctx.variant
	preset=clampi(int(ctx.row.get("face_style",absi((str(ctx.row.id)+"/shape").hash())%4)),0,3)
	years=clampf((float(ctx.row.get("age",30))-35.)/41.,0.,1.) if not child else 0.
	face_mark=variant%3
	eye=[Color("365454"),Color("7d5039"),Color("43668a"),Color("6c7946")][(variant/5)%4]
	width=.208 if not female else .181
	shoulder=.222 if not female else .198
	waist=.162 if not female else .144
	if child:
		width=.171
		shoulder=.184
		waist=.148
	# Silhouette varies without moving the limb anchors.
	var build:=float(ctx.row.body)-1.
	width+=clampf(.012*((variant/3)%4-1)+.029*build,-.016,.016)
	waist+=clampf(.004*((variant/7)%4-1)+.035*build+.009*years,-.01,.018)
	design.prepare(self,ctx)
	ctx.add("Hip","",Vector3(0,.892,0))
	ctx.add("Chest","Hip",Vector3(0,1.035,0))
	ctx.add("Head","Chest",Vector3(0,1.483,0))

# One authoring path for immediate construction and bounded main-thread assembly.
# Consume a phase at most once and keep this instance per active build.
func step(ctx,phase:int)->bool:
	if phase==0:
		prepare(ctx)
		return false
	var chest=ctx.parts.Chest
	var face=ctx.parts.Head
	match phase:
		1:jacket(chest)
		2:tailoring(chest)
		3:design.mantle(self,chest)
		4:head(face)
		5:eyes(face,-1.,INK,shade_under)
		6:eyes(face,1.,INK,shade_under)
		7:mouth_and_beard(face)
		8:coiffure(face,brow_width)
		9,10:style_hair(face,brow_width,phase-9)
		11:finish_hair(face,brow_width)
		12,13:design.temple(self,face,-1. if phase==12 else 1.)
		14:design.features(self,face)
		15:
			var scale:=Vector3.ONE
			if child:scale*=lerpf(1.225,1.115,clampf(float(ctx.row.get("age",10))*.052,0.,1.))
			if design.kind=="dwarf":
				# Counteract vertical flattening on the head only.
				scale*=Vector3(.896,1.177,.896)
				var normals:PackedVector3Array=face.no
				var inverse:=scale.inverse()
				for i in normals.size():normals[i]=(normals[i]*inverse).normalized()
				face.no=normals
			if scale!=Vector3.ONE:face.v=Transform3D(Basis.IDENTITY.scaled(scale),Vector3.ZERO)*face.v
		16:arm(ctx,-1.,"R")
		17:leg(ctx,-1.,"R")
		18:arm(ctx,1.,"L")
		19:leg(ctx,1.,"L")
		20:design.tail(self,ctx.parts.Hip)
		ANIMATE:
			animate(ctx)
			return true
	return false

func draw(ctx)->void:
	for phase in ANIMATE+1:
		if step(ctx,phase):break
