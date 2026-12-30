extends Node3D

const Fleet=preload("res://Fleet.gd")
const M=111195.0
const MAX_PLANES=24
const PAINTS=["1165b4","cd313c","008578","db972b","374357"]

var map
var cam
var enabled=true
var show_labels=true
var net=true
var req=HTTPRequest.new()
var busy=false
var use_fallback=false
var timer=0.0
var last_ll=Vector2.INF
var planes={}
var overlay=Control.new()
var font=ThemeDB.fallback_font
var bold=FontVariation.new()
var status_text=""

func _init():
	bold.base_font=font
	bold.variation_embolden=.62

func setup(terrain_map,camera,online=true):
	map=terrain_map
	cam=camera
	net=online
	add_child(req)
	req.timeout=10
	req.request_completed.connect(_on_response)
	overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.draw.connect(_draw_labels)
	add_child(overlay)
	timer=0.5

func set_enabled(on):
	enabled=on
	visible=on
	overlay.visible=on and show_labels
	if not on:
		for p in planes.values():
			if is_instance_valid(p.node):p.node.visible=false
	else:
		timer=0.1

func set_labels(on):
	show_labels=on
	overlay.visible=enabled and show_labels
	overlay.queue_redraw()

func stop():
	if req.get_http_client_status()!=HTTPClient.STATUS_DISCONNECTED:
		req.cancel_request()
	busy=false
	for p in planes.values():
		if is_instance_valid(p.node):p.node.queue_free()
	planes.clear()
	if is_instance_valid(overlay):overlay.queue_free()
	queue_free()

func _fetch(ll):
	if not net or not enabled or busy:return
	busy=true
	last_ll=ll
	timer=12.0
	var url=""
	if not use_fallback:
		url="https://api.airplanes.live/v2/point/%.4f/%.4f/50"%[ll.y,ll.x]
	else:
		var dlat=0.85
		var dlon=clampf(0.85/maxf(0.2,cos(deg_to_rad(ll.y))),0.85,4.0)
		url="https://opensky-network.org/api/states/all?lamin=%.4f&lomin=%.4f&lamax=%.4f&lomax=%.4f"%[clampf(ll.y-dlat,-85.0,85.0),ll.x-dlon,clampf(ll.y+dlat,-85.0,85.0),ll.x+dlon]
	if req.request(url)!=OK:
		busy=false
		use_fallback=not use_fallback
		timer=5.0

func _on_response(_result,code,_headers,body):
	busy=false
	if code!=200:
		use_fallback=not use_fallback
		status_text="Trafik API bekleniyor"
		timer=6.0
		return
	var data=JSON.parse_string(body.get_string_from_utf8())
	if not data is Dictionary:
		use_fallback=not use_fallback
		timer=6.0
		return
	var parsed=[]
	if data.has("ac") and data.ac is Array:
		for ac in data.ac:
			if not ac is Dictionary:continue
			if ac.get("lat")==null or ac.get("lon")==null:continue
			var on_ground=false
			var alt_m=0.0
			var ab=ac.get("alt_baro")
			if ab is String and ab=="ground":
				on_ground=true
			elif ab!=null:
				alt_m=float(ab)*0.3048
			elif ac.get("alt_geom")!=null:
				alt_m=float(ac.get("alt_geom"))*0.3048
			else:
				continue
			var spd=clampf(float(ac.get("gs",0.0))*0.514444,0.0,340.0)
			var trk=float(ac.get("track",0.0))
			var vr=clampf(float(ac.get("baro_rate",ac.get("geom_rate",0.0)))*0.00508,-35.0,35.0)
			var callsign=str(ac.get("flight",ac.get("hex","BOEING"))).strip_edges()
			if callsign.is_empty():callsign=str(ac.get("hex","BOEING")).to_upper()
			parsed.append({
				"id":str(ac.get("hex",callsign)),
				"call":callsign,
				"lon":float(ac.get("lon")),
				"lat":float(ac.get("lat")),
				"alt":alt_m,
				"speed":spd,
				"track":trk,
				"vrate":vr,
				"ground":on_ground
			})
	elif data.has("states") and data.states is Array:
		for s in data.states:
			if not s is Array or s.size()<12:continue
			if s[5]==null or s[6]==null:continue
			var on_ground=bool(s[8])
			var alt_val=s[7] if s[7]!=null else (s[13] if s.size()>13 and s[13]!=null else null)
			if alt_val==null and not on_ground:continue
			var alt_m=float(alt_val) if alt_val!=null else 0.0
			var callsign=str(s[1]).strip_edges()
			if callsign.is_empty():callsign=str(s[0]).to_upper()
			parsed.append({
				"id":str(s[0]),
				"call":callsign,
				"lon":float(s[5]),
				"lat":float(s[6]),
				"alt":alt_m,
				"speed":clampf(float(s[9]) if s[9]!=null else 0.0,0.0,340.0),
				"track":float(s[10]) if s[10]!=null else 0.0,
				"vrate":clampf(float(s[11]) if s[11]!=null else 0.0,-35.0,35.0),
				"ground":on_ground
			})
	else:
		use_fallback=not use_fallback
		timer=6.0
		return
	_sync_planes(parsed)

