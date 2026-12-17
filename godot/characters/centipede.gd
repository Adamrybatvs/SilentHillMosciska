## Both ends can lead. Sample the leader's trail by distance so the ribs follow around corners.
extends Node3D

const Model = preload("res://characters/nocturne.gd")
const COUNT := 10
const STEP := 0.66
const LENGTH := STEP*(COUNT-1)
const VOICES := [preload("res://characters/spider/whisper_1.mp3"),
	preload("res://characters/spider/whisper_2.mp3"),preload("res://characters/spider/whisper_3.mp3")]
enum Phase { STALK, LISTEN, RUSH, STARE, FLEE }
@onready var nav := get_node("../Spiders")
@onready var cam: Camera3D = get_parent().player.cam
var phase := Phase.STALK
var timer := 0.0
var clock := 0.0
var repath := 0.0
var stride := 0.0
var lift := 0.0
var backwards := false
var trail := PackedVector3Array()
var route := PackedVector3Array()
var heads: Array[Node3D] = []
var masks: Array[MeshInstance3D] = []
var chorus: Array[AudioStreamPlayer3D] = []
var slap := AudioStreamPlayer3D.new()
var torsos: Array[MeshInstance3D] = []
var spines: Array[MeshInstance3D] = []
var throats: Array[MeshInstance3D] = []
var arms: Array[MeshInstance3D] = []
var forearms: Array[MeshInstance3D] = []
var hands: Array[MeshInstance3D] = []
var tick := 0.0

func _ready() -> void:
	var atmosphere = get_node("../Atmosphere")
	atmosphere.mode_changed.connect(_mode)
	_mode(atmosphere.mode)

func _mode(mode: String) -> void:
	reset()
	if mode == "night" and heads.is_empty():
		_build()
	set_physics_process(mode == "night")

func reset() -> void:
	hide()
	for voice in chorus:
		voice.stop()
	if slap.is_inside_tree():
		slap.stop()
	trail.clear()
	route.clear()
	backwards = false
	lift = 0
	clock = 0
	stride = 0
	tick = 0
	repath = 0
	phase = Phase.STALK
	timer = 2.5

func _spawn(player: Vector3) -> void:
	for i in 5:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,randf_range(-0.45,0.45)+PI*randi_range(0,1))
		var path: PackedVector3Array = nav.nav_path(player,player+dir*23)
		if path.size()<2 or path[0].distance_to(player)>2 or not nav._connected(path[-1]):
			continue
		var distance := 0.0
		for j in range(1,path.size()):
			var size := path[j-1].distance_to(path[j])
			if distance+size >= 12:
				trail = path.slice(j)
				trail.insert(0,path[j-1].move_toward(path[j],12-distance))
				if trail[0].distance_to(player)>9 and trail[-1].distance_to(trail[0])>LENGTH+1:
					show()
					return
				trail.clear()
				break
			distance += size

func _sample(d: float) -> Vector3:
	for j in range(1,trail.size()):
		var span := trail[j-1].distance_to(trail[j])
		if d <= span:
			return trail[j-1].move_toward(trail[j],d)
		d -= span
	return trail[-1]

func _reverse(flee: bool) -> void:
	var tail := _sample(LENGTH)
	var heading := (tail-_sample(LENGTH-0.4)).normalized()
	var d := 0.0
	for j in range(1,trail.size()):
		d += trail[j-1].distance_to(trail[j])
		if d >= LENGTH:
			trail.resize(j)
			break
	trail.append(tail)
	trail.reverse()
	backwards = not backwards
	if not flee:
		phase = Phase.STALK
		repath = 0
		return
	route = nav.nav_path(tail,tail+heading*18)
	phase = Phase.FLEE
	timer = 5.0

func _move(distance: float) -> void:
	var pos := trail[0]
	while distance>0 and not route.is_empty():
		var next := pos.move_toward(route[0],distance)
		var step := pos.distance_to(next)
		distance -= step
		stride += step
		pos = next
		if pos.is_equal_approx(route[0]):
			route.remove_at(0)
		else:
			break
	if pos.distance_to(trail[0])<0.0001:
		return
	if trail[0].distance_to(trail[1])<0.09:
		trail[0] = pos
	else:
		trail.insert(0,pos)
	if trail.size()>100:
		trail.resize(100)
	if stride>=tick:
		tick = stride+randf_range(0.23,0.43)
		slap.position = pos
		slap.pitch_scale = randf_range(0.68,1.22)
		slap.play()

func _physics_process(dt: float) -> void:
	if not nav.nav_ok:
		return
	var player: Vector3 = get_parent().player.global_position
	timer -= dt
	if not visible:
		if timer>0:
			return
		_spawn(player)
		timer = 1.0
		if not visible:
			return
	clock += dt
	repath -= dt
	var dist := player.distance_to(trail[0])
	if dist>43:
		reset()
		return
	var gaze := -cam.global_basis.z.dot(cam.global_position.direction_to(trail[0]+Vector3.UP*0.55))
	if phase == Phase.STALK and (dist<5 or (dist<11 and gaze>0.83)):
		phase = Phase.LISTEN
		timer = 1.65
	elif phase == Phase.LISTEN and timer<=0:
		phase = Phase.RUSH
		timer = 3.2
	elif phase == Phase.RUSH and (dist<1.38 or timer<=0):
		phase = Phase.STARE
		timer = 1.55
	elif phase == Phase.STARE and timer<=0:
		_reverse(true)
	elif phase == Phase.FLEE and (timer<=0 or route.is_empty()):
		_reverse(false)
	if phase in [Phase.STALK,Phase.RUSH]:
		if repath<=0:
			route = nav.nav_path(trail[0],player)
			repath = 0.17 if phase==Phase.RUSH else 0.6
		_move(minf(maxf(dist-1.32,0),dt*(6.9 if phase==Phase.RUSH else 1.48)))
	elif phase==Phase.FLEE:
		_move(dt*4.5)
	lift = move_toward(lift,1.0 if phase==Phase.STARE else 0.0,dt*4.3)
	_pose(dt)
	for i in chorus.size():
		var voice := chorus[i]
		voice.position = heads[i*4].position
		if not voice.playing and clock>0.65*i:
			voice.play()

