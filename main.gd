extends Node3D
const Fleet=preload("res://Fleet.gd")
const Dynamics=preload("res://Dynamics.gd")
const Map=preload("res://Terrain.gd")
const SkySystem=preload("res://Sky.gd")
const Airport=preload("res://Airport.gd")
var gauge=preload("res://Instrument.gd").new()
var cam=Camera3D.new()
var audio=AudioStreamPlayer.new()
var explosion_audio=AudioStreamPlayer.new()
var gear_audio=AudioStreamPlayer.new()
var approach_audio=AudioStreamPlayer.new()
const Impact=preload("res://Impact.gd")
var impact
var blast_texture=Impact.noise_map()
var sky=SkySystem.new()
var landing_light=SpotLight3D.new()
var menu=preload("res://FlightMenu.gd").new()
var settings=preload("res://FlightSettings.gd").new()
var gpws=preload("res://GPWS.gd").new()
var fighter_sys=preload("res://FighterSystems.gd").new()
var flight_log=preload("res://FlightLog.gd").new()
var chat_input=LineEdit.new()
var plane=OptionButton.new()
var weather=OptionButton.new()
var paint=OptionButton.new()
const MP_URL="wss://omixmod-horizon.onrender.com"
var quality=OptionButton.new()
var captain=LineEdit.new()
var mp_toggle=Button.new()
var dep=LineEdit.new()
var dest=LineEdit.new()
var notice=Label.new()

var badge=Label.new()
var details=Label.new()
var atlas
var traffic
var ships
var mp
var traffic_enabled=true
var ships_enabled=true
var traffic_labels=true
var master_volume=1.0
var towns
var ports=[]
var fields=[]
var runways=[]
var sea
var craft
var map
var d
var ll=Vector2.ZERO
var view=1
var hud_enabled=true
var free_yaw=0.4
var free_pitch=0.22
var free_dist=1.6
var free_pan=Vector3.ZERO
var cockpit_yaw=0.0
var cockpit_pitch=0.0
var view_hint=0.0
var approach_warned=false
var warn_banner=0.0
var landing_banner=0.0
var was_landed=false
var log_save_timer=0.0
var paused=false
var preparing_origin=false
var approach=false
var tour=false
var polar=false
var orbit=.45
var quiet=false
var demo=false
func panel(bg,pad):
	var b=StyleBoxFlat.new()
	b.bg_color=Color(bg)
	b.set_corner_radius_all(10)
	b.set_content_margin_all(pad)
	return b
func search(q,widget):
	var hits=menu.places.find_airports(q)
	menu.choose(widget,hits[0][0] if hits.size() else -1)
	refresh()
func selected(w):
	return ports[w.get_meta("airport")]
func ready_to_fly():
	return dep.get_meta("airport",-1)>=0 and dest.get_meta("airport",-1)>=0
func refresh():
	for button in menu.actions:button.disabled=not ready_to_fly()
	if not ready_to_fly():
		details.text="Kalkış ve varış için birer havalimanı seç."
		menu.distance_label.text=""
		return
	var a=selected(dep)
	var b=selected(dest)
	menu.distance_label.text="%.0f km"%nav(Vector2(a[3],a[2]),b).x
	details.text="Kalkış pisti %s   ·   %d × %d m"%[a[8],a[4],a[5]]
	if not a[9]:details.text+="   ·   Yaklaşık"
	if a[8]=="SIM" or b[8]=="SIM":details.text="Temsili pist   ·   "+("Kalkış " if a[8]=="SIM" else "")+("Varış" if b[8]=="SIM" else "")
	if absf(a[2])>=85 or absf(b[2])>=85:details.text="Kutup meydanı   ·   Yalnızca yerel uçuş"
	if a[4]<Fleet.MIN_RUNWAY[plane.selected]:details.text+="   ·   Kısa pist"
	details.tooltip_text=details.text
