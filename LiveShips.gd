extends Node3D

const M=111195.0
const MAX_SHIPS=28

var map
var cam
var enabled=true
var show_labels=true
var net=true
var socket=WebSocketPeer.new()
var req=HTTPRequest.new()
var busy=false
var subscribed_ll=Vector2.INF
var rest_timer=2.0
var reconnect_timer=1.0
var ships={}
var overlay=Control.new()
var font=ThemeDB.fallback_font
var bold=FontVariation.new()
var time_acc=0.0

func _init():
	bold.base_font=font
	bold.variation_embolden=.62

func setup(terrain_map,camera,online=true):
	map=terrain_map
	cam=camera
	net=online
	add_child(req)
	req.timeout=10
	req.request_completed.connect(_on_rest_response)
	overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.draw.connect(_draw_labels)
	add_child(overlay)
	if net and enabled:
		_connect_stream()

func _connect_stream():
	socket=WebSocketPeer.new()
	socket.handshake_headers=PackedStringArray(["User-Agent: omixmod-horizon/1.0 (flight-sim)"])
	subscribed_ll=Vector2.INF
	var err=socket.connect_to_url("wss://ais.openwaters.io/v1/stream")
	if err!=OK:
		reconnect_timer=6.0

func set_enabled(on):
	enabled=on
	visible=on
	overlay.visible=on and show_labels
	if not on:
		for s in ships.values():
			if is_instance_valid(s.node):s.node.visible=false
	elif net and socket.get_ready_state()==WebSocketPeer.STATE_CLOSED:
		_connect_stream()

func set_labels(on):
	show_labels=on
	overlay.visible=enabled and show_labels
	overlay.queue_redraw()

func stop():
	if socket.get_ready_state()==WebSocketPeer.STATE_OPEN or socket.get_ready_state()==WebSocketPeer.STATE_CONNECTING:
		socket.close()
	if req.get_http_client_status()!=HTTPClient.STATUS_DISCONNECTED:
		req.cancel_request()
	for s in ships.values():
		if is_instance_valid(s.node):s.node.queue_free()
	ships.clear()
	if is_instance_valid(overlay):overlay.queue_free()
	queue_free()

func _classify(code):
	var c=int(code)
	if c>=80 and c<=89:return "tanker"
	if c>=70 and c<=79:return "cargo"
	if c>=60 and c<=69:return "passenger"
	if c==36 or c==37:return "yacht"
	if c==30:return "fishing"
	if (c>=31 and c<=35) or (c>=50 and c<=59):return "tug"
	return "cargo" if c==0 else "vessel"

func _type_tr(kind):
	match kind:
		"tanker":return "Tanker"
		"cargo":return "Kargo"
		"passenger":return "Yolcu"
		"yacht":return "Yat"
		"fishing":return "Balıkçı"
		"tug":return "Römorkör"
		_:return "Gemi"

func _mat(hex,metal=0.15,rough=0.45):
	var m=StandardMaterial3D.new()
	m.albedo_color=Color(hex)
	m.metallic=metal
	m.roughness=rough
	return m

func _box(parent,pos,sz,mat):
	var mesh=MeshInstance3D.new()
	var bm=BoxMesh.new()
	bm.size=sz
	mesh.mesh=bm
	mesh.position=pos
	mesh.material_override=mat
	parent.add_child(mesh)
	return mesh

