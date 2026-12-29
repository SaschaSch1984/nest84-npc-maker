extends RefCounted
## Neue Exportmappe. Bereits vorhandene Dateien werden nie überschrieben.
const FILES:=["population.json","population.csv","population.tres","manifest.json"]

static func clean(s: String) -> bool:
	if s.is_empty(): return true
	if s.strip_edges()!=s or s.length()>128 or s.left(1) in ["=","@","+","-","＝","＠","＋","－"]:
		return false
	for i in s.length():
		if s.unicode_at(i)<32 or s.unicode_at(i)==127:
			return false
	return true

static func _text(path: String, data: String) -> bool:
	var f:=FileAccess.open(path,FileAccess.WRITE)
	if not f:return false
	f.store_string(data+"\n")
	f.flush()
	var ok:=f.get_error()==OK
	f.close()
	return ok

static func _csv(rows: Array, path: String) -> bool:
	var f:=FileAccess.open(path,FileAccess.WRITE)
	if not f:return false
	var keys: Array=[]
	for k in rows[0]:keys.append(str(k))
	keys.sort()
	keys.erase("id")
	keys.push_front("id")
	var fields:=PackedStringArray(keys)
	f.store_csv_line(fields,";")
	for row in rows:
		if row.size()!=keys.size():return false
		for j in keys.size():
			var key: String=keys[j]
			if not row.has(key):return false
			fields[j]=str(row[key])
		f.store_csv_line(fields,";")
	f.flush()
	var ok:=f.get_error()==OK
	f.close()
	return ok

static func _stage(rows: Array, dir: String, cfg: Dictionary) -> bool:
	if not _text(dir.path_join(FILES[0]), JSON.stringify(rows)):return false
	if not _csv(rows,dir.path_join(FILES[1])):return false
	var r:=Resource.new()
	r.set_meta("schema_version", rows[0].schema_version)
	r.set_meta("rows", rows)
	if ResourceSaver.save(r,dir.path_join(FILES[2]))!=OK:return false
	var hashes:={}
	for key in FILES.slice(0,3):
		hashes[key]=FileAccess.get_sha256(dir.path_join(key))
		if hashes[key].is_empty():return false
	var manifest:={"schema_version":rows[0].schema_version,"count":rows.size(),"configuration":cfg,"sha256":hashes}
	return _text(dir.path_join(FILES[3]),JSON.stringify(manifest,"  "))

static func write(rows: Array, target: String,cfg: Dictionary) -> String:
	if not target.is_absolute_path():return "Absoluter Ausgabeordner erforderlich"
	target=ProjectSettings.globalize_path(target).simplify_path().trim_suffix("/")
	var existing:=DirAccess.open(target)
	if existing and (not existing.get_files().is_empty() or not existing.get_directories().is_empty()):
		return "Ausgabeordner belegt"
	if FileAccess.file_exists(target):return "Ausgabeziel ist eine Datei"
	if existing:existing=null
	for row in rows:
		for key in row:
			if not (key is String or key is StringName) or not clean(str(key)) or not typeof(row[key]) in [TYPE_INT,TYPE_FLOAT,TYPE_STRING,TYPE_BOOL]:
				return "CSV benötigt flache, sichere Felder"
			if row[key] is String and not clean(row[key]):return "Unsicherer Textwert"
			if row[key] is float and not is_finite(row[key]):return "Nicht endliche Zahl"
	var stage:=target+".tmp-"+str(OS.get_process_id())+"-"+str(Time.get_ticks_usec())
	if DirAccess.dir_exists_absolute(stage) or DirAccess.make_dir_recursive_absolute(stage)!=OK:
		return "Kein Zugriff auf Ausgabepfad"
	if _stage(rows,stage,cfg) and DirAccess.rename_absolute(stage,target)==OK:
		return ""
	for filename in FILES:
		var file:=stage.path_join(filename)
		if FileAccess.file_exists(file):DirAccess.remove_absolute(file)
	DirAccess.remove_absolute(stage)
	return "Export konnte nicht vollständig geschrieben werden. Freien Zielpfad wählen."
