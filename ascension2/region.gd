extends "res://square.gd"

const SAVE = "user://riverlands-1.save"
const CLASSES = ["Страж","Чародей","Следопыт"]
const LOOKS = ["Knight","Mage","Rogue"]
const ZONES = ["Соляная пристань","Судная площадь","Чёрный бор","Склеп певчих","Затопленный хор"]
const STOPS = {
 0: {"market":["Лавка Норы",6,1,"market",2.8],"inn":["Ночлег",0,-5,"Inn",4.8],"captain":["Капитан",-6,1,"Barbarian",2],"trial":["На площадь",6,-5,"wall_arched",2.8],"forest":["В бор",-6,-5,"tent",2.6],"medic":["Руна",0,2,"Scholar",2.05]},
 2: {"dock":["К порту",-7,3,"tent",2.2],"hollow":["Дупло",-6,-4,"tree_single_B",3.4],"outlaw":["Беглец",0,-2,"Rogue_Hooded",2],"herb":["Лунник",5,2,"herb",1.1],"crypt":["В склеп",6,-5,"wall_arched",3.5],"camp":["Костёр",-3.25,2.3,"camp",.75]},
 3: {"back":["К лесу",-7,3,"wall_arched",3],"urn":["Урна",-6,-4,"chest_gold",1.4],"sentinel":["Привратник",0,-3,"Knight",2.6],"seal":["Три струны",6,-4,"pillar_decorated",3.1],"bones":["Останки",4,2,"bones",.42],"deep":["Вниз",-1,3,"wall_arched",2.3]},
 4: {"up":["Наверх",-7,3,"wall_arched",2.5],"heart":["Регент",0,-4,"Barbarian",3.1],"prison":["Семеро",6,0,"Mage",1.7],"chain":["Лебёдка",-6,-3,"winch",1.6],"ferry":["Лодка",1,5.75,"boat",.95]}
}
var p = {"name":"Элиан","job":0,"hp":42,"max":42,"mp":4,"gold":18,"xp":0,"lv":1,"power":0,"armor":0,"pots":2,"ally":"","flags":{},"hour":9,"skill":0,"days":1}
var area = 0
var trial_spots
var square_nodes = []
var terrain = []
var town_tags = {}
var travel_buttons = []
var route_buttons = []
var fight = {}
var resources={}
var fighter
var pet
var intro = true
var stage = 0
var combat_box = VBoxContainer.new()
var alias_field: LineEdit

var current_save = SAVE

func _ready():
	for file in DirAccess.get_files_at("res://models"):
		var path=file.trim_suffix(".remap").trim_suffix(".import")
		if path.ends_with(".glb") or path.ends_with(".tscn"):
			resources[path]=load("res://models/"+path)
	town()
	hud()
	trial_spots = locations
	town_tags = tags.duplicate()
	for obj in get_children():
		if obj is Node3D and obj not in [camera,storm_light,hero]:
			square_nodes.append(obj)
	for obj in ui.get_children():
		if obj is Button and obj.text=="Дождаться звона":
			route_buttons.append(obj)
	var x = 145
	for pair in [["Герой  I",sheet],["Сохранить",save_game],["Загрузить",confirm_load],["К порту",leave_square]]:
		var b = button(pair[0],pair[1],true)
		ui.add_child(b)
		b.position = Vector2(x,24)
		x += 120 if x<390 else 140
		if pair[0]=="Загрузить": b.position.x=1050
		if pair[0]=="К порту":
			b.position = Vector2(1300,85)
			route_buttons.append(b)
	ui.add_child(combat_box)
	combat_box.position = Vector2(30,170)
	combat_box.custom_minimum_size.x = 280
	combat_box.hide()
	ui.move_child(dialog.get_parent(),-1)
	enter(0)
	welcome()
	if "--verify" in OS.get_cmdline_user_args():
		await verify()
	elif "--capture" in OS.get_cmdline_user_args():
		await capture()

func option(title,fn):
	column.add_child(button(title,fn))

func leave():
	option("Вернуться",dialog.hide)

func welcome():
	panel("Голоса под рекой","Семеро детей пропали за ночь. Капитан ищет беглеца с судовым журналом, а на площади судят мага. Кого искать первым — решать тебе.")
	alias_field = LineEdit.new()
	alias_field.text = "Элиан"
	alias_field.max_length = 18
	alias_field.add_theme_font_size_override("font_size",22)
	column.add_child(alias_field)
	option("Страж     /     52 здоровья • щит и контрудар",start_role.bind(0))
	option("Чародей     /     34 здоровья • молния и ледяная печать",start_role.bind(1))
	option("Следопыт     /     42 здоровья • выстрел и ловушка",start_role.bind(2))
	if FileAccess.file_exists(current_save):
		option("Продолжить сохранённую игру",restore)

