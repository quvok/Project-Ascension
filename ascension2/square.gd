extends Node3D
const Story = preload("res://verdict.gd")
var story = Story.new()
var camera := Camera3D.new()
var ui := CanvasLayer.new()
var bar := Label.new()
var note := Label.new()
var dialog := PanelContainer.new()
var column := VBoxContainer.new()
var hero: Node3D
var whisper := Label.new()
var goal := Vector3(0,0,3.8)
var target := ""
var lamps := []
var people := {}
var tags := {}
var gong := Node3D.new()
var storm_light := DirectionalLight3D.new()
var audio := AudioStreamPlayer.new()
var flash := 0.0
var old_outcome := ""
var locations := {
	"mage":["Северин",-0.2,-1.7,"Mage"],
	"judge":["Судья",3.9,-2.5,"Barbarian"],
	"guard":["Страж",-3.7,-2.4,"Knight"],
	"witness":["Звонарь",-6.8,1.9,"Rogue_Hooded"],
	"ledger":["Архив",6.4,2.1,"table_long_decorated_A"],
	"bell":["Колокол",-6.1,-5.7,""],
	"arch":["Ворота",5.5,-5.8,"wall_arched"]
}

var crowd: Array[Node3D] = []
var rumors := [
	"«Лена боялась темноты. Почему её отец стоит и молчит?»",
	"«У судьи на перстне трещина. Проверь оттиск в архиве».",
	"«Не поднимай голову, когда звонит. Они считают лица».",
	"«Звонарь забил бы клин в колесо, да руки дрожат»."
]
var seen := -1
var next_whisper := 0.0

func murmurs(dt):
	if story.outcome != "":
		return
	next_whisper -= dt
	if next_whisper <= 0.0:
		next_whisper = 13.0
		seen = (seen + 1) % rumors.size()
		var speaker = crowd[(seen*3)%crowd.size()]
		var t = create_tween()
		t.tween_property(speaker,"rotation:y",speaker.rotation.y+.4,.5)
		t.tween_property(speaker,"rotation:y",speaker.rotation.y,.8)
		whisper.text = rumors[seen]
		whisper.modulate.a = 1
		create_tween().tween_property(whisper,"modulate:a",0.0,2.0).set_delay(6.0)

func reaction():
	whisper.text = ""
	for n in range(crowd.size()):
		var who = crowd[n]
		var to = who.position
		var forward = story.outcome in ["free","mercy"]
		to.z += (-1.6 if forward else .65) + .13 * (n%3)
		to.x *= .84 if forward else 1.09
		var tween = create_tween()
		tween.tween_interval(.08*n)
		tween.tween_property(who,"position",to,.85).set_trans(Tween.TRANS_SINE)
		tween.tween_property(who,"rotation:y",PI if forward else (PI/2 if n<4 else -PI/2),.45)

func block(pos: Vector3, size: Vector3, tint: String, parent: Node3D = self):
	var item = MeshInstance3D.new()
	item.mesh = BoxMesh.new()
	item.mesh.size = size
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(tint)
	item.material_override = mat
	parent.add_child(item)
	item.position = pos
	return item

const CAST={
	"Knight":["man","ranger","ad4541"],"Rogue":["man","ranger","49ad86"],
	"Mage":["woman","huntress","8274dc"],"Barbarian":["man","villager","d59a50","hair"],
	"Rogue_Hooded":["woman","huntress","7dadaa"],"Citizen":["woman","weaver","af724c","locks"],
	"Fisher":["man","villager","668bbd","hair"],"Scholar":["woman","weaver","ac6395","locks"]
}
func model(asset: String, pos: Vector3, height: float, turn := 0.0) -> Node3D:
	var root=Node3D.new()
	if CAST.has(asset):
		var definition=CAST[asset]
		for k in range(definition.size()):
			if k==2: continue
			var part=load("res://models/"+definition[k]+".glb").instantiate()
			if k==1:
				for mesh in part.find_children("*","MeshInstance3D",true,false):
					for i in range(mesh.mesh.get_surface_count()):
						var surface=mesh.get_active_material(i)
						if surface is StandardMaterial3D:
							var mat=surface.duplicate()
							mat.albedo_color=Color(definition[2]).lightened(.15)
							mesh.set_surface_override_material(i,mat)
			root.add_child(part)
		add_child(root)
		root.scale=Vector3.ONE*height/1.81
		root.position=pos
		root.rotation.y=turn
		root.set_meta("players",root.find_children("*","AnimationPlayer",true,false))
		animate(root,"Idle")
		return root
	add_child(root)
	var file="res://models/"+asset
	var part=load(file+(".tscn" if ResourceLoader.exists(file+".tscn") else ".glb")).instantiate()
	root.add_child(part)
	var bounds=AABB()
	var first=true
	for mesh in root.find_children("*","MeshInstance3D",true,false):
		var box=mesh.global_transform*mesh.get_aabb()
		bounds=box if first else bounds.merge(box)
		first=false
	var factor=height/maxf(.01,bounds.size.y)
	part.position-=Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
	root.scale=Vector3.ONE*factor
	root.rotation.y=turn
	root.position=pos
	return root