func _build() -> void:
	for i in COUNT:
		torsos.append(Model.part(self,"Ribs"))
		if i>0:
			spines.append(Model.part(self,"Disc"))
		throats.append(Model.part(self,"Gullet"))
		for side in ["Left","Right"]:
			arms.append(Model.part(self,"Humerus"))
			forearms.append(Model.part(self,"Radius"))
			hands.append(Model.part(self,side+"Palm"))
		var head := Node3D.new()
		add_child(head)
		heads.append(head)
		masks.append(Model.part(head,"Choir" if i%3==0 else "Mourner"))
	for i in VOICES.size():
		var voice := AudioStreamPlayer3D.new()
		add_child(voice)
		voice.bus = &"SFX"
		voice.stream = VOICES[i]
		voice.volume_db = -11
		voice.pitch_scale = 0.65+0.19*i
		voice.unit_size = 3
		voice.max_distance = 15
		chorus.append(voice)
	add_child(slap)
	slap.bus = &"SFX"
	slap.stream = _sound()
	slap.unit_size = 5
	slap.max_distance = 21
	slap.volume_db = -5

func _sound() -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	var bytes := PackedByteArray()
	bytes.resize(6000)
	var rng := RandomNumberGenerator.new()
	rng.seed = 131
	for i in 3000:
		var t := i/22050.0
		var click := rng.randf_range(-1,1)*(exp(-t*160)+0.4*exp(-absf(t-0.034)*210))
		var thud := sin(t*(1090-3400*t))*exp(-t*39)
		bytes.encode_s16(i*2,int(15000*(click+thud)))
	wav.data = bytes
	return wav

func _pose(dt: float) -> void:
	var prev := Vector3.ZERO
	for j in COUNT:
		var i := COUNT-1-j if backwards else j
		var d := STEP*j
		var floor_pos := _sample(d)-Vector3.UP*0.095
		var forward := _sample(d+0.22).direction_to(_sample(maxf(0,d-0.22)))
		forward.y = 0
		if forward.length_squared()<0.001:
			forward = Vector3.FORWARD
		forward = forward.normalized()
		var right := forward.cross(Vector3.UP)
		var frame := Basis(right,Vector3.UP,-forward)
		var wave := stride*6.4-j*1.41
		var raise := lift*maxf(0,1.0-j*0.43)
		var p := floor_pos+Vector3.UP*(0.39+0.043*sin(wave)+raise*0.77+0.018*cos(clock*4-i))
		p += right*(0.115*sin(wave*0.51)+0.04*sin(clock*2+i))
		if j>0:
			Model.span(spines[j-1],prev,p)
		prev = p
		torsos[i].transform = Transform3D(frame,p)
		for s: int in [-1,1]:
			var out := right*s
			var shoulder := p+out*0.176+forward*0.13
			var beat := wave+(PI if s<0 else 0.0)
			var wrist := floor_pos+out*(0.72+0.08*cos(beat))+forward*(0.14+0.23*sin(beat))
			wrist.y += 0.057+0.184*maxf(0,cos(beat))+raise*0.44
			var elbow := p+out*(0.57+0.085*sin(beat))-forward*0.25
			elbow.y += 0.17+0.12*cos(beat)+0.05*sin(clock*4+i)
			var index := 2*i + (1 if s>0 else 0)
			Model.span(arms[index],shoulder,elbow)
			Model.span(forearms[index],elbow,wrist)
			hands[index].transform = Transform3D(frame,wrist)
		var end := j==0 or j==COUNT-1
		var head := heads[i]
		var side := 1 if i%2==0 else -1
		var offset := forward*(0.35 if j==0 else -0.35) if end else right*side*0.235
		head.position = p+offset+Vector3.UP*(0.29+0.08*raise+0.09*sin(clock*3+i))
		Model.span(throats[i],p,head.position)
		var gaze := head.position.direction_to(cam.global_position)
		var awake := smoothstep(j*0.15,j*0.15+0.36,clock)
		if phase==Phase.LISTEN:
			awake = smoothstep(j*0.13,j*0.13+0.19,1.65-timer)
		var aim := offset.normalized().lerp(gaze,awake).normalized()
		if aim.length_squared()<0.01 or absf(aim.y)>0.999:
			aim = forward
		var roll := (0.32 if end else 1.21)*side+0.13*sin(clock*2+i*3)
		if i%4==2:
			roll += PI
		var rot := Basis.looking_at(aim,Vector3.UP)*Basis(Vector3.BACK,roll+raise*1.72)
		head.quaternion = head.quaternion.slerp(rot.get_rotation_quaternion(),1-exp(-dt*13)) if clock>dt else rot.get_rotation_quaternion()
		var size := 1.65 if end else 1.46
		var basis := Basis(head.quaternion)*Basis.from_scale(Vector3(size,size*(1.15+0.11*cos(i)),size))
		head.basis = basis
		var gape := clampf(0.25+0.21*sin(clock*4.8+i*2.7)+0.68*raise,0.06,1)
		masks[i].set_instance_shader_parameter("gape",gape)