func _ready():
	# Keep HUD coordinates independent of the display's native 3D resolution.
	var window=get_window()
	window.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	window.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
	window.content_scale_size=Vector2i(1280,720)
	quiet="--test" in OS.get_cmdline_user_args()
	demo="--demo" in OS.get_cmdline_user_args()
	ports=JSON.parse_string(FileAccess.get_file_as_string("res://ports.json"))
	towns=JSON.parse_string(FileAccess.get_file_as_string("res://towns.json"))
	add_child(cam)
	add_child(landing_light)
	landing_light.hide()
	landing_light.light_color=Color("fff3db")
	landing_light.light_energy=105.
	landing_light.spot_angle=21.
	landing_light.spot_range=145.
	landing_light.spot_attenuation=.7
	landing_light.spot_angle_attenuation=1.65
	add_child(gauge)
	gauge.mouse_filter=Control.MOUSE_FILTER_IGNORE
	cam.far=80000.
	cam.near=.22
	cam.fov=54
	add_child(sky)
	sky.setup(cam)
	add_child(audio)
	audio.stream=load("res://engine.wav")
	add_child(explosion_audio)
	explosion_audio.stream=load("res://explosion.wav")
	explosion_audio.volume_db=-2.0
	add_child(gear_audio)
	gear_audio.stream=load("res://gear.wav")
	gear_audio.volume_db=-4.0
	add_child(approach_audio)
	approach_audio.stream=load("res://approach_warn.wav")
	approach_audio.volume_db=-1.0
	add_child(menu)
	menu.setup(self)
	add_child(settings)
	settings.setup(self)
	add_child(gpws)
	add_child(fighter_sys)
	fighter_sys.setup(cam)
	flight_log.load_log()
	chat_input.placeholder_text="Telsiz mesajı yaz ve Enter'a bas (Esc: İptal)"
	chat_input.position=Vector2(22,468)
	chat_input.size=Vector2(420,34)
	chat_input.add_theme_font_size_override("font_size",13)
	chat_input.add_theme_color_override("font_color",Color("f4f8ff"))
	chat_input.add_theme_stylebox_override("normal",panel("071a29e8",8))
	chat_input.add_theme_stylebox_override("focus",panel("0d283df2",8))
	chat_input.text_submitted.connect(_on_chat_submit)
	chat_input.hide()
	add_child(chat_input)
	plane.item_selected.connect(rebuild)
	paint.item_selected.connect(rebuild)
	for pair in [[notice,Vector2(22,620),16],[badge,Vector2(569,602),17]]:
		var l=pair[0]
		add_child(l)
		l.position=pair[1]
		l.add_theme_font_size_override("font_size",pair[2])
		l.add_theme_stylebox_override("normal",panel("071a29da",10))
		l.hide()
	rebuild()
	show_menu()
	if quiet:checks()
	if demo:start(false)
func rebuild(_i=0):
	if craft:craft.queue_free()
	craft=Fleet.new()
	add_child(craft)
	paint.disabled=plane.selected in [5,8,9]
	paint.tooltip_text="Modelin özgün kaplaması kullanılıyor" if paint.disabled else ""
	craft.create(plane.selected,["1165b4","cd313c","008578","db972b","374357"][paint.selected])
	refresh()
func show_menu():
	impact=null
	landing_light.hide()
	preparing_origin=false
	settings.close()
	settings.hide()
	gpws.reset()
	fighter_sys.reset()
	chat_input.hide()
	chat_input.text=""
	if map and not map.credits.is_empty():menu.terrain_credits=map.credits
	if atlas:
		atlas.stop()
		atlas=null
	if traffic:
		traffic.stop()
		traffic=null
	if ships:
		ships.stop()
		ships=null
	if mp:
		mp.stop()
		mp=null
	if map:
		map.active=false
		map.queue_free()
		map=null
	d=null
	gauge.hide()
	gauge.flight=null
	sky.req.cancel_request()
	sky.thunder.stop()
	audio.stop()
	explosion_audio.stop()
	gear_audio.stop()
	approach_audio.stop()
	sky.configure(1,null,0,1)
	craft.show()
	craft.rig.apply(1.)
	craft.transform=Transform3D(Basis.IDENTITY,Vector3(0,1950,0))
	menu.show()
	badge.show()
	notice.hide()