func animate(who,prefix):
	for ap in who.get_meta("players",[]):
		for clip in ap.get_animation_list():
			if clip.to_lower().begins_with(prefix.to_lower()):
				if ap.current_animation!=clip:
					ap.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
					ap.play(clip,.16)
				break

var floor_mats={}
func ground(pos,size,key,tint="ffffff"):
	var a=MeshInstance3D.new()
	a.mesh=BoxMesh.new()
	a.mesh.size=size
	a.position=pos
	if not floor_mats.has(key):
		var mat=StandardMaterial3D.new()
		mat.albedo_texture=load("res://models/T_"+key+"_BC.png")
		mat.uv1_triplanar=true
		mat.uv1_world_triplanar=true
		mat.uv1_scale=Vector3.ONE*.28
		mat.albedo_color=Color(tint)
		mat.roughness=.92
		floor_mats[key]=mat
	a.material_override=floor_mats[key]
	add_child(a)
	return a

func town():
	var env = WorldEnvironment.new()
	var atmosphere = Environment.new()
	atmosphere.background_mode = Environment.BG_COLOR
	atmosphere.background_color = Color("172331")
	atmosphere.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	atmosphere.ambient_light_color = Color("6981bb")
	atmosphere.ambient_light_energy = .42
	atmosphere.fog_enabled = true
	atmosphere.fog_density = .003
	atmosphere.fog_light_color = Color("536682")
	env.environment = atmosphere
	add_child(env)
	add_child(storm_light)
	storm_light.rotation_degrees = Vector3(-47,-38,0)
	storm_light.light_color = Color("b0c9ff")
	storm_light.shadow_enabled = true
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 15.7
	camera.position = Vector3(2,18,21)
	camera.look_at(Vector3(0,0,-1.25))
	block(Vector3(0,-.22,0),Vector3(45,.3,36),"242730")
	var rng = RandomNumberGenerator.new()
	rng.seed=123
	ground(Vector3(0,-.08,0),Vector3(42,.16,32),"VK_Cobble","c1c4cf")
	for i in range(-2,3):
		model(["Storehouse","CornerHouse","Chapel","MerchantHouse","GuardTower"][i+2],Vector3(i*6,0,-12),7 if i==0 else 5.3)
	for side in [-1,1]:
		for z in [-6,-2,2,6]:
			model("tree_single_B" if z<0 else "birch",Vector3(11*side,0,z),rng.randf_range(4.5,6.8))
		for z in [-3.6,3.3]:
			var torch = model("lamp",Vector3(side*2.35,0,z),2.25)
			lamps.append(torch)
			var light = OmniLight3D.new()
			add_child(light)
			light.position = Vector3(side*2.35,1.9,z)
			light.light_color = Color("ff812f")
			light.omni_range = 6.3
			light.light_energy = 2.7
			lamps.append(light)
		for n in range(4):
			crowd.append(model(["Fisher","Citizen","Barbarian","Scholar"][n],Vector3(side*(4+n*1.2),0,5+rng.randf()),1.68,PI+side*.6))
		model("banner_blue",Vector3(side*2,0,-5),3.6)
		model("pillar_decorated",Vector3(side*2,0,-5.5),4)
	block(Vector3(0,.15,-2.1),Vector3(4,.3,3.4),"392523")
	for i in range(-5,6):
		block(Vector3(i*.36,.32,-2.1),Vector3(.34,.08,3.4),"694333")
	block(Vector3(0,.09,-.22),Vector3(2,.18,.5),"8a6041")
	block(Vector3(0,.015,2.6),Vector3(1.9,.024,5.3),"732337")
	for x in [-.9,.9]:
		block(Vector3(x,.031,2.6),Vector3(.04,.01,5.3),"dfa45c")
	for id in locations:
		var record = locations[id]
		var pos = Vector3(record[1],.36 if id=="mage" else 0.0,record[2])
		if id=="bell":
			for side in [-1,1]:
				block(pos+Vector3(side,1.6,0),Vector3(.22,3.2,.3),"613f28")
			block(pos+Vector3(0,3.2,0),Vector3(2.5,.25,.3),"815233")
			add_child(gong)
			gong.position = pos+Vector3(0,3.1,0)
			for i in range(6):
				var drum = MeshInstance3D.new()
				drum.mesh = CylinderMesh.new()
				drum.mesh.top_radius = .29+.015*i*i
				drum.mesh.bottom_radius = .29+.015*(i+1)*(i+1)
				drum.mesh.height = .22
				var metal = StandardMaterial3D.new()
				metal.albedo_color = Color("e1a352")
				metal.metallic = .48
				drum.material_override = metal
				gong.add_child(drum)
				drum.position.y = -.25-i*.21
			continue
		people[id] = model(record[3],pos,3.3 if id=="arch" else (1.1 if id=="ledger" else 2.13),-.15*signf(pos.x))
	hero = model("Rogue",goal,1.91,PI)
	add_child(audio)
	var sound = AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = 22050
	var samples = PackedByteArray()
	samples.resize(44100*3)
	for i in range(66150):
		var t = float(i)/22050
		var wave = sin(TAU*196*t)+.55*sin(TAU*401*t)+.35*sin(TAU*583*t)
		samples.encode_s16(i*2,int(8500*wave*exp(-1.6*t)*minf(1,t*120)))
	sound.data = samples
	audio.stream = sound