func start_role(job):
	var nick = alias_field.text.strip_edges()
	p.name = nick if nick else "Элиан"
	p.job = job
	p.max = [52,34,42][job]
	p.hp = p.max
	p.mp = energy()
	intro = false
	dress()
	dialog.hide()
	audio.play()

func dress():
	var pos = hero.position
	hero.queue_free()
	hero = model(LOOKS[p.job],pos,2.14,PI)
	var selection=MeshInstance3D.new()
	var halo=TorusMesh.new()
	halo.inner_radius=.48
	halo.outer_radius=.52
	selection.mesh=halo
	var gold=StandardMaterial3D.new()
	gold.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	gold.albedo_color=Color("ffdb83")
	selection.material_override=gold
	selection.position.y=.045
	selection.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hero.add_child(selection)

func energy():
	return 8 if p.job==1 else 5

func has(k):
	return p.flags.has(k)

func earn(k, xp=12, gold=0):
	if has(k): return
	p.flags[k]=true
	p.gold+=gold
	p.xp+=xp
	while p.xp>=30:
		p.xp-=30
		p.lv+=1
		p.skill+=1
		p.max+=4
		p.hp=p.max

func light_at(pos,color):
	var l = OmniLight3D.new()
	add_child(l)
	l.position = pos
	l.light_color = Color(color)
	l.light_energy=3.0
	l.omni_range=6.5

var skiffs=[]
var foam=[]
var elapsed_water=0.0

func quay():
	for side in [-1,1]:
		var boat=model("fish" if side<0 else "boat",Vector3(11.25*side,0,1.5*side),4.5 if side<0 else 1.1,side*.1)
		skiffs.append(boat)
	for i in range(72):
		var x=sin(i*112.23)*14
		var z=7.1+sin(i*15.1)*.84 if abs(x)<10 else cos(i*32.1)*8
		foam.append(block(Vector3(x,-.045,z),Vector3(.33+.3*cos(i),.018,.035),"447d92"))
	for i in range(8):
		block(Vector3(i*2.35-8.2,.06,-7.2),Vector3(1.9,.12,.3),"ad805c")

func drift(dt):
	elapsed_water+=dt
	for i in range(skiffs.size()):
		skiffs[i].position.y=.07+.085*sin(elapsed_water*1.6+i)
		skiffs[i].rotation.z=.046*sin(elapsed_water*1.1+i)
	for i in range(foam.size()):
		foam[i].scale.x=1+.8*sin(elapsed_water*1.8+i*12)
		foam[i].position.x+=.12*dt*cos(elapsed_water+i)
	if area==0 and fight.is_empty():
		var walk=sin(elapsed_water*.42)
		var captain=people["captain"]
		if target!="captain" and hero.position.distance_to(captain.position)>2.1:
			captain.position.z=1+1.5*walk
			captain.rotation.y=0 if cos(elapsed_water*.42)>0 else PI
			animate(captain,"Walking")
		else:
			animate(captain,"Idle")
		var pos=camera.unproject_position(captain.position+Vector3.UP*2.6)
		tags.captain.position=pos-tags.captain.size*.5

func impact(who,value,tint):
	var label=Label3D.new()
	add_child(label)
	label.position=who.position+Vector3.UP*2.4
	label.text="−"+str(value)
	label.font_size=94
	label.outline_size=14
	label.modulate=Color(tint)
	label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test=true
	var rise=label.create_tween()
	rise.tween_property(label,"position:y",label.position.y+1.55,.65)
	rise.tween_callback(label.queue_free)

func magic_arc(kind):
	var c=Color({"fire":"ff9431","water":"4cbcff","shock":"c5acff","special":"6affd8"}.get(kind,"ffe3a2"))
	var orb=MeshInstance3D.new()
	orb.mesh=SphereMesh.new()
	orb.scale=Vector3.ONE*.46
	var m=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color=c
	orb.material_override=m
	add_child(orb)
	var glow=OmniLight3D.new()
	orb.add_child(glow)
	glow.light_color=c
	glow.light_energy=5
	glow.omni_range=3.0
	orb.position=hero.position+Vector3.UP*1.4
	var motion=orb.create_tween()
	motion.tween_property(orb,"position",fighter.position+Vector3.UP*1.1,.19)
	motion.tween_property(orb,"scale",Vector3.ONE*.03,.2)
	motion.tween_callback(orb.queue_free)

func trail_patch(a:Vector2,b:Vector2,width:float):
	var strip=SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLES)
	var normal=(b-a).normalized().orthogonal()
	var material=StandardMaterial3D.new()
	material.albedo_texture=load("res://models/T_VK_Dirt_BC.png")
	material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo=true
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	for i in range(18):
		for j in range(4):
			for offset in [Vector2(0,0),Vector2(0,1),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(1,0)]:
				var t=(i+offset.x)/18.0
				var lane=(j+offset.y)*.5-1
				var xy=a.lerp(b,t)+normal*(.36*sin(t*7)+lane*width*(1+.15*sin(t*33)))
				strip.set_uv(xy*.35)
				strip.set_normal(Vector3.UP)
				strip.set_color(Color(1,.92,.78,(1-pow(abs(lane),2))*.9*minf(1,5*minf(t,1-t))))
				strip.add_vertex(Vector3(xy.x,.018,xy.y))
	var patch=MeshInstance3D.new()
	patch.mesh=strip.commit()
	patch.material_override=material
	patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(patch)