func prepare_departure():
	menu.finish()
	if not ready_to_fly() or not menu.visible:return
	var a=selected(dep)
	var b=selected(dest)
	if absf(a[2])>=85 or absf(b[2])>=85:
		start(false)
		return
	var panel_node=preload("res://RouteDownload.gd").new()
	add_child(panel_node)
	panel_node.begin(self)

func wait_for_origin():
	preparing_origin=true
	audio.stream_paused=true

func start(is_app,city=false):
	impact=null
	preparing_origin=false
	menu.finish()
	if not ready_to_fly():return
	if atlas:
		atlas.stop()
		atlas=null
	if traffic:
		traffic.stop()
		traffic=null
	if ships:
		ships.stop()
		ships=null
	if mp:
		mp.stop()
		mp=null
	if map:
		map.active=false
		map.queue_free()
	sky.req.cancel_request()
	fields=[selected(dep)]
	gauge.departure=menu.places.city(selected(dep))
	gauge.destination=menu.places.city(selected(dest))
	if selected(dest)!=fields[0]:fields.append(selected(dest))
	approach=is_app
	tour=city
	var a=fields[-1] if approach or city else fields[0]
	polar=absf(a[2])>=85
	map=Map.new()
	map.forest.configure(quality.selected)
	add_child(map)
	if polar:
		map.center=Vector2(a[3],a[2])
		map.source="Kutup / yerel"
		map.airfields=fields
		map.online=false
	else:map.setup(Vector2(a[3],a[2]),fields,"",not quiet)
	sea=preload("res://Ocean.gd").new()
	sea.setup(quality.selected)
	map.horizon.ocean=sea.mat
	map.add_child(sea)
	runways=[]
	for field in fields:
		var r=Airport.new()
		map.add_child(r)
		r.build(field)
		runways.append(r)
	d=Dynamics.new()
	d.init(Fleet.TYPES[plane.selected],a,approach)
	atlas=preload("res://Atlas.gd").new()
	add_child(atlas)
	atlas.radius_limit=quality.selected+1
	atlas.setup(map,towns,cam,d,not quiet and not polar)
	traffic=preload("res://LiveTraffic.gd").new()
	add_child(traffic)
	traffic.setup(map,cam,not quiet and not polar)
	traffic.set_enabled(traffic_enabled)
	traffic.set_labels(traffic_labels)
	atlas.traffic=traffic
	ships=preload("res://LiveShips.gd").new()
	add_child(ships)
	ships.setup(map,cam,not quiet and not polar)
	ships.set_enabled(ships_enabled)
	ships.set_labels(traffic_labels)
	atlas.ships=ships
	mp=preload("res://MultiplayerSync.gd").new()
	add_child(mp)
	mp.setup(map,cam,MP_URL,captain.text,plane.selected,paint.selected,mp_toggle.button_pressed and not quiet and not polar)
	atlas.mp=mp
	if city:
		var target=Vector2.ZERO
		var score=-1e9
		for dx in range(-1,2):
			for dy in range(-1,2):
				for town in towns.get("%d,%d"%[floori(a[3])+dx,floori(a[2])+dy],[]):
					var v=map.xy(Vector2(town[1],town[2]))
					var weight=log(1.+town[3])-v.length()/9600.
					if weight>score and v.length()<45000:
						target=v
						score=weight
		d.heading=PI*.5
		d.pos=Vector3(target.x-1750,a[7]+850,target.y+120)
		d.ground=false
		d.gear_down=false
		d.gear=0.
		d.flap=0
		d.agl=850
		d.speed=d.vr*1.48
		d.vel=d.forward()*d.speed
		var force=.5*1.225*exp(-d.pos.y/9390.)*d.speed*d.speed*d.t[2]
		var coeff=d.t[1]*9.81/force
		d.pitch=(coeff-.24)/5.45
		d.power=clampf(force*(d.t[8]+d.t[9]*coeff*coeff)/d.t[3]*1.1,0,1)
		d.spool=d.power
	update_geo()
	if not polar:map.update_city_lights(ll,towns)
	set_view(1)
	craft.show()
	hud_enabled=true
	paused=false
	sky.configure(weather.selected,d,a[7],quality.selected)
	sky.set_time_mode(3 if menu.night.button_pressed else sky.time_mode)
	gpws.reset()
	fighter_sys.reset()
	chat_input.hide()
	chat_input.text=""
	menu.hide()
	badge.hide()
	notice.hide()
	settings.close()
	settings.sync()
	settings.show()
	audio.play()
	get_viewport().gui_release_focus()