func skin(color: String, edge: String, pad: int):
	var box = StyleBoxFlat.new()
	box.bg_color = Color(color)
	box.border_color = Color(edge)
	box.set_border_width_all(1)
	box.set_corner_radius_all(5)
	for side in [SIDE_BOTTOM,SIDE_LEFT,SIDE_RIGHT,SIDE_TOP]:
		box.set_content_margin(side,pad)
	return box

func button(title: String, callback: Callable, small := false):
	var b = Button.new()
	b.text = title
	b.add_theme_font_size_override("font_size",16 if small else 19)
	b.add_theme_color_override("font_color",Color("ffedce"))
	b.add_theme_stylebox_override("normal",skin("101923ed" if small else "22333e","937650",7 if small else 13))
	b.add_theme_stylebox_override("hover",skin("704327","ffcf7e",7 if small else 13))
	b.pressed.connect(callback)
	return b

func line(title: String, size: int, color: String):
	var label = Label.new()
	label.text = title
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",Color(color))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(label)

func panel(title: String, message: String):
	dialog.show()
	for child in column.get_children():
		column.remove_child(child)
		child.queue_free()
	line("Э Й Р А     /     Н О Ч Ь    П Р И Г О В О Р А",14,"c6ac7d")
	line(title,32,"ffdb99")
	line(message,20,"e2e4e6")
	dialog.reset_size()

func hud():
	add_child(ui)
	for label in [bar,note]:
		ui.add_child(label)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_stylebox_override("normal",skin("0b121bea","836640",13))
		label.add_theme_color_override("font_color",Color("ffdfaa"))
		label.add_theme_font_size_override("font_size",19)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.position = Vector2(425,16)
	bar.size.x = 590
	note.position = Vector2(120,739)
	note.size.x = 1200
	for id in locations:
		var record = locations[id]
		var b = button(record[0],approach.bind(id),true)
		ui.add_child(b)
		var p = camera.unproject_position(Vector3(record[1],3.7 if id in ["bell","arch"] else (3.25 if id=="mage" else 2.65),record[2]))
		b.reset_size()
		b.position = p-b.size*.5
		b.position.y = maxf(83,b.position.y)
		tags[id] = b
	ui.add_child(whisper)
	whisper.position = Vector2(220,686)
	whisper.size.x = 1000
	whisper.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	whisper.add_theme_font_size_override("font_size",19)
	whisper.add_theme_constant_override("outline_size",6)
	whisper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var journal = button("Дневник   J",diary,true)
	ui.add_child(journal)
	journal.position = Vector2(32,26)
	var skip = button("Дождаться звона",wait_prompt,true)
	ui.add_child(skip)
	skip.position = Vector2(1210,26)
	var center = CenterContainer.new()
	ui.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(dialog)
	dialog.custom_minimum_size.x = 690
	dialog.add_theme_stylebox_override("panel",skin("0b141dfc","bb955c",28))
	dialog.add_child(column)
	column.add_theme_constant_override("separation",12)
	panel("Третий удар","Северина ведут на казнь за исчезновение семерых детей. Из толпы слышен голос девочки. Стражник роняет ключи.\n\nДо казни три минуты. Нажми на имя, чтобы подойти, или на мостовую, чтобы идти. В диалогах время стоит. Действия с ценой в секундах тратят время.")
	column.add_child(button("Выйти на площадь",begin))