func decor():
	if area in [0,4]:
		ground(Vector3(0,-.19,0),Vector3(48,.2,35),"VK_Water","5ea8b5")
	if area==0:
		ground(Vector3(0,-.11,-11),Vector3(36,.2,9),"VK_Cobble","c1c4cf")
		ground(Vector3(0,-.1,-2),Vector3(19.6,.2,16),"VK_Planks","cfa776")
		quay()
		for i in [-2,-1,1,2]: model(["GuardTower","Storehouse","MerchantHouse","CornerHouse"][i+2 if i<0 else i+1],Vector3(i*5,0,-10.8),5.4)
		model("crane",Vector3(-8.1,0,-1.7),4.3,.55)
		model("cargo",Vector3(-7.2,0,-.5),1.3)
		model("apothecary",Vector3(8,0,-2.5),2.6,-.6)
		for x in [-8,-5,4,8]:
			model("crate" if x>0 else "barrel_small_stack",Vector3(x,0,5),1.1,x)
		model("rope",Vector3(-3.7,0,5.1),.26)
		model("winch",Vector3(6,0,4.6),1.35)
		for x in [-9.6,9.6]:
			for z in [-6,-2,2,6]:
				block(Vector3(x,.23,z),Vector3(.32,.68,.32),"463734")
	elif area==2:
		ground(Vector3(0,-.1,0),Vector3(45,.2,35),"VK_Grass","b7c598")
		var rng=RandomNumberGenerator.new()
		rng.seed=417
		trail_patch(Vector2(-8,3),Vector2(6.6,-5.5),1.42)
		trail_patch(Vector2(-6,-4),Vector2(4,4),.84)
		for i in range(46):
			var x=rng.randf_range(-15,15)
			var z=rng.randf_range(-13,-7.8)
			if i%2==0:
				x=(1 if i%4==0 else -1)*rng.randf_range(10.3,14.4)
				z=rng.randf_range(-8,8)
			model(["pine","birch","tree_single_A","pine","tree_single_B"][i%5],Vector3(x,0,z),rng.randf_range(5.5,9),i)
		for i in range(95):
			var x=rng.randf_range(-11,11)
			var z=rng.randf_range(-7,8)
			if abs(x)<2.2 or abs(z)<1: continue
			model(["grass","bush","fern","grass","rock_single_A"][i%5],Vector3(x,0,z),rng.randf_range(.27,.75),i)
		for i in range(14):
			model("rock_single_A",Vector3(-7+i,0,-.75+sin(i*.7)*.4),.065,i)
		light_at(Vector3(5,1.2,2),"55ffbe")
		light_at(Vector3(-3.25,1.4,2.3),"ff8831")
		model("cart",Vector3(-7.4,0,-1.3),2.5,.4)
	else:
		if area==3:
			ground(Vector3(0,-.1,0),Vector3(38,.2,28),"VKI_DungeonFlag","ae9c8b")
		else:
			ground(Vector3(0,-.1,0),Vector3(16,.2,11),"VKI_Flagstone","9fb8d1")
			ground(Vector3(0,-.11,-6.8),Vector3(7,.2,2.7),"VKI_Flagstone")
		for i in range(-4,5):
			model("wall" if area==3 else "arcade",Vector3(3.2*i,0,-8),3.7)
		for x in [-9,9,-3,3]:
			model("pillar_decorated" if area==3 else "dwarf",Vector3(x,0,-5.7),4.2)
			light_at(Vector3(x,2,-4.8),"ffa254" if area==3 else "4ac7ed")
		for side in [-1,1]:
			model("statue" if area==3 else "king",Vector3(side*9.5,0,-1),4.6,-side*.7)
			for j in range(4):
				model("coffin" if area==3 else "spires",Vector3(side*(10+j*.6),0,j*1.95),1.2 if area==3 else 2.4,side*1.57)
				model("candles",Vector3(side*(2+j*1.6),0,-3.3),.56)
				if area==3: model("grave",Vector3(side*(3+j*1.5),0,5.8),1.3)
		if area==4:
			model("shrine",Vector3(0,0,-6.3),3.2)
			model("spires",Vector3(-7.6,0,6.4),1.8,.8)
	if area!=2:
		for x in [-3.6,3.6]:
			model("lamp" if area==0 else "torch_lit",Vector3(x,0,1.3),2.25 if area==0 else 1.65)
			light_at(Vector3(x,1.8,1.3),"ff9350" if area!=4 else "60eaff")