func _build_ship(kind,seed_id):
	var root=Node3D.new()
	var hull_dark=_mat("1e2a38",0.2,0.55)
	var hull_red=_mat("7a2424",0.1,0.55)
	var white=_mat("edf2f7",0.1,0.35)
	var glass=_mat("163048",0.2,0.15)
	var deck=_mat("394856",0.1,0.7)
	var orange=_mat("d97724",0.1,0.45)
	var rng=RandomNumberGenerator.new()
	rng.seed=absi(seed_id.hash())

	match kind:
		"tanker":
			var L=145.0
			var W=22.0
			_box(root,Vector3(0,2.2,0),Vector3(W,4.5,L),hull_red)
			_box(root,Vector3(0,4.8,0),Vector3(W*0.92,0.7,L*0.9),deck)
			_box(root,Vector3(0,6.0,0),Vector3(2.2,1.6,L*0.72),_mat("b9c4cf",0.5,0.4))
			_box(root,Vector3(0,11.0,L*0.36),Vector3(W*0.78,12.0,16.0),white)
			_box(root,Vector3(0,14.5,L*0.32),Vector3(W*0.84,2.4,6.0),glass)
			_box(root,Vector3(0,18.0,L*0.41),Vector3(3.4,5.0,4.0),hull_red)
		"cargo":
			var L=155.0
			var W=23.0
			_box(root,Vector3(0,2.5,0),Vector3(W,5.2,L),hull_dark)
			_box(root,Vector3(0,5.3,0),Vector3(W*0.92,0.7,L*0.92),deck)
			var c_colors=["c43e3e","2d6da3","2f855a","d69e2e","4a5568"]
			for row in 6:
				for col in 3:
					var cm=_mat(c_colors[rng.randi()%c_colors.size()],0.2,0.6)
					var h=rng.randi_range(1,3)*2.8
					_box(root,Vector3((col-1)*6.4,5.7+h*0.5,-L*0.34+row*14.5),Vector3(5.6,h,12.8),cm)
			_box(root,Vector3(0,12.0,L*0.36),Vector3(W*0.78,14.0,15.0),white)
			_box(root,Vector3(0,16.0,L*0.32),Vector3(W*0.84,2.4,5.5),glass)
		"passenger":
			var L=120.0
			var W=20.0
			_box(root,Vector3(0,2.5,0),Vector3(W,5.2,L),hull_dark)
			_box(root,Vector3(0,8.5,L*0.03),Vector3(W*0.86,8.0,L*0.78),white)
			_box(root,Vector3(0,14.0,L*0.06),Vector3(W*0.72,4.0,L*0.55),white)
			_box(root,Vector3(0,10.5,-L*0.32),Vector3(W*0.78,2.2,6.0),glass)
			_box(root,Vector3(0,18.0,L*0.24),Vector3(4.0,5.5,7.0),orange)
		"yacht":
			_box(root,Vector3(0,1.0,0),Vector3(6.2,2.2,26.0),white)
			_box(root,Vector3(0,2.7,2.0),Vector3(4.4,1.6,10.0),white)
			_box(root,Vector3(0,2.8,-2.0),Vector3(4.2,1.1,4.0),glass)
			_box(root,Vector3(0,11.5,-1.0),Vector3(0.28,20.0,0.28),_mat("d8e2ec",0.6,0.3))
			_box(root,Vector3(0,11.0,3.2),Vector3(0.18,16.0,7.5),white)
		"fishing":
			_box(root,Vector3(0,1.4,0),Vector3(8.5,3.0,34.0),hull_dark)
			_box(root,Vector3(0,4.5,-6.5),Vector3(6.2,4.2,8.5),white)
			_box(root,Vector3(0,5.0,-9.8),Vector3(5.6,1.6,2.2),glass)
			_box(root,Vector3(0,8.0,4.0),Vector3(0.5,9.0,0.5),orange)
		"tug":
			_box(root,Vector3(0,1.6,0),Vector3(9.5,3.4,32.0),hull_red)
			_box(root,Vector3(0,5.2,-2.5),Vector3(6.4,4.8,9.0),orange)
			_box(root,Vector3(0,6.2,-5.5),Vector3(5.8,1.8,3.2),glass)
		_:
			_box(root,Vector3(0,2.0,0),Vector3(14.0,4.2,78.0),hull_dark)
			_box(root,Vector3(0,6.5,L_offset(78.0)),Vector3(11.0,6.5,12.0),white)
	add_child(root)
	return root

func L_offset(L):
	return L*0.32

func _upsert_ship(data):
	var mmsi=str(data.get("mmsi",""))
	if mmsi.is_empty():return
	var lat=data.get("lat")
	var lon=data.get("lon")
	if lat==null or lon==null:return
	var flon=float(lon)
	var flat=float(lat)
	var sog=clampf(float(data.get("sog",0.0)),0.0,45.0)
	var cog=float(data.get("cog",data.get("heading",0.0)))
	var hdg=float(data.get("heading",cog))
	if hdg>360.0 or hdg<0.0:hdg=cog
	var code=int(data.get("ship_type",data.get("type",0)))
	var kind=_classify(code)
	var raw_name=str(data.get("name",data.get("ship_name",""))).strip_edges()

	if ships.has(mmsi):
		var s=ships[mmsi]
		s.target_ll=Vector2(flon,flat)
		s.sog=sog
		s.cog=cog
		s.heading=hdg
		if not raw_name.is_empty():s.name=raw_name
		if code>0 and s.kind!=kind:
			s.kind=kind
			s.kind_tr=_type_tr(kind)
			if is_instance_valid(s.node):s.node.queue_free()
			s.node=_build_ship(kind,mmsi)
	else:
		if ships.size()>=MAX_SHIPS:
			_prune_farthest()
		var display_name=raw_name if not raw_name.is_empty() else ("MMSI "+mmsi)
		var node=_build_ship(kind,mmsi)
		ships[mmsi]={
			"node":node,
			"mmsi":mmsi,
			"name":display_name,
			"kind":kind,
			"kind_tr":_type_tr(kind),
			"ll":Vector2(flon,flat),
			"target_ll":Vector2(flon,flat),
			"sog":sog,
			"cog":cog,
			"heading":hdg
		}

func _prune_farthest():
	if not is_instance_valid(map) or ships.is_empty():return
	var worst_id=""
	var worst_d=-1.0
	for id in ships.keys():
		var d_sq=map.xy(ships[id].ll).length_squared()
		if d_sq>worst_d:
			worst_d=d_sq
			worst_id=id
	if worst_id!="":
		if is_instance_valid(ships[worst_id].node):ships[worst_id].node.queue_free()
		ships.erase(worst_id)

