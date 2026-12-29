extends SceneTree
# Run from the project directory. Put user options AFTER the second "--".
const Generator=preload("res://core/generator.gd")
const USAGE:="godot --headless --script res://core/bulk.gd -- --out ABSOLUT [--count 5000] [--seed 84] [--config DATEI] [--animals 2]"

func stop(why: String) -> void:
	printerr(why,"\n",USAGE)
	quit(2)

func _initialize() -> void:
	var opts:={"count":"5000","seed":"84","out":"","config":"","animals":"0"}
	var args:=OS.get_cmdline_user_args()
	if args.has("--help"):
		print(USAGE)
		quit()
		return
	if args.size()%2!=0:
		stop("Fehlender Wert")
		return
	var seen:={}
	for j in range(0,args.size(),2):
		var key:=args[j].trim_prefix("--")
		if not args[j].begins_with("--") or not opts.has(key) or seen.has(key):
			stop("Unbekannte oder doppelte Option "+key)
			return
		seen[key]=true
		opts[key]=args[j+1]
	for key in ["count","seed","animals"]:
		if not opts[key].is_valid_int() or opts[key].length()>11:
			stop("Ganzzahl erwartet für "+key)
			return
	if not opts.out.is_absolute_path():
		stop("Absoluter Ausgabeordner erforderlich")
		return
	var n:=int(opts.count)
	var per_kind:=int(opts.animals)
	var seed_value:=int(opts.seed)
	if n<0 or per_kind<0 or n+3*per_kind>100000 or n+3*per_kind==0 or absi(seed_value)>2147483647:
		stop("Seed oder Anzahl ungültig")
		return
	var gen:=Generator.new()
	if opts.config!="" and not gen.load_config(opts.config):
		stop(gen.error)
		return
	var tick:=Time.get_ticks_usec()
	var rows:=gen.generate(n,seed_value)
	for kind in Generator.ANIMAL:
		for i in per_kind:
			rows.append(gen.animal(kind,i,seed_value))
	var generated:=Time.get_ticks_usec()
	if rows.size()!=n+3*per_kind or not gen.save_batch(rows,opts.out):
		stop(gen.error)
		return
	var wrote:=Time.get_ticks_usec()
	print("OK · ",n," Personen · ",3*per_kind," Tiere · Seed ",seed_value)
	print("Generieren %.1f ms · Prüfen und Schreiben %.1f ms"%[(generated-tick)/1000.,(wrote-generated)/1000.])
	print("SHA-256 JSON · ",FileAccess.get_sha256(opts.out.path_join("population.json")))
	quit()