func enter(n):
	area=n
	story.coins=p.gold
	dialog.hide()
	target=""
	goal=Vector3(-1.85,0,3.9)
	hero.position=goal
	for obj in terrain: obj.queue_free()
	terrain.clear()
	skiffs.clear()
	foam.clear()
	for obj in travel_buttons: obj.queue_free()
	travel_buttons.clear()
	for obj in square_nodes: obj.visible=n==1
	for obj in town_tags.values()+route_buttons: obj.visible=n==1
	whisper.visible=n==1
	locations=trial_spots if n==1 else STOPS[n]
	tags=town_tags.duplicate() if n==1 else {}
	var before=get_children()
	storm_light.light_color=Color(["ffe0ad","b0c9ff","fff0bb","efcfaa","9acbff"][n])
	if n!=1:
		decor()
		for id in locations:
			var r=locations[id]
			var who=model(r[3],Vector3(r[1],0,r[2]),r[4],PI if id in ["market","inn"] else 0.0)
			people[id]=who
			if (id=="outlaw" and has("book")) or (id=="heart" and has("heart")) or (id=="herb" and has("flower")) or (id=="prison" and has("kids")): who.hide()
			var b=button(r[0],approach.bind(id),true)
			ui.add_child(b)
			b.reset_size()
			var pos=camera.unproject_position(Vector3(r[1],minf(3.3,r[4]+.55),r[2]))
			b.position=pos-b.size*.5
			b.position.y=clampf(b.position.y,90,620)
			travel_buttons.append(b)
			tags[id]=b
	else:
		update_world()
		if not has("trial"):
			earn("trial",0)
			panel("Третий удар","Северина обвиняют в исчезновении семерых детей. На суд отведено три минуты. Диалоги останавливают часы. Если уйти, приговор исполнят без тебя.")
			option("Вмешаться",begin)
	if p.ally!="":
		pet=model("Mage" if p.ally=="Руна" else "Rogue_Hooded",goal+Vector3(-1,0,0),1.7)
	for obj in get_children():
		if obj not in before: terrain.append(obj)
	note.text=["Капитан выдаёт награду за журнал. Нажми на имя или место, чтобы подойти.","Расспроси звонаря или найди подделку в архиве.","Следы у дупла ведут к беглецу. Костёр восстанавливает силы.","Молчание открывает дверь. Подсказка высечена у останков.","Колесо над водой вращается с каждым вдохом детей."][n]

func free_ui():
	return not intro and not dialog.visible and fight.is_empty() and not has("end")

func leave_square():
	if free_ui():
		if story.outcome=="":
			panel("Покинуть суд?","К твоему возвращению казнь уже состоится.")
			option("Уйти",abandon)
			leave()
		else: enter(0)

func abandon():
	story.elapse(300)
	update_world()
	enter(0)

func approach(id):
	if free_ui():
		super.approach(id)
		if id=="captain": goal.z=people[id].position.z+1.2
		if id=="ferry": goal.z=4.5

func _process(dt):
	if intro or dialog.visible: return
	if area==0: drift(dt)
	if area==1:
		super._process(dt)
		if story.outcome!="" and not has("judged"): earn("judged",18)
	else:
		storm_light.light_energy=.34 if area>=3 else (.92 if p.hour<19 and p.hour>=6 else .38)
		bar.text="%s   •   %02d ч    ♥ %d/%d    ✦ %d    ◈ %d"%[ZONES[area],p.hour,p.hp,p.max,p.mp,p.gold]
		if fight.is_empty():
			var here=hero.position
			if here.distance_to(goal)>.05:
				hero.rotation.y=atan2(goal.x-here.x,goal.z-here.z)
				hero.position=here.move_toward(goal,dt*5)
				animate(hero,"Walking")
			else:
				animate(hero,"Idle")
				if target!="":
					var id=target
					target=""
					talk(id)
	if p.ally!="" and is_instance_valid(pet) and fight.is_empty():
		var to=hero.position+Vector3(-1,0,.4)
		pet.position=pet.position.move_toward(to,dt*4.8)
		animate(pet,"Walking" if pet.position.distance_to(to)>.15 else "Idle")

func _unhandled_input(event):
	if intro or has("end") or not fight.is_empty(): return
	if not dialog.visible and event is InputEventKey and event.pressed and event.keycode==KEY_I:
		sheet()
	else: super._unhandled_input(event)

func clock(hours):
	p.hour+=hours
	while p.hour>=24:
		p.hour-=24
		p.days+=1

func go(n):
	clock(2)
	enter(n)

func report(title,msg):
	panel(title,msg)
	leave()
func diary():
	if not free_ui(): return
	var rows = [
		"Суд   •   "+(story.history.back() if story.history else "Мага судят на площади. Вход на востоке пристани."),
		"Груз № 7   •   "+("Дело закрыто." if has("paid") else ("Отнеси журнал капитану." if has("book") else "Найди беглеца в лесу.")),
		"Жар   •   "+("Руна с тобой." if has("healed") else ("Отнеси траву Руне." if has("flower") else "Лунник растёт на востоке леса.")),
		"Подземный хор   •   "+("Отведи детей к лодке." if has("kids") else ("Открой камеру." if has("heart") else "Пройди через склеп за Чёрным бором.")),
		"День %d   •   %02d ч. Переход занимает два часа."%[p.days,p.hour]]
	panel("Путевой дневник","\n\n".join(rows))
	leave()