func _sync_planes(list):
	if not is_instance_valid(map):return
	list.sort_custom(func(a,b):
		var pa=map.xy(Vector2(a.lon,a.lat)).length_squared()
		var pb=map.xy(Vector2(b.lon,b.lat)).length_squared()
		return pa<pb
	)
	var keep={}
	var count=mini(list.size(),MAX_PLANES)
	for i in count:
		var item=list[i]
		keep[item.id]=item
		if planes.has(item.id):
			var p=planes[item.id]
			p.target_ll=Vector2(item.lon,item.lat)
			p.target_alt=item.alt
			p.speed=item.speed
			p.track=item.track
			p.vrate=item.vrate
			p.ground=item.ground
			p.call=item.call
		else:
			var craft=Fleet.new()
			var paint=PAINTS[absi(item.id.hash())%PAINTS.size()]
			craft.create(6,paint)
			craft.rig.apply(1.0 if item.ground else 0.0)
			add_child(craft)
			planes[item.id]={
				"node":craft,
				"ll":Vector2(item.lon,item.lat),
				"target_ll":Vector2(item.lon,item.lat),
				"alt":item.alt,
				"target_alt":item.alt,
				"speed":item.speed,
				"track":item.track,
				"vrate":item.vrate,
				"ground":item.ground,
				"call":item.call
			}
	for id in planes.keys():
		if not keep.has(id):
			var old=planes[id]
			if is_instance_valid(old.node):old.node.queue_free()
			planes.erase(id)
	status_text="%d gerçek uçak"%planes.size()

func tick(ll,dt):
	if not enabled or not is_instance_valid(map):return
	timer-=dt
	if net and not busy and (timer<=0.0 or last_ll==Vector2.INF or ll.distance_to(last_ll)>0.25):
		_fetch(ll)
	for p in planes.values():
		if not is_instance_valid(p.node):continue
		var rad=deg_to_rad(p.track)
		var d_north=cos(rad)*p.speed*dt
		var d_east=sin(rad)*p.speed*dt
		var cos_lat=maxf(0.1,cos(deg_to_rad(p.ll.y)))
		p.ll.y+=d_north/M
		p.ll.x=wrapf(p.ll.x+d_east/(M*cos_lat),-180.0,180.0)
		p.alt+=p.vrate*dt
		p.target_ll.y+=d_north/M
		p.target_ll.x=wrapf(p.target_ll.x+d_east/(M*cos_lat),-180.0,180.0)
		p.target_alt+=p.vrate*dt
		if p.ll.distance_to(p.target_ll)>0.15:
			p.ll=p.target_ll
			p.alt=p.target_alt
		else:
			var dx=wrapf(p.target_ll.x-p.ll.x,-180.0,180.0)
			var dy=p.target_ll.y-p.ll.y
			var k=minf(1.0,dt*0.35)
			p.ll.x=wrapf(p.ll.x+dx*k,-180.0,180.0)
			p.ll.y+=dy*k
			p.alt=lerpf(p.alt,p.target_alt,k)
		var xz=map.xy(p.ll)
		var ground_h=map.height(p.ll)
		var y=maxf(p.alt,ground_h+(3.2 if p.ground else 20.0))
		p.node.visible=xz.length()<76000.0
		p.node.position=Vector3(xz.x,y,xz.y)
		var pitch=0.0 if p.ground else clampf(atan2(p.vrate,maxf(p.speed,45.0)),-0.25,0.25)
		p.node.rotation=Vector3(pitch,-rad,0.0)
		p.node.rig.apply(1.0 if p.ground else 0.0)
		p.node.spin(dt,0.2 if p.ground else 0.72)
	if overlay.visible:overlay.queue_redraw()

func _draw_labels():
	if not enabled or not show_labels or not is_instance_valid(cam):return
	for p in planes.values():
		if not is_instance_valid(p.node) or not p.node.visible:continue
		var world_pos=p.node.position
		if cam.is_position_behind(world_pos):continue
		var dist_km=cam.global_position.distance_to(world_pos)/1000.0
		if dist_km>70.0:continue
		var screen=cam.unproject_position(world_pos)
		if not Rect2(40,110,1200,560).has_point(screen):continue
		var alt_ft=roundi(p.alt*3.28084)
		var label="%s  ·  %.1f km  ·  %d ft"%[p.call,dist_km,alt_ft]
		var sz=bold.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,12)
		var box=Rect2(screen+Vector2(-sz.x*0.5-8,-30),Vector2(sz.x+16,20))
		overlay.draw_rect(box,Color("071a29c8"))
		overlay.draw_rect(box,Color("ffca52aa"),false,1.0)
		overlay.draw_circle(screen,3.5,Color("ffca52"))
		overlay.draw_string(bold,box.position+Vector2(8,14),label,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("ffca52"))