func begin():
	dialog.hide()
	audio.play()
	note.text = "Звонарь узнал голос. В архиве хранится приговор. Судья уже ждёт у помоста."

func approach(id):
	if dialog.visible:
		return
	target = id
	var item = locations[id]
	goal = Vector3(item[1],0,item[2]+1.35)
	if id=="mage":
		goal.z = .4
	elif id=="bell" or id=="arch":
		goal.z += .4

func wait_prompt():
	if dialog.visible or story.outcome!="":
		return
	panel("Остаться в толпе?","Если ты не вмешаешься, приговор исполнят. Вернуться к этому мгновению можно только с начала главы.")
	column.add_child(button("Дождаться казни",pass_time))
	column.add_child(button("Вернуться",dialog.hide))

func pass_time():
	dialog.hide()
	story.elapse(300)
	update_world()

func diary():
	if dialog.visible:
		return
	panel("Записи",("\n".join(story.history) if story.history else "Семеро детей пропали за одну ночь.")+"\n\n"+("Собери показания звонаря и проверь дату в архиве. Для побега понадобятся темнота и ключ." if story.outcome=="" else "У ворот можно решить, что делать дальше."))
	column.add_child(button("Закрыть",dialog.hide))

func talk(id):
	var words = {
	"mage":"«Она заикается на букве Р. Слышал, как она позвала отца? Мёртвые не заикаются. Пока бьёт колокол, они ещё там».",
	"judge":"«Моя печать стоит внизу. Хочешь остановить казнь — принеси свидетельство и сам приговор. Или возмести казне расходы».",
	"guard":"«Дочь я узнал бы по одному вдоху. Пять монет — и я забуду, куда положил ключ».",
	"ledger":"На свитке два оттиска. Под свежим воском виден край вчерашней печати.",
	"witness":"«Семь ударов прошлой ночью. На каждый из-под земли ответил ребёнок. Подойди ближе. Здесь у стен есть уши».",
	"bell":"Бронза гудит даже в тишине. Деревянное колесо держится на одной скобе. Над крышами собирается гроза.",
	"arch":"Ворота заперты до исполнения приговора."}
	if story.outcome!="":
		words["arch"] = "За воротами ждёт лодка. У ступеней совета собрались родители пропавших детей."
		words["mage"] = {"dead":"Тело остыло. Голос ещё рядом. Разговор с духом оставит слишком мало сил для воскрешения.","escape":"Лишь пустые кандалы. В грязи видны следы к реке.","paid":"Помост пуст. Северина увели за город.","risen":"«Северин? Это моё имя?»","mercy":"«Теперь за меня ответит старик. Помоги ему».","free":"«Ты спас меня. Но дети всё ещё внизу»."}[story.outcome]
		words["judge"] = "Суд окончен. Судья прячет печать в рукав и отворачивается."
		words["guard"] = "«Ищи Лену. Я не могу оставить пост». "
		words["bell"] = "Верёвка замерла."
	panel(locations[id][0],words[id])
	for pair in story.choices(id):
		column.add_child(button(pair[1],perform.bind(id,pair[0])))
	column.add_child(button("Отойти",dialog.hide))

func perform(id, action):
	if not story.act(id,action):
		return
	dialog.hide()
	if action=="storm":
		flash = 1.0
		audio.play()
	update_world()
	if story.ending!="":
		panel("После третьего удара",story.epilogue())
		column.add_child(button("Пройти иначе",func(): get_tree().reload_current_scene()))
	elif story.history:
		note.text = story.history.back()