func sheet():
	if not free_ui(): return
	panel(p.name+"  /  "+CLASSES[p.job],"Уровень %d     Опыт %d/30     Таланты %d\nЗдоровье %d/%d     Искры %d/%d     Монеты %d\nОружие +%d     Броня +%d     Снадобья %d\nСпутник — %s"%[p.lv,p.xp,p.skill,p.hp,p.max,p.mp,energy(),p.gold,p.power,p.armor,p.pots,p.ally if p.ally else "нет"])
	if p.skill>0:
		option("Выучить натиск   •   +3 к силе",improve.bind("power",3))
		option("Выучить закалку   •   −2 входящего урона",improve.bind("armor",2))
	if p.pots and p.hp<p.max: option("Выпить снадобье   •   +20 здоровья",drink)
	if has("healed") and has("friend"):
		option("Сменить спутника у костра",swap_friend)
	leave()

func swap_friend():
	if area!=2: return report("Далеко от лагеря","Оба спутника ждут у костра в Чёрном бору.")
	p.ally="Руна" if p.ally!="Руна" else "Вей"
	enter(2)

func improve(key,value):
	if p.skill>0:
		p.skill-=1
		p[key]+=value
	dialog.hide()
	sheet()

func drink():
	p.pots-=1
	p.hp=mini(p.max,p.hp+20)
	dialog.hide()
	sheet()

func trade(k,cost):
	if p.gold<cost: return report("Лавка Норы","Не хватает монет.")
	p.gold-=cost
	if k=="pot": p.pots+=1
	if k=="blade": p.power+=4
	if k=="mail": p.armor+=3
	if k!="pot": earn(k,0)
	talk("market")

func rest(cost):
	if p.gold<cost: return report("Ночлег","Не хватает монет. В лесу можно отдохнуть бесплатно.")
	p.gold-=cost
	clock(8)
	p.hp=p.max
	p.mp=energy()
	report("После отдыха","Силы восстановлены. Сейчас %02d ч."%p.hour)

func finish_task(k):
	match k:
		"flower":
			earn(k)
			report("Лунник","Ты обернул корни мокрой тканью. Руна ждёт на пристани.")
		"healed":
			earn(k,20)
			p.pots+=2
			p.ally="Руна"
			enter(0)
			report("Руна","«Жар спал. Мальчик назвал имя того, кто продал детей. Регент. Я пойду с тобой». Руна лечит в каждом раунде.")
		"paid":
			earn(k,22,18)
			report("Капитан","«В ведомости вместо груза — имена детей. Возьми мой жетон. Привратник узнает его». Получено 18 монет.")
		"friend":
			earn(k,15)
			earn("book",10)
			p.ally="Вей"
			enter(2)
			report("Вей","«Я проводил баржу до склепа. Семеро внутри. Я помогу». Вей атакует каждый раунд. Журнал можно вернуть капитану.")
		"track":
			earn(k,8)
			p.gold+=6
			report("Тайник","Под корой лежит детский башмачок с надписью «Лена» и шесть монет. Покажи находку беглецу.")
		"urn":
			earn(k,10)
			p.power+=3
			report("Камертон","Ноты на лезвии совпадают с выемками в двери. Сила оружия увеличилась на 3.")
		"chain":
			earn(k)
			report("Струны ослабли","Под водой блеснула решётка. Каждый второй удар Регента станет слабее.")
		"kids":
			earn(k,25)
			report("Семеро","«Папа ещё у помоста?» Лена первым делом считает остальных. Все семеро живы. Лодка у южной кромки воды.")
		"seal","sentinel","heart":
			earn(k,20)
			report("Путь свободен",{"seal":"Камень под ногами дрогнул. Теперь проходи вниз.","sentinel":"Привратник пропускает тебя к струнам.","heart":"Услышав имена, Регент отпустил рычаги. Открой камеру."}[k])

