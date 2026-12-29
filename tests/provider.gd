extends SceneTree
# Generate a standalone rig locally. Never load a resource path from a row.
var failed:=0
func check(ok:bool):
    if not ok:failed+=1
func provide(row:Dictionary,lod:bool):
    row.hair="000000"
    var instance=preload("res://models/factory.gd").new().build_rig(row,lod)
    instance.set_meta("via_provider",true)
    return instance
func _initialize():
    call_deferred("run")
func run():
    var win=preload("res://ui/main.tscn").instantiate()
    root.add_child(win)
    var f=win.stage.factory
    f.set_provider("biped.v1",provide)
    check(win.row.rig_id=="biped.v1")
    var saved=win.row.duplicate(true)
    for lod in [false,true]:
        win.stage.rebuild(win.row,lod)
        var model=win.stage.body
        check(model.has_meta("via_provider") and model.get_meta("lod")==int(lod))
        check(saved==win.row and win.row.hair!="000000")
        win.stage.start_clip("walk")
        check(win.stage.player.current_animation=="walk")
    win.export_override=ProjectSettings.globalize_path("user://proof-"+str(Time.get_ticks_usec()))
    await process_frame
    await process_frame
    await win.write_out(false)
    var path=win.output_path
    if not path:
        print(win.widgets.seed.value,win.current_seed,win.widgets.subline.text,win.core.error)
        quit(3)
        return
    var m=load(path.path_join("model.scn")).instantiate()
    check(m.has_meta("via_provider") and m.get_meta("profile_id")==saved.id)
    m.free()
    if path.begins_with(win.export_override+"/"):
        for filename in ["model.scn","population.json","population.csv","population.tres","manifest.json"]:
            DirAccess.remove_absolute(path.path_join(filename))
        DirAccess.remove_absolute(path)
        DirAccess.remove_absolute(win.export_override)
    for provider in [func(_r,_l):return Node3D.new(), func(_r,_l):return null, Callable()]:
        f.set_provider("biped.v1",provider)
        var x=f.build(saved,false)
        check(x.has_meta("stride_m") and not x.has_meta("via_provider") and x.get_node("AnimationPlayer").has_animation("walk"))
        x.free()
    print("Zwei LOD, Profilisolation, Walk, Adapterexport, drei Rückfälle · Fehler ",failed)
    quit(1 if failed>0 else 0)
