extends Node3D
var hero: Node3D
var camera: Camera3D
var foes: Array[Node3D] = []
var target := Vector3.ZERO
var hp := 100.0
var gold := 0
var level := 1
var xp := 0
var wave := 0
var cooldown := 0.0
var status: Label
var timer := 0.0
var power := 0
var armor := 0
var shop: Button
var loot: Array[Node3D] = []
var rng := RandomNumberGenerator.new()

func model(parent: Node3D, mesh: Mesh, color: Color, pos: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	m.material_override = mat
	parent.add_child(m)
	m.position = pos
	return m

func block(parent: Node3D, size: Vector3, color: Color, pos: Vector3):
	var mesh := BoxMesh.new()
	mesh.size = size
	return model(parent, mesh, color, pos)

func fighter(pos: Vector3, color: Color) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	n.position = pos
	var body := CapsuleMesh.new()
	body.radius = 0.4
	body.height = 1.4
	model(n, body, color, Vector3(0,0.9,0))
	var head := SphereMesh.new()
	head.radius = 0.28
	head.height = 0.56
	model(n, head, Color(0.75,0.68,0.55), Vector3(0,1.8,0))
	block(n, Vector3(0.15,1.5,0.2), Color.SILVER, Vector3(0.65,1,0))
	return n

func _ready():
	rng.randomize()
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.05,0.06,0.1)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6,0.7,0.9)
	env.environment.ambient_light_energy = 0.8
	add_child(env)
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees = Vector3(-55,-30,0)
	sun.shadow_enabled = true
	for x in range(-10,11):
		for z in range(-10,11):
			block(self,Vector3(1.97,0.3,1.97),Color(0.16,0.19,0.23).lightened(rng.randf_range(0,0.08)),Vector3(x*2,-0.2,z*2))
	for i in range(20):
		var a := i*TAU/20
		block(self,Vector3(2,4,2),Color(0.23,0.25,0.32),Vector3(cos(a)*20,2,sin(a)*20))
	hero = fighter(Vector3.ZERO,Color(0.2,0.65,0.9))
	camera = Camera3D.new()
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 19
	camera.current = true
	camera.position = Vector3(9,15,12)
	camera.look_at(Vector3.ZERO)
	var ui := CanvasLayer.new()
	add_child(ui)
	status = Label.new()
	ui.add_child(status)
	status.position = Vector2(24,20)
	status.add_theme_font_size_override("font_size",28)
	for i in range(3):
		var b := Button.new()
		ui.add_child(b)
		b.text = ["Удар","Вихрь","Лечение"][i]
		b.position = Vector2(810+i*145,590)
		b.size = Vector2(135,100)
		b.pressed.connect(skill.bind(i))
	shop = Button.new()
	ui.add_child(shop)
	shop.position = Vector2(24,590)
	shop.size = Vector2(300,100)
	shop.pressed.connect(buy_item)
	spawn_wave()

func buy_item():
	var cost := 40+power*20
	if gold>=cost:
		gold-=cost
		power+=1
		armor+=1
		hp=minf(100,hp+20)

func spawn_wave():
	wave += 1
	for i in range(4+wave*2):
		var a := rng.randf_range(0,TAU)
		var f := fighter(Vector3(cos(a)*14,0,sin(a)*14),Color(0.65,0.15,0.22))
		f.set_meta("health", 25.0+wave*5)
		if wave%5==0 and i==0:
			f.scale = Vector3.ONE*2
			f.set_meta("health",200.0)
		if i%3==1:
			f.set_meta("speed",3.5)
			f.scale=Vector3.ONE*0.8
		elif i%3==2:
			f.set_meta("speed",1.5)
			f.set_meta("health",65.0+wave*6)
			f.scale=Vector3.ONE*1.3
		else:
			f.set_meta("speed",2.3)
		foes.append(f)

func skill(i: int):
	if cooldown>0 or hp<=0:
		return
	cooldown = [0.5,2.0,5.0][i]
	if i==2:
		hp = minf(100,hp+30)
		return
	for f in foes.duplicate():
		if f.position.distance_to(hero.position)<[3.0,6.0][i]:
			damage(f, [35.0,55.0][i]+level*5+power*12)

func damage(f: Node3D, amount: float):
	var h: float = f.get_meta("health")-amount
	f.set_meta("health",h)
	if h<=0:
		if rng.randf()<0.25 or f.scale.x>=2.0:
			var chest := Node3D.new()
			add_child(chest)
			chest.position=f.position
			block(chest,Vector3(0.9,0.65,0.65),Color(0.4,0.23,0.09),Vector3(0,0.35,0))
			block(chest,Vector3(0.94,0.15,0.69),Color.GOLD,Vector3(0,0.7,0))
			loot.append(chest)
		foes.erase(f)
		f.queue_free()
		gold+=10
		xp+=10
		if xp>=50:
			xp-=50
			level+=1
			hp=minf(100,hp+15)

func _unhandled_input(event):
	if event is InputEventScreenTouch and event.pressed:
		move_to(event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		move_to(event.position)

func move_to(p: Vector2):
	var o := camera.project_ray_origin(p)
	var d := camera.project_ray_normal(p)
	if absf(d.y)>0.001:
		target = o+d*(-o.y/d.y)
		target.x=clampf(target.x,-18,18)
		target.z=clampf(target.z,-18,18)

func _process(delta):
	if hp<=0:
		status.text="Поражение — волна %d" % wave
		return
	cooldown=maxf(0,cooldown-delta)
	timer+=delta
	shop.text="Купить усиление: %d" % (40+power*20)
	if hero.position.distance_to(target)>0.2:
		hero.rotation.y=atan2(target.x-hero.position.x,target.z-hero.position.z)
		hero.get_child(0).position.y=0.9+sin(timer*12)*0.08
	hero.position=hero.position.move_toward(target,delta*6)
	camera.position=hero.position+Vector3(9,15,12)
	for f in foes:
		var dist := f.position.distance_to(hero.position)
		f.rotation.y=atan2(hero.position.x-f.position.x,hero.position.z-f.position.z)
		f.get_child(0).position.y=0.9+sin(timer*10+f.position.x)*0.09
		if dist>1.5:
			f.position=f.position.move_toward(hero.position,delta*float(f.get_meta("speed",2.3)))
		else:
			hp-=delta*maxf(0.8,3.0-armor*0.25)
	for chest in loot.duplicate():
		if chest.position.distance_to(hero.position)<1.6:
			gold+=rng.randi_range(15,45)
			if rng.randf()<0.3:
				power+=1
			loot.erase(chest)
			chest.queue_free()
	if foes.is_empty():
		spawn_wave()
	status.text="HP %d   Уровень %d   Золото %d   Волна %d" % [hp,level,gold,wave]