func talk(id):
	if area==1:
		if id=="arch":
			if story.outcome=="": return leave_square()
			panel("Ворота","За стенами ждёт лодка. Суд окончен, но семеро детей ещё внизу.")
			option("На пристань",go.bind(0))
			option("В Чёрный бор",go.bind(2))
			leave()
			return
		super.talk(id)
		return
	match id:
		"dock": return go(0)
		"forest","back": return go(2)
		"trial": return go(1)
		"crypt","up": return go(3)
		"deep":
			if has("seal") and has("sentinel"): return go(4)
			return report("Заперто","Нужны согласие привратника и верный мотив трёх струн.")
		"market":
			if p.hour<6 or p.hour>=20: return report("Нора спит","Лавка открыта с 6 до 20. В таверне можно переночевать.")
			panel("Лавка Норы","У тебя %d монет. Купленная экипировка надевается сразу."%p.gold)
			if not has("blade"): option("Речной клинок   +4 силы   /   14 монет",trade.bind("blade",14))
			if not has("mail"): option("Кольчуга   +3 защиты   /   12 монет",trade.bind("mail",12))
			option("Снадобье   /   4 монеты",trade.bind("pot",4))
		"inn","camp":
			var price = 3 if id=="inn" else 0
			panel("У огня","Ночь на реке пахнет солью. Спутники молча сушат одежду.")
			option("Отдохнуть восемь часов   /   %d монет"%price,rest.bind(price))
			if id=="camp" and has("friend") and has("healed"): option("Сменить спутника",swap_friend)
		"captain":
			panel("Капитан Ада","«Семеро. Никогда больше не возьму груз, не открыв трюм»." if has("paid") else "«Матрос Вей унёс журнал в бор. За журнал дам восемнадцать монет и свой жетон. Только не верь ни одному слову беглеца».")
			if has("book") and not has("paid"): option("Отдать журнал и потребовать объяснений",finish_task.bind("paid"))
		"medic":
			panel("Руна","«Мой ученик в горячке. Мне нужен лунник с восточного склона. Ночью трава светится».")
			if has("flower") and not has("healed"): option("Отдать лунник",finish_task.bind("healed"))
		"herb","hollow","urn","chain":
			var k={"herb":"flower","hollow":"track","urn":"urn","chain":"chain"}[id]
			if has(k): return report("Здесь тихо","Ты уже осмотрел это место.")
			panel(locations[id][0],{"herb":"Серебряные листья пульсируют в такт звону.","hollow":"В коре застрял лоскут парусины.","urn":"Внутри звенит сталь.","chain":"Колесо питает щит Регента."}[id])
			option({"herb":"Срезать лунник","hollow":"Вскрыть тайник","urn":"Достать камертон","chain":"Ослабить цепь"}[id],finish_task.bind(k))
		"outlaw":
			if has("book"): return report("Старая стоянка","В журнале груз помечен римской семёркой.")
			panel("Беглец","«Капитан послала? Я не крал детей. Эта книга — единственное, что удерживает меня в живых».")
			if has("track") or story.testimony or p.job==2: option("Спросить о Лене и предложить защиту",finish_task.bind("friend"))
			option("Отобрать журнал в поединке",battle.bind("outlaw"))
		"sentinel":
			if has(id): return report("Проход открыт","Теперь настрой три струны.")
			panel("Привратник","«Пропускаю служащих порта и тех, кто оправдан Советом. Остальные — через меня».")
			if has("paid") or story.outcome=="free": option("Предъявить доказательство",finish_task.bind(id))
			option("Вызвать на поединок",battle.bind(id))
		"bones": return report("Надпись на кости","«Сначала запел ребёнок, потом мать, последним — отец». Рядом три струны от высокой до низкой.")
		"seal":
			if has(id): return report("Созвучие","Струны звучат в унисон.")
			panel("Три струны","Сыграно нот — %d из 3. Ошибка сбрасывает мелодию."%stage)
			for i in [2,0,1]: option(["Высокая","Средняя","Низкая"][i],pluck.bind(i))
			if story.secret or has("urn"): option("Воспроизвести напев камертона",finish_task.bind(id))
		"heart":
			if has(id): return report("Разбитый резонатор","Пора открыть камеру на востоке.")
			panel("Регент","«Когда я отпущу колесо, река заберёт город. Чего стоят семь голосов против тысячи?»")
			if has("chain") and (story.secret or has("paid")): option("Закрыть шлюз и назвать имена детей",finish_task.bind(id))
			option("Остановить Регента силой",battle.bind(id))
		"prison":
			if not has("heart"): return report("За стеклом","Семь ладоней прижались к стеклу. Рычаги у Регента.")
			if has("kids"): return report("Пустая камера","Все ждут у лодки.")
			return finish_task("kids")
		"ferry":
			if not has("kids"): return report("Лодка","В трюме семь сухих одеял. Камера всё ещё закрыта.")
			panel("Рассвет","Город встречает лодку молча. Капитан протягивает ладонь за последней страницей журнала.")
			if has("book") or story.secret: option("Огласить имена заказчиков",ending.bind(true))
			option("Вернуть детей родным и сохранить тайну",ending.bind(false))
	leave()

func pluck(i):
	stage=stage+1 if i==stage else 0
	audio.pitch_scale=[1.4,1.0,.72][i]
	audio.play()
	if stage==3: finish_task("seal")
	else: talk("seal")