func update_geo():
	if polar:ll=map.center
	else:ll=Vector2(wrapf(map.center.x+d.pos.x/(Map.M*cos(deg_to_rad(map.center.y))),-180,180),map.center.y-d.pos.z/Map.M)
	if not polar and absf(ll.y)>85:
		d.result="85° enlem sınırı"
		return
	if not polar and (absf(d.pos.x)>6500 or absf(d.pos.z)>6500):
		var shift=Vector3(d.pos.x,0,d.pos.z)

		d.pos-=shift
		sky.drift+=Vector2(shift.x,shift.z)
		map.center=ll
		map.forest.dirty=true
		map.origin_offset+=Vector2(shift.x,shift.z)
		map.terrain_mat.set_shader_parameter("origin_offset",map.origin_offset)
		for node in atlas.blocks.values():node.position-=shift
		for obj in map.tiles.values():obj[1].position-=shift
		map.horizon.shift_origin(shift)

	for i in fields.size():
		var p=map.xy(Vector2(fields[i][3],fields[i][2]))
		runways[i].position=Vector3(p.x,fields[i][7],p.y)
		runways[i].visible=p.length()<70000
	if not polar:
		map.update_area(ll)
		map.update_city_lights(ll,towns)
func nav_ll(pt,dest_ll):
	var lat=deg_to_rad(pt.y)
	var dest_lat=deg_to_rad(dest_ll.y)
	var delta=deg_to_rad(dest_ll.x-pt.x)
	var h=pow(sin((dest_lat-lat)*.5),2)+cos(lat)*cos(dest_lat)*pow(sin(delta*.5),2)
	return Vector2(12742*asin(sqrt(clampf(h,0,1))),fposmod(rad_to_deg(atan2(sin(delta)*cos(dest_lat),cos(lat)*sin(dest_lat)-sin(lat)*cos(dest_lat)*cos(delta))),360))
func nav(pt,a):
	return nav_ll(pt,Vector2(a[3],a[2]))
func apply_plane(idx):
	plane.select(idx)
	rebuild()
	if d:
		var profile=Fleet.TYPES[idx]
		d.t=profile
		d.limit_kmh=profile[10] if profile.size()>10 else 0.
		var alt=fields[-1][7] if approach or tour else fields[0][7]
		d.vr=profile[6]*exp(alt/19000.)
	if mp:mp.plane_id=idx
func apply_volume(val):
	master_volume=clampf(val,0.0,1.0)
	AudioServer.set_bus_mute(0,master_volume<=0.001)
	if master_volume>0.001:AudioServer.set_bus_volume_db(0,linear_to_db(master_volume))
func apply_weather(idx):
	weather.select(idx)
	if not d:return
	var a=fields[-1] if approach or tour else fields[0]
	sky.configure(idx,d,a[7],quality.selected)
func apply_quality(idx):
	quality.select(idx)
	sky.env.ssr_max_steps=[32,64,112][idx]
	sky.mat.set_shader_parameter("steps",[12,28,48][idx])
	if map:
		map.forest.configure(idx)
		map.forest.dirty=true
		map.forest.last_eye=Vector3.INF
	if sea:sea.setup(idx)
	if atlas:atlas.radius_limit=idx+1
func apply_traffic(on):
	traffic_enabled=on
	if traffic:traffic.set_enabled(on)
func apply_ships(on):
	ships_enabled=on
	if ships:ships.set_enabled(on)
