extends SceneTree
# Truth table, 4-actor decision load, release and explicit-off checks.
const Provider=preload("res://life/provider.gd")
const FLAGS:=["animal","away","carrying","known","herd_ready","supplies"]
const MASTERS:=["farming","forestry","processor","hunting","animal_husbandry","other"]
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,what:String):
	if not ok:
		if failures<5:printerr(what)
		failures+=1
func run():
	var source:=Node.new()
	root.add_child(source)
	var rows:=[{"id":"worker"},{"id":"hunter"},{"id":"shepherd"},{"id":"ewe"}]
	var driver=Provider.new()
	var requested:bool="--native" in OS.get_cmdline_user_args()
	var eligible:=requested and ClassDB.class_exists("BehaviorTree") and ResourceLoader.exists("res://life/tree.gd")
	var start:=Time.get_ticks_usec()
	var on:=driver.start(source,rows,requested)
	var init_us:=Time.get_ticks_usec()-start
	check(on==eligible and driver.native_enabled==on,"Mount")
	var reference=Provider.new()
	check(not reference.start(source,rows,false),"Default mode")
	var cases:=[]
	for master in MASTERS:
		for mask in 64:
			var s:={}
			for j in FLAGS.size():s[FLAGS[j]]=bool(mask&(1<<j))
			var id:String=rows[(mask%4)].id
			var action=driver.choose(id,master,s)
			check(action==reference.choose(id,master,s),"Rule parity")
			cases.append(action)
	var expect=driver.diagnostics()
	if on:
		check(expect.branches.size()==13 and expect.transitions>0 and expect.updates==384,"Priority graph coverage")
	var streams:=[]
	for k in 16:
		streams.append([
			{"carrying":k%4==1,"supplies":k%4!=3},
			{"known":k%4<2},
			{"herd_ready":k%3==0},
			{"animal":true,"away":k%5==1,"supplies":k%4<2}
		])
	var samples:=[]
	var jobs:=["farming","hunting","animal_husbandry",""]
	var result:=[]
	result.resize(4)
	var counts:={}
	for j in 2280:
		var s=streams[j%16]
		start=Time.get_ticks_usec()
		for i in 4:result[i]=driver.choose(rows[i].id,jobs[i],s[i])
		var dt:=Time.get_ticks_usec()-start
		if j>=240:samples.append(dt)
		for i in 4:
			var act:String=result[i]
			check(act==reference.choose(rows[i].id,jobs[i],s[i]),"Load parity")
			counts[act]=counts.get(act,0)+1
	check(driver.recoveries==0,"Unexpected recovery")
	check(driver.native_calls==(9504 if on else 0) and driver.fallback_calls==(0 if on else 9504),"Backend counters")
	var report={"native":on,"calls":driver.native_calls,"startup_us":init_us,"samples_us":samples,"cases":cases.size(),"decisions":counts,"signature":JSON.stringify([cases,counts]).sha256_text(),"details":driver.diagnostics()}
	if on:
		check(driver.choose("absent","hunting",{"known":true})=="track" and driver.recoveries==1,"Recovery")
	check(not driver.start(source,rows,false) and source.get_child_count()==0,"Live off")
	check(driver.choose("worker","farming",{"supplies":true})=="harvest" and driver.native_calls==0,"Live off control")
	check(driver.start(source,rows,requested)==on,"Re-enable")
	var state:={"animal":true,"away":true,"supplies":true}
	check(driver.choose("ewe","",state)=="follow" and state=={"animal":true,"away":true,"supplies":true},"State isolation")
	driver.close()
	driver.close()
	check(source.get_child_count()==0,"Cleanup")
	reference.close()
	source.free()
	report.failures=failures
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			var path=a.trim_prefix("--out=")
			if not path.is_absolute_path() or FileAccess.file_exists(path):quit(2);return
			var out=FileAccess.open(path,FileAccess.WRITE)
			if not out:quit(3);return
			out.store_string(JSON.stringify(report))
			out.close()
	samples.sort()
	print("Provider native ",on," · 384 states · 240 warm-up + 2040 samples · p50/p95/peak µs ",samples[1019]," / ",samples[1937]," / ",samples[-1]," · errors ",failures)
	print("Branch diagnostics ",report.details)
	quit(1 if failures>0 else 0)