func ending(expose):
	earn("end",0)
	var ep="На сходе родители свергли совет. Ночью кто-то вырезал на твоей двери семёрку." if expose else "Наутро совет оплатил твой отъезд. Спустя неделю из порта вышла ещё одна закрытая баржа."
	var fate="О судьбе мага так и не пришло вестей." if story.outcome=="" else story.epilogue().split("\n\n")[0]
	panel("Конец главы   /   Семь голосов",ep+"\n\n"+fate+"\n\n"+("Руна открыла лечебницу на воде." if has("healed") else "Двери лечебницы всё ещё закрыты."))
	option("Начать заново",func(): get_tree().reload_current_scene())

func perform(id,action):
	super.perform(id,action)
	p.gold=story.coins
	if story.outcome!="": earn("judged",18)
func battle(id):
	dialog.hide()
	var rank=["outlaw","sentinel","heart"].find(id)
	fighter=people[id]
	fight={"id":id,"rank":rank,"hp":[25,40,65][rank],"round":1,"wet":false,"burn":0,"start":fighter.position,"ap":3}
	for b in travel_buttons: b.hide()
	hero.position=Vector3(-2,0,1.2)
	fighter.position=Vector3(2,0,-1)
	hero.rotation.y=2.1
	fighter.rotation.y=-1
	combat_box.show()
	controls("Сблизься для удара или примени чары.")

func damage_next():
	var dmg=5+fight.rank*2
	if fight.round%3==0: dmg+=7
	if fight.id=="heart" and has("chain") and fight.round%2==0: dmg-=5
	return maxi(1,dmg-p.armor)

func controls(msg):
	for c in combat_box.get_children():
		combat_box.remove_child(c)
		c.queue_free()
	note.text=msg
	var heading=Label.new()
	heading.add_theme_stylebox_override("normal",skin("101923eb","a58350",12))
	heading.text="%s   ♥ %d\nХод %d    ОД %d/3\nУгроза   %d урона%s"%[locations[fight.id][0],fight.hp,fight.round,fight.ap,damage_next(),"   •   Вода" if fight.wet else ""]
	combat_box.add_child(heading)
	var moves=[["step","Сблизиться",1,0],["hit","Удар",2,0],["special",["Контрудар","Печать льда","Ловушка"][p.job],2,2],["water","Ливень",1,1],["shock","Молния",2,2],["fire","Огонь",2,1],["heal","Снадобье × %d"%p.pots,1,0],["guard","Оборона  /  закончить ход",0,0],["run","Отступить",0,0]]
	for m in moves:
		var b=button(m[1]+("   %d ОД"%m[2] if m[2] else "")+("   %d ✦"%m[3] if m[3] else ""),strike.bind(m[0],m[2],m[3]),true)
		b.disabled=m[2]>fight.ap or m[3]>p.mp or (m[0]=="heal" and p.pots==0) or (m[0]=="hit" and p.job!=2 and far()) or (m[0]=="step" and not far())
		if p.job==2 and m[0]=="hit": b.text="Выстрел   2 ОД"
		combat_box.add_child(b)

func far():
	return hero.position.distance_to(fighter.position)>2.35

func strike(move,cost,mana):
	if fight.is_empty() or cost>fight.ap or mana>p.mp: return
	if move=="run":
		end_battle(false)
		return
	fight.ap-=cost
	p.mp-=mana
	var hit=0
	var block_hit=0
	var stunned=false
	match move:
		"step": hero.position=fighter.position+Vector3(-1.35,0,.8)
		"hit": hit=8+p.power+p.lv
		"special":
			hit=8+p.lv+p.power
			if p.job==0: block_hit=12
			else: stunned=true
			fight.ap=0
		"water":
			fight.wet=true
			fight.burn=0
		"shock":
			hit=(20 if fight.wet else 9)+p.lv
			fight.wet=false
		"fire":
			hit=5+p.lv
			if not fight.wet: fight.burn=3
			fight.wet=false
		"heal":
			p.pots-=1
			p.hp=mini(p.max,p.hp+20)
		"guard":
			fight.ap=0
			block_hit=9
			p.mp=mini(energy(),p.mp+2)
	if move in ["water","shock","fire","special","hit"]: magic_arc(move)
	if hit>0:
		flash=.5
		var anim=fighter.create_tween()
		anim.tween_property(fighter,"position:x",2.3,.09)
		anim.tween_property(fighter,"position:x",2,.2)
	var received=0
	if fight.ap==0:
		if fight.burn>0:
			hit+=4
			fight.burn-=1
		if p.ally=="Вей": hit+=4
		if p.ally=="Руна": p.hp=mini(p.max,p.hp+4)
		if fight.hp>hit and not stunned:
			received=maxi(0,damage_next()-block_hit)
			p.hp-=received
		fight.round+=1
		fight.ap=3
		p.mp=mini(energy(),p.mp+1)
	if hit>0: impact(fighter,hit,"ffc488")
	if received>0: impact(hero,received,"ff8383")
	fight.hp-=hit
	if fight.hp<=0 or p.hp<=0:
		end_battle(fight.hp<=0)
		return
	controls("Врагу −%d   •   Тебе −%d   •   Ливень усиливает молнию. Оборона возвращает искры."%[hit,received])

