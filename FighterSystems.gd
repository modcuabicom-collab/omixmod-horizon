extends Node3D

var cam
var sonic_player=AudioStreamPlayer.new()
var flare_player=AudioStreamPlayer.new()
var sonic_armed=true
var boom_banner=0.0
var flares=[]
var flare_mesh=SphereMesh.new()
var locked_target=null
var locked_type=""
var overlay=Control.new()
var font=ThemeDB.fallback_font
var bold=FontVariation.new()

func _init():
	bold.base_font=font
	bold.variation_embolden=.65
	flare_mesh.radius=0.55
	flare_mesh.height=1.1
	flare_mesh.radial_segments=6
	flare_mesh.rings=3
	var mat=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=Color("ffdf80")
	mat.emission_enabled=true
	mat.emission=Color("ff9429")
	mat.emission_energy_multiplier=4.5
	flare_mesh.material=mat

func setup(camera):
	cam=camera
	add_child(sonic_player)
	sonic_player.stream=load("res://sonic_boom.wav")
	sonic_player.volume_db=0.0
	add_child(flare_player)
	flare_player.stream=load("res://flare.wav")
	flare_player.volume_db=-3.0
	overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.draw.connect(_draw_radar)
	add_child(overlay)

func reset():
	sonic_armed=true
	boom_banner=0.0
	locked_target=null
	locked_type=""
	for f in flares:
		if is_instance_valid(f.node):f.node.queue_free()
	flares.clear()
	overlay.queue_redraw()

func is_fighter(plane_idx):
	return plane_idx in [8,9]

func launch_flares(d,plane_idx):
	if not is_fighter(plane_idx) or not d:return
	flare_player.play()
	var right=Vector3(cos(d.heading),0.0,sin(d.heading))
	var fwd=d.forward()
	for side in [-1.0,1.0]:
		var m=MeshInstance3D.new()
		m.mesh=flare_mesh
		m.position=d.pos+right*side*2.2-fwd*3.5-Vector3.UP*0.8
		m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		var v=d.vel*0.55+right*(side*22.0+randf_range(-4.0,4.0))-Vector3.UP*14.0-fwd*12.0
		flares.append({"node":m,"vel":v,"age":0.0,"life":3.2})

func toggle_lock(plane_idx,traffic,mp,ships):
	if not is_fighter(plane_idx) or not is_instance_valid(cam):return
	if locked_target!=null:
		locked_target=null
		locked_type=""
		overlay.queue_redraw()
		return
	var best=null
	var best_kind=""
	var best_dist=1e9
	var candidates=[]
	if mp and mp.enabled:
		for p in mp.pilots.values():
			if is_instance_valid(p.node) and p.node.visible:
				candidates.append([p,"mp"])
	if traffic and traffic.enabled:
		for p in traffic.planes.values():
			if is_instance_valid(p.node) and p.node.visible:
				candidates.append([p,"air"])
	if ships and ships.enabled:
		for s in ships.ships.values():
			if is_instance_valid(s.node) and s.node.visible:
				candidates.append([s,"sea"])
	for c in candidates:
		var obj=c[0]
		var wpos=obj.node.position
		if cam.is_position_behind(wpos):continue
		var dist=cam.global_position.distance_to(wpos)
		if dist<best_dist and dist<70000.0:
			best_dist=dist
			best=obj
			best_kind=c[1]
	locked_target=best
	locked_type=best_kind
	overlay.queue_redraw()

func tick(d,plane_idx,dt):
	if boom_banner>0.0:boom_banner=maxf(0.0,boom_banner-dt)
	if is_fighter(plane_idx) and d and not d.ground:
		var kmh=d.speed*3.6
		if sonic_armed and kmh>=1225.0:
			sonic_armed=false
			boom_banner=3.0
			sonic_player.play()
		elif not sonic_armed and kmh<1150.0:
			sonic_armed=true
	else:
		locked_target=null
		locked_type=""

	for i in range(flares.size()-1,-1,-1):
		var f=flares[i]
		f.age+=dt
		if f.age>=f.life or not is_instance_valid(f.node):
			if is_instance_valid(f.node):f.node.queue_free()
			flares.remove_at(i)
			continue
		f.vel.y-=9.81*dt
		f.vel*=maxf(0.0,1.0-dt*0.75)
		f.node.position+=f.vel*dt
		var sc=maxf(0.1,1.0-f.age/f.life)
		f.node.scale=Vector3.ONE*sc

	if locked_target!=null and (not is_instance_valid(locked_target.node) or not locked_target.node.visible):
		locked_target=null
		locked_type=""
	overlay.queue_redraw()

func _draw_radar():
	if not is_instance_valid(cam):return
	if locked_target!=null and is_instance_valid(locked_target.node):
		var wpos=locked_target.node.position
		if not cam.is_position_behind(wpos):
			var screen=cam.unproject_position(wpos)
			if Rect2(0,0,1280,720).has_point(screen):
				var r=Rect2(screen-Vector2(20,20),Vector2(40,40))
				var col=Color("51e3c3")
				overlay.draw_rect(r,col,false,2.0)
				overlay.draw_line(screen+Vector2(-28,0),screen+Vector2(-20,0),col,2.0)
				overlay.draw_line(screen+Vector2(20,0),screen+Vector2(28,0),col,2.0)
				overlay.draw_line(screen+Vector2(0,-28),screen+Vector2(0,-20),col,2.0)
				overlay.draw_line(screen+Vector2(0,20),screen+Vector2(0,28),col,2.0)
				var dist_km=cam.global_position.distance_to(wpos)/1000.0
				var tname=""
				var spd_txt=""
				if locked_type=="mp":
					tname=locked_target.captain
					spd_txt="ALT %d ft"%roundi(locked_target.alt*3.28084)
				elif locked_type=="air":
					tname=locked_target.call
					spd_txt="%d km/sa"%roundi(locked_target.speed*3.6)
				else:
					tname=locked_target.name
					spd_txt="%.1f kt"%locked_target.sog
				var txt="RADAR KİLİDİ  ·  %s  ·  %.1f km  ·  %s"%[tname,dist_km,spd_txt]
				var sz=bold.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,12)
				var box=Rect2(screen+Vector2(-sz.x*0.5-8,26),Vector2(sz.x+16,20))
				overlay.draw_rect(box,Color("071a29d8"))
				overlay.draw_rect(box,col,false,1.2)
				overlay.draw_string(bold,box.position+Vector2(8,14),txt,HORIZONTAL_ALIGNMENT_LEFT,-1,12,col)