func _fetch_rest(ll):
	if not net or not enabled or busy:return
	busy=true
	rest_timer=20.0
	var url="https://meri.digitraffic.fi/api/ais/v1/locations?latitude=%.4f&longitude=%.4f&radius=65"%[ll.y,ll.x]
	if req.request(url,PackedStringArray(["Accept: application/json","Digitraffic-User: OMIXMOD-Horizon/1.0"]))!=OK:
		busy=false

func _on_rest_response(_result,code,_headers,body):
	busy=false
	if code!=200:return
	var data=JSON.parse_string(body.get_string_from_utf8())
	var features=data.get("features",[]) if data is Dictionary else (data if data is Array else [])
	for item in features:
		if not item is Dictionary:continue
		if item.has("geometry") and item.has("properties"):
			var coords=item.geometry.get("coordinates",[])
			var props=item.properties
			if coords.size()>=2:
				_upsert_ship({
					"mmsi":props.get("mmsi"),
					"lon":coords[0],
					"lat":coords[1],
					"sog":props.get("sog",0.0),
					"cog":props.get("cog",0.0),
					"heading":props.get("trueHeading",props.get("cog",0.0)),
					"ship_type":props.get("shipType",0)
				})
		elif item.has("lat") and item.has("lon"):
			_upsert_ship(item)

func tick(ll,dt):
	if not enabled or not is_instance_valid(map):return
	time_acc+=dt
	if net:
		socket.poll()
		var st=socket.get_ready_state()
		if st==WebSocketPeer.STATE_OPEN:
			if subscribed_ll==Vector2.INF or ll.distance_to(subscribed_ll)>0.3:
				subscribed_ll=ll
				var sub=JSON.stringify({
					"type":"subscribe",
					"bbox":[[clampf(ll.y-0.75,-85.0,85.0),ll.x-0.9,clampf(ll.y+0.75,-85.0,85.0),ll.x+0.9]]
				})
				socket.send_text(sub)
			while socket.get_available_packet_count()>0:
				var raw=socket.get_packet().get_string_from_utf8()
				var ev=JSON.parse_string(raw)
				if ev is Dictionary and ev.get("type","")=="event":
					_upsert_ship(ev)
		elif st==WebSocketPeer.STATE_CLOSED:
			reconnect_timer-=dt
			if reconnect_timer<=0.0:
				reconnect_timer=8.0
				_connect_stream()

		rest_timer-=dt
		if rest_timer<=0.0 and not busy:
			_fetch_rest(ll)

	for s in ships.values():
		if not is_instance_valid(s.node):continue
		var spd_ms=s.sog*0.514444
		var rad_cog=deg_to_rad(s.cog)
		var d_north=cos(rad_cog)*spd_ms*dt
		var d_east=sin(rad_cog)*spd_ms*dt
		var cos_lat=maxf(0.1,cos(deg_to_rad(s.ll.y)))
		s.ll.y+=d_north/M
		s.ll.x=wrapf(s.ll.x+d_east/(M*cos_lat),-180.0,180.0)
		s.target_ll.y+=d_north/M
		s.target_ll.x=wrapf(s.target_ll.x+d_east/(M*cos_lat),-180.0,180.0)
		if s.ll.distance_to(s.target_ll)>0.15:
			s.ll=s.target_ll
		else:
			var k=minf(1.0,dt*0.35)
			s.ll.x=wrapf(s.ll.x+wrapf(s.target_ll.x-s.ll.x,-180.0,180.0)*k,-180.0,180.0)
			s.ll.y+=((s.target_ll.y-s.ll.y)*k)
		var xz=map.xy(s.ll)
		s.node.visible=xz.length()<76000.0
		var phase=absf(float(s.mmsi.hash())*0.001)
		s.node.position=Vector3(xz.x,sin(time_acc*0.9+phase)*0.25,xz.y)
		s.node.rotation=Vector3(sin(time_acc*0.7+phase)*0.015,-deg_to_rad(s.heading),cos(time_acc*0.8+phase)*0.02)

	if overlay.visible:overlay.queue_redraw()

func _draw_labels():
	if not enabled or not show_labels or not is_instance_valid(cam):return
	for s in ships.values():
		if not is_instance_valid(s.node) or not s.node.visible:continue
		var world_pos=s.node.position+Vector3.UP*12.0
		if cam.is_position_behind(world_pos):continue
		var dist_km=cam.global_position.distance_to(world_pos)/1000.0
		if dist_km>55.0:continue
		var screen=cam.unproject_position(world_pos)
		if not Rect2(40,110,1200,560).has_point(screen):continue
		var label="%s  ·  %s  ·  %.1f kt  ·  %.1f km"%[s.name,s.kind_tr,s.sog,dist_km]
		var sz=bold.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,12)
		var box=Rect2(screen+Vector2(-sz.x*0.5-8,-28),Vector2(sz.x+16,20))
		overlay.draw_rect(box,Color("071a29d0"))
		overlay.draw_rect(box,Color("56e0ffaa"),false,1.0)
		overlay.draw_circle(screen,3.5,Color("56e0ff"))
		overlay.draw_string(bold,box.position+Vector2(8,14),label,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("56e0ff"))