func end_battle(won):
	var id=fight.id
	combat_box.hide()
	fight={}
	if won:
		earn("book" if id=="outlaw" else id,24,8)
		enter(area)
		report("Победа","Получено 8 монет и 24 опыта. "+{"outlaw":"Журнал теперь у тебя.","sentinel":"Осталось настроить струны.","heart":"Камера открыта."}[id])
	elif p.hp<=0:
		p.gold=maxi(0,p.gold-5)
		p.hp=p.max
		p.mp=energy()
		clock(8)
		enter(0)
		report("Поражение","Рыбаки доставили тебя на пристань. Прошло восемь часов, потеряно до пяти монет.")
	else: enter(area)

const VERDICT_FIELDS=["seconds","coins","mana","evidence","testimony","key","blackout","delay","outcome","secret","ending"]
func save_game():
	if not free_ui(): return
	var snapshot={"history":story.history}
	for k in VERDICT_FIELDS: snapshot[k]=story.get(k)
	var file=FileAccess.open(current_save,FileAccess.WRITE)
	if not file:
		note.text="Не удалось записать сохранение."
		return
	file.store_var([p,area,snapshot,hero.position,stage])
	file.close()
	note.text="Игра сохранена   •   "+ZONES[area]

func confirm_load():
	if not free_ui(): return
	if not FileAccess.file_exists(current_save): return report("Загрузка","Нет сохранённой игры.")
	panel("Загрузить?","Несохранённые изменения пропадут.")
	option("Загрузить",restore)
	leave()

func restore():
	var file=FileAccess.open(current_save,FileAccess.READ)
	if not file: return
	var data=file.get_var(false)
	file.close()
	if not data is Array or data.size()!=5: return
	p=data[0]
	story=Story.new()
	for k in VERDICT_FIELDS: story.set(k,data[2][k])
	story.history.assign(data[2].history)
	old_outcome=""
	people.mage.visible=true
	people.mage.rotation.z=0
	people.mage.position.y=.36
	town_tags.mage.text="Северин"
	stage=data[4]
	intro=false
	dress()
	enter(data[1])
	hero.position=data[3]
	goal=hero.position

func verify():
	await get_tree().process_frame
	current_save="user://automated.save"
	start_role(2)
	for id in ["hollow","outlaw","camp","herb","market","inn","captain","medic","urn","sentinel","bones","seal","heart","chain","ferry","prison"]:
		for n in STOPS:
			if STOPS[n].has(id):
				print("CHECK ",id)
				enter(n)
				talk(id)
				break
	enter(2)
	finish_task("track")
	finish_task("friend")
	enter(0)
	finish_task("paid")
	save_game_after_dialog()
	var money=p.gold
	p.gold=0
	restore()
	if p.gold!=money or p.ally!="Вей" or not has("paid"): return fail_check()
	print("CHECK court")
	enter(1)
	begin()
	perform("witness","hear")
	perform("ledger","read")
	perform("judge","clear")
	if story.outcome!="free": return fail_check()
	enter(3)
	finish_task("sentinel")
	for i in [0,1,2]: pluck(i)
	talk("deep")
	if area!=4: return fail_check()
	print("CHECK boss")
	battle("heart")
	for i in range(8):
		if fight.is_empty(): break
		if p.mp>=3:
			strike("water",1,1)
			strike("shock",2,2)
		else: strike("guard",0,0)
	if not has("heart"): return fail_check()
	finish_task("kids")
	ending(true)
	if not has("end"): return fail_check()
	audio.stop()
	await get_tree().create_timer(.8).timeout
	print("VERDICT_OK REGION_OK")
	get_tree().quit()

func save_game_after_dialog():
	dialog.hide()
	save_game()

func fail_check():
	print("REGION_FAILED ",area," ",p)
	get_tree().quit(1)

func capture():
	start_role(1)
	for i in [0,1,2,3,4]:
		enter(i)
		dialog.hide()
		await get_tree().create_timer(.25).timeout
		print("CAPTURE ",i)
		for actor in [hero,people["judge"],people["guard"],people["mage"]]:
			var players=actor.get_meta("players",[])
			print("LAYERS ",players.size())
			if players.size()<2: return fail_check()
			for ap in players:
				print("TRACKS ",ap.get_animation_list())
				animate(actor,"Walking")
				if not ap.current_animation.to_lower().begins_with("walk"): return fail_check()
				animate(actor,"Idle")
				if not ap.current_animation.to_lower().begins_with("idle"): return fail_check()
		var image=get_viewport().get_texture().get_image()
		if image.save_png("/tmp/area%d.png"%i)!=OK: return fail_check()
		if i==0: image.save_png("/tmp/square.png")
		approach(locations.keys()[0])
		for frame in range(130): _process(.03)
		if target!="": return fail_check()
	print("RENDER_OK")
	get_tree().quit()