func apply_traffic_labels(on):
	traffic_labels=on
	if traffic:traffic.set_labels(on)
	if ships:ships.set_labels(on)
	if atlas:atlas.queue_redraw()
func apply_time_mode(idx):
	sky.set_time_mode(idx)
	menu.night.set_pressed_no_signal(idx==3)
	if settings.is_open():settings.sync()
func apply_emergency(idx):
	if not d:return
	d.engine_fail=idx==1
	d.windshear=idx==2
func _on_chat_submit(txt):
	if mp:mp.send_chat(txt)
	chat_input.text=""
	chat_input.hide()
	get_viewport().gui_release_focus()
func set_view(v):
	view=posmod(v,5)
	if view==1:
		cockpit_yaw=0.0
		cockpit_pitch=0.0
	elif view==4:
		free_pan=Vector3.ZERO
	view_hint=2.5
	approach_warned=false
	warn_banner=0.0
	landing_banner=0.0
	was_landed=false
	log_save_timer=0.0
func _unhandled_input(e):
	if not d or impact or preparing_origin or settings.is_open():return
	if atlas and atlas.large and atlas.visible_map:return
	if e is InputEventMouseMotion:
		if view==1 and (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)):
			cockpit_yaw=clampf(cockpit_yaw-e.relative.x*0.004,-1.7,1.7)
			cockpit_pitch=clampf(cockpit_pitch-e.relative.y*0.004,-0.7,1.0)
		elif view==4:
			if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
				free_yaw=wrapf(free_yaw-e.relative.x*0.006,-PI,PI)
				free_pitch=clampf(free_pitch+e.relative.y*0.006,-1.45,1.45)
			elif Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE):
				var cb=cam.global_transform.basis
				var ps=maxf(0.15,free_dist*0.025)
				free_pan+=(-cb.x*e.relative.x+cb.y*e.relative.y)*ps
	elif e is InputEventMouseButton and view==4 and e.pressed:
		if e.button_index==MOUSE_BUTTON_WHEEL_UP:free_dist=maxf(0.45,free_dist*0.88)
		elif e.button_index==MOUSE_BUTTON_WHEEL_DOWN:free_dist=minf(18.0,free_dist*1.14)
func _unhandled_key_input(e):
	if not d or not e is InputEventKey or not e.pressed or e.echo:return
	if preparing_origin:
		if e.keycode==KEY_ESCAPE:show_menu()
		elif e.keycode in [KEY_ENTER,KEY_KP_ENTER]:
			preparing_origin=false
			audio.stream_paused=false
		return
	if chat_input.visible:
		if e.keycode==KEY_ESCAPE:
			chat_input.text=""
			chat_input.hide()
			get_viewport().gui_release_focus()
		return
	if impact and e.keycode not in [KEY_ESCAPE,KEY_R,KEY_P]:return
	if not impact:atlas.keypress(e.keycode)
	match e.keycode:
		KEY_ESCAPE:
			if impact:show_menu()
			else:settings.toggle()
		KEY_ENTER,KEY_KP_ENTER:
			if mp and mp.enabled and not settings.is_open():
				chat_input.show()
				chat_input.grab_focus()
		KEY_O:
			if not preparing_origin:settings.toggle()
		KEY_C:
			set_view(view+1)
			if settings.is_open():settings.sync()
		KEY_V:
			set_view(4 if view!=4 else 1)
			if settings.is_open():settings.sync()
		KEY_T:
			apply_time_mode((sky.time_mode+1)%4)
		KEY_J:
			if not paused:fighter_sys.launch_flares(d,plane.selected)
		KEY_TAB:
			if not paused:fighter_sys.toggle_lock(plane.selected,traffic,mp,ships)
		KEY_U:
			if view==1:hud_enabled=not hud_enabled
		KEY_P:
			paused=not paused
			audio.stream_paused=paused
		KEY_R:start(approach,tour)
		KEY_G:
			if not paused:
				var was_down=d.gear_down
				d.toggle_gear()
				if d.gear_down!=was_down:
					gear_audio.pitch_scale=1.0 if d.gear_down else 0.88
					gear_audio.play()
		KEY_F:
			d.flap=(d.flap+1)%3
			d.assist=false
		KEY_H:d.assist=false
		KEY_B:
			if not paused:toggle_ap()
		KEY_X:
			if not paused:toggle_speed_hold()
		KEY_Z:
			if not paused:toggle_alt_hold()