func update_world():
	for lamp in lamps:
		lamp.visible = not story.blackout
	if story.outcome == old_outcome:
		return
	old_outcome = story.outcome
	reaction()
	audio.play()
	flash = .75
	var mage = people["mage"]
	mage.visible = story.outcome not in ["paid","escape"]
	mage.rotation.z = PI/2 if story.outcome=="dead" else 0.0
	mage.position.y = .6 if story.outcome=="dead" else .36
	tags["mage"].text = "Дух Северина" if story.outcome=="dead" else "Помост"
	note.text = story.history.back()

func _unhandled_input(event):
	if event.is_action_pressed("ui_cancel") and dialog.visible and story.ending=="":
		dialog.hide()
		return
	if dialog.visible:
		return
	if event is InputEventKey and event.pressed and event.keycode==KEY_J:
		diary()
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var point = Plane(Vector3.UP,0).intersects_ray(camera.project_ray_origin(event.position),camera.project_ray_normal(event.position))
		if point!=null:
			for id in locations:
				if point.distance_to(Vector3(locations[id][1],0,locations[id][2]))<1.1:
					approach(id)
					return
			target = ""
			goal = Vector3(clampf(point.x,-8,8),0,clampf(point.z,-5,4.4))

func _process(dt):
	if dialog.visible:
		return
	murmurs(dt)
	var before = ceili(story.seconds/60)
	story.elapse(dt)
	if before!=ceili(story.seconds/60):
		audio.play()
		flash = .4
	update_world()
	flash = maxf(0,flash-dt)
	storm_light.light_energy = .56+flash*3
	gong.rotation.z = sin(Time.get_ticks_msec()*.008)*(.025+flash)
	var time = ceili(story.seconds)
	bar.text = ("ДО КАЗНИ    %02d:%02d" % [time/60,time%60] if story.outcome=="" else "ЭЙРА    /    К ВОРОТАМ")+"       Искры   %d       Монеты   %d" % [story.mana,story.coins]
	var here = Vector3(hero.position.x,0,hero.position.z)
	if here.distance_to(goal)>.04:
		var next = here.move_toward(goal,dt*4.6)
		hero.rotation.y = atan2(goal.x-here.x,goal.z-here.z)
		next.y = .36 if abs(next.x)<2 and next.z<-.4 and next.z> -3.8 else 0.0
		hero.position = next
		animate(hero,"Walking")
	else:
		animate(hero,"Idle")
		if target!="":
			var id = target
			target = ""
			talk(id)

func _ready():
	town()
	hud()
	if "--verify" in OS.get_cmdline_user_args():
		begin()
		for path in [["judge:pay","arch:leave"],["ledger:read","witness:hear","judge:clear","arch:truth"],["witness:hear","bell:delay","judge:pledge","arch:leave"],["guard:buy","bell:storm","mage:release","arch:leave"],["wait","mage:spirit","arch:truth"],["wait","mage:raise","mage:ask","arch:truth"]]:
			story = Story.new()
			for step in path:
				if step=="wait":
					pass_time()
				else:
					var parts = step.split(":")
					talk(parts[0])
					perform(parts[0],parts[1])
			if story.ending=="":
				get_tree().quit(1)
				return
		story = Story.new()
		if story.act("judge","clear") or story.act("mage","release"):
			get_tree().quit(1)
			return
		story.elapse(175)
		story.act("ledger","read")
		if story.outcome!="dead" or story.act("judge","pay"):
			get_tree().quit(1)
			return
		audio.stop()
		await get_tree().process_frame
		print("VERDICT_OK")
		get_tree().quit()
	elif "--capture" in OS.get_cmdline_user_args():
		begin()
		await get_tree().create_timer(.6).timeout
		var img = get_viewport().get_texture().get_image()
		if not hero.find_child("*AnimationPlayer*",true,false):
			get_tree().quit(1)
			return
		if img.save_png("/tmp/square.png")==OK and img.get_width()>800:
			approach("judge")
			for frame in range(150):
				_process(.03)
			if not dialog.visible or target!="":
				get_tree().quit(1)
				return
			print("RENDER_OK")
		get_tree().quit()
