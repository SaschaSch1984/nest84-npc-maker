extends SceneTree
# Spot-check translations in the real main scene, with no imported assets.
# Widths come from the default Godot theme. Font metrics may differ by device.
var widths={}
var over={}
var failures=0
var count=0
func inspect_controls(view):
	for key in view.widgets:
		var w=view.widgets[key]
		if not (w is Label or w is Button) or not w.visible:continue
		for txt in w.text.split("\n"):
			var id=key+"|"+txt
			if widths.has(id):continue
			var font=w.get_theme_font("font")
			var font_size=w.get_theme_font_size("font_size")
			var width=font.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
			var left=width-w.size.x
			widths[id]=width
			count+=1
			if left>0.0:
				if not over.has(key) or left>over[key].pixel_excess:
					over[key]={"text":txt,"width":width,"pixel_excess":left}
func _initialize():call_deferred("run")
func run():
	var scene=preload("res://life/main.tscn")
	var messages=preload("res://i18n/yard.gd").MESSAGES
	if messages.en.keys()!=messages.de.keys():failures+=1
	for key in messages.en:
		if messages.en[key] is Dictionary and messages.en[key].keys()!=messages.de[key].keys():failures+=1
	for language in ["en","de","fr","de_DE","en_GB"]:
		TranslationServer.set_locale(language)
		var view=scene.instantiate()
		root.add_child(view)
		view.set_process(false)
		view.inspect=true
		var text="Sichern" if language.begins_with("de") else "Save"
		if view.widgets.save.text!=text:failures+=1
		var q=0
		while view.loading and q<500:
			view._process(0.)
			q+=1
		inspect_controls(view)
		view._toggle()
		inspect_controls(view)
		view._toggle()
		if language in ["en","de"]:
			for k in range(170):
				view.model.advance(30)
				for i in 14:
					view.selection=i
					view._refresh()
					inspect_controls(view)
				if k==11:
					view.snooze=true
					view._refresh()
					inspect_controls(view)
					view.snooze=false
					view._select_offer(2)
			if view.model.actions!=249 or view.loading or not over.is_empty():failures+=1
			print("YARD ",language," ",count," unique control/line pairs   overflow ",JSON.stringify(over))
			count=0
			widths.clear()
			over.clear()
		view.free()
	print("Locale failures ",failures)
	quit(int(failures>0))