func axis(p,n):
	return float(Input.is_key_pressed(p))-float(Input.is_key_pressed(n))
func toggle_ap():
	if not d:return
	var route=nav_ll(ll,atlas.custom_target) if atlas and atlas.has_custom_target else nav(ll,fields[-1])
	d.toggle_ap(map.height(ll),route.y)
	if settings.is_open():settings.sync()
func toggle_speed_hold():
	if not d:return
	d.toggle_speed_hold()
	if settings.is_open():settings.sync()
func toggle_alt_hold():
	if not d:return
	d.toggle_alt_hold()
	if settings.is_open():settings.sync()
func _physics_process(dt):
	if not d or paused or preparing_origin or d.result!="":return
	var route_ap=nav_ll(ll,atlas.custom_target) if atlas and atlas.has_custom_target else nav(ll,fields[-1])
	d.ap_course=route_ap.y
	if d.ap_enabled and not d.ground and route_ap.x<5.5 and (not atlas or not atlas.has_custom_target):
		d.ap_enabled=false
		d.assist=true
		d.gear_down=true
		d.flap=2
	var i=0
	if fields.size()>1 and d.pos.distance_squared_to(runways[1].position)<d.pos.distance_squared_to(runways[0].position):i=1
	var delta=d.pos-runways[i].position
	var ctl=Vector3.ZERO if chat_input.visible else Vector3(axis(KEY_DOWN,KEY_UP),axis(KEY_D,KEY_A),axis(KEY_E,KEY_Q))
	var thr=0.0 if chat_input.visible else axis(KEY_W,KEY_S)
	var brk=false if chat_input.visible else Input.is_key_pressed(KEY_SPACE)
	d.step(dt,ctl,thr,brk,fields[i],Vector2(delta.x,delta.z),map.height(ll))
	if not d.ground:
		flight_log.total_sec+=dt
		flight_log.total_km+=(d.speed*dt)/1000.0
		log_save_timer+=dt
		if log_save_timer>=10.0:
			log_save_timer=0.0
			flight_log.save_log()
	if d.landed and not was_landed:
		was_landed=true
		var local_land=Vector2(delta.x,delta.z).rotated(-deg_to_rad(fields[i][6]))
		flight_log.grade_landing(d.touchdown,d.bank,local_land.x)
		landing_banner=7.0
	update_geo()
	if d.crashed:
		audio.stop()
		gear_audio.stop()
		explosion_audio.play()
		impact=Impact.new()
		map.add_child(impact)
		impact.start(d,blast_texture)
		landing_light.hide()
		craft.hide()
		gauge.hide()
		atlas.hide()
		atlas.pin_layer.hide()
		if traffic:traffic.set_enabled(false)
		if ships:ships.set_enabled(false)
		if mp:mp.enabled=false
		settings.close()
		settings.hide()
func _process(dt):
	var t=Fleet.TYPES[plane.selected]
	var span=maxf(t[4],t[5])
	if not d:
		orbit+=dt*.115
		cam.position=craft.position+Vector3(cos(orbit),.28,sin(orbit))*span*1.5
		cam.look_at(craft.position)
		cam.rotate_y(.25)
		badge.text="   %s     ·     %.1f m kanat açıklığı     ·     %d kg   "%[t[0],t[4],t[1]]
		if t.size()>10:badge.text+="·   %d km/sa   "%t[10]
		badge.position.x=886-badge.get_minimum_size().x*.5
		sky.advance(dt,cam,ll,null)
		craft.spin(dt,.1)
		return
	if impact:
		if not paused:
			impact.advance(minf(dt,.05),cam)
			sky.advance(dt,cam,ll,d)
			sea.advance(cam.position,map.origin_offset,d.wind,sky.storm,sky.timer,fields,runways)
		notice.visible=paused or impact.age>.85
		notice.text="DURAKLATILDI    /    P  Devam" if paused else "Yere çarpma    /    R  Yenile     Esc  Menü"
		notice.reset_size()
		notice.position.x=640-notice.size.x*.5
		return
	craft.position=d.pos
	craft.rig.apply(d.gear)
	craft.rotation=Vector3(d.pitch,-d.heading,d.bank)
	craft.set_vapor(d.speed*3.6)
	landing_light.visible=sky.night and d.gear>.5 and d.agl<145.
	if landing_light.visible:
		landing_light.transform=craft.transform.translated_local(Vector3(0,-t[7]*.28,-t[5]*.5))
		landing_light.rotate_object_local(Vector3.RIGHT,-.115)
	craft.visible=view!=1
	var b=Basis(Vector3.UP,-d.heading)
	if view==1:
		cam.global_transform=craft.global_transform.translated_local(Vector3(0,t[7]*.4,-span*.29))
		cam.rotate_object_local(Vector3.UP,cockpit_yaw)
		cam.rotate_object_local(Vector3.RIGHT,cockpit_pitch)
	elif view==4:
		var target=d.pos+Vector3.UP*span*.08+free_pan
		var off=Vector3(sin(free_yaw)*cos(free_pitch),sin(free_pitch),cos(free_yaw)*cos(free_pitch))*span*free_dist
		cam.position=target+off
		cam.look_at(target)
	else:
		cam.position=d.pos+b*([Vector3(0,.26,1.46),Vector3.ZERO,Vector3(1.25,.19,.35),Vector3(.67,.32,-1.32)][view]*span)
		if tour and view==0:
			cam.position=d.pos+b*Vector3(0,.69,1.44)*span
			cam.look_at(d.pos-Vector3.UP*span*.16)
		else:cam.look_at(d.pos+Vector3.UP*span*.08)
	if not paused:
		craft.spin(dt,d.spool)
		sky.advance(dt,cam,ll,d)
		gpws.step(d,dt)
		fighter_sys.tick(d,plane.selected,dt)
	sea.advance(cam.position,map.origin_offset,d.wind,sky.storm,sky.timer,fields,runways)
	audio.volume_db=-29+16*d.spool
	audio.pitch_scale=.63+d.spool*.92
	if not polar:atlas.tick(ll,dt)
	if not paused and not polar and traffic:traffic.tick(ll,dt)
	if not paused and not polar and ships:ships.tick(ll,dt)
	if not paused and not polar and mp:mp.tick(ll,d,dt)
	var route=nav_ll(ll,atlas.custom_target) if atlas and atlas.has_custom_target else nav(ll,fields[-1])
	gauge.destination=atlas.custom_label if (atlas and atlas.has_custom_target) else menu.places.city(selected(dest))
	gauge.flight=d
	gauge.course=route.y
	gauge.remaining=route.x
	gauge.position_ll=ll
	gauge.source=map.source
	atlas.remaining=route
	gauge.show()
	gauge.queue_redraw()
	var af=fields[-1]
	var delta=d.pos-runways[-1].position
	var local=Vector2(delta.x,delta.z).rotated(-deg_to_rad(af[6]))
	var show_hud=view==1 and hud_enabled
	atlas.hud_active=show_hud
	gauge.visor.visible=show_hud and not (atlas.large and atlas.visible_map)
	if gauge.visor.visible:
		gauge.visor.runway=fields[0] if d.ground and not d.landed and not approach else af
		gauge.visor.offset=local
		gauge.visor.queue_redraw()
	if view_hint>0.0:view_hint=maxf(0.0,view_hint-dt)
	if warn_banner>0.0:warn_banner=maxf(0.0,warn_banner-dt)
	if landing_banner>0.0:landing_banner=maxf(0.0,landing_banner-dt)
	var gspd=maxf(Vector2(d.vel.x,d.vel.z).length(),d.speed)
	if not d.ground and gspd>5.0 and not paused:
		var eta_sec=(route.x*1000.0)/gspd
		if route.x>5.0 and eta_sec>45.0:
			approach_warned=false
		elif eta_sec<=30.0 and eta_sec>2.0 and not approach_warned:
			approach_warned=true
			warn_banner=5.0
			approach_audio.play()
	var message=""
	if preparing_origin:
		var ready=atlas.blocks.size()
		if ready>=atlas.expected_blocks and ready>0:
			preparing_origin=false
			audio.stream_paused=false
		else:
			message="Kalkış bölgesi hazırlanıyor   %d / %d    •    Enter  Beklemeden uç"%[ready,atlas.expected_blocks]
	elif paused:message="DURAKLATILDI    /    P  Devam"
	elif d.result!="":message=d.result+"    /    R  Yenile     Esc  Menü"
	elif landing_banner>0.0 and not flight_log.last_summary.is_empty():message=flight_log.last_summary
	elif d.fuel<=0.0:message="YAKIT BİTTİ    •    Acil süzülüş inişi yap"
	elif d.engine_fail:message="MOTOR ARIZASI    •    İtki %42'ye düştü"
	elif gpws.banner_timer>0.0 and not gpws.banner_text.is_empty():message=gpws.banner_text
	elif fighter_sys.boom_banner>0.0:message="SONIC BOOM    •    Ses duvarı aşıldı!"
	elif d.gear_lock>0.:message="İniş takımı yerde kilitli"
	elif not d.ground and d.gear<1. and d.agl<120. and d.vel.y< -1.:message="G    •    İniş takımını aç"
	elif d.stall and not gauge.visor.visible:message="STALL    •    Burnu indir ve hız kazan"
	elif warn_banner>0.0:message="YAKLAŞMA UYARISI    •    Varışa ~30 sn kaldı"
	elif view_hint>0.0:message=["Takip Kamerası","Kokpit  ·  Sürükleyerek etrafa bak","Kanat Kamerası","Ön Kamera","Serbest Kamera  ·  Sol tık: Döndür  ·  Sağ tık: Kaydır  ·  Tekerlek: Yakınlaştır"][view]
	notice.visible=not message.is_empty()
	settings.toggle_btn.visible=not preparing_origin
	if notice.visible:
		notice.text=message
		notice.reset_size()
		notice.position.x=640-notice.size.x*.5
func checks():
	weather.select(2)
	for i in Fleet.TYPES.size():
		plane.select(i)
		rebuild()
		start(true)
		for j in (300 if i==0 else 15):
			await get_tree().process_frame
			if atlas.expected_blocks>0 and atlas.blocks.size()==atlas.expected_blocks and atlas.blocks.values().all(func(n):return n.finished):break
		print("VECTOR ",atlas.tiles.size()," ",atlas.closest," houses ",atlas.count_houses," roads ",atlas.count_roads)
		print("CHECK ",i," ",ll," tiles=",map.tiles.size()," height=",map.height(ll)," ",craft.get_child_count())
		for j in 12000:
			_physics_process(1./120.)
			if d.result!="":break
		print("LTAF ",d.result," ",d.touchdown)
		show_menu()
		await get_tree().process_frame
	start(false,true)
	for frame in 900:
		await get_tree().process_frame
		if atlas.expected_blocks>0 and atlas.blocks.size()==atlas.expected_blocks and atlas.blocks.values().all(func(n):return n.finished):break
	print("TOUR ",atlas.closest," ",atlas.count_houses," binalar ",atlas.count_roads," yollar ",d.agl)
	atlas.keypress(KEY_M)
	await get_tree().process_frame
	atlas.keypress(KEY_PLUS)
	await get_tree().process_frame
	show_menu()
	for code in ["KLAX","RJTT","YSSY","FAOR","SBGR","LTFM","NZSP"]:
		search(code,dep)
		start(false)
		await get_tree().process_frame
		print("FIELD ",fields[0][0]," ",ll, " ",d.result)
		show_menu()
		await get_tree().process_frame
	await get_tree().create_timer(.3).timeout
	get_tree().quit()
