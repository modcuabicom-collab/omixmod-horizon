extends Node3D

const Fleet=preload("res://Fleet.gd")
const PAINTS=["1165b4","cd313c","008578","db972b","374357"]

var map
var cam
var socket=WebSocketPeer.new()
var server_url=""
var captain_name="Kaptan"
var plane_id=0
var paint_id=0
var enabled=false
var my_id=""
var connected=false
var connected_banner=0.0
var send_timer=0.0
var reconnect_timer=0.0
var pilots={}
var chat_log=[]
var overlay=Control.new()
var font=ThemeDB.fallback_font
var bold=FontVariation.new()

func _init():
	bold.base_font=font
	bold.variation_embolden=.62

func normalize_url(raw):
	var u=raw.strip_edges()
	if u.is_empty():return ""
	if u.begins_with("https://"):u="wss://"+u.substr(8)
	elif u.begins_with("http://"):u="ws://"+u.substr(7)
	elif not u.begins_with("ws://") and not u.begins_with("wss://"):u="wss://"+u
	return u

func setup(terrain_map,camera,url,captain,plane_idx,paint_idx,on=true):
	map=terrain_map
	cam=camera
	server_url=normalize_url(url)
	captain_name=captain.strip_edges()
	if captain_name.is_empty():captain_name="Kaptan"
	plane_id=plane_idx
	paint_id=paint_idx
	enabled=on and server_url!=""
	overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.draw.connect(_draw_labels)
	add_child(overlay)
	if enabled:
		_connect_ws()

func _connect_ws():
	if server_url.is_empty():return
	socket=WebSocketPeer.new()
	connected=false
	my_id=""
	var err=socket.connect_to_url(server_url)
	if err!=OK:
		reconnect_timer=4.0

func stop():
	if socket.get_ready_state()==WebSocketPeer.STATE_OPEN or socket.get_ready_state()==WebSocketPeer.STATE_CONNECTING:
		socket.close()
	for p in pilots.values():
		if is_instance_valid(p.node):p.node.queue_free()
	pilots.clear()
	chat_log.clear()
	if is_instance_valid(overlay):overlay.queue_free()
	queue_free()

func status_text():
	if not enabled:return "Kapalı"
	var st=socket.get_ready_state()
	if st==WebSocketPeer.STATE_OPEN:
		return "Çevrimiçi · %d pilot"%(pilots.size()+1)
	if st==WebSocketPeer.STATE_CONNECTING:
		return "Bağlanıyor..."
	return "Yeniden bağlanıyor..."

func tick(ll,d,dt):
	if not enabled or not is_instance_valid(map):return
	socket.poll()
	var st=socket.get_ready_state()
	if st==WebSocketPeer.STATE_OPEN:
		if not connected:
			connected=true
			connected_banner=4.0
		if connected_banner>0.0:
			connected_banner=maxf(0.0,connected_banner-dt)
		while socket.get_available_packet_count()>0:
			var raw=socket.get_packet().get_string_from_utf8()
			var msg=JSON.parse_string(raw)
			if msg is Dictionary:_handle_msg(msg)
		send_timer-=dt
		if send_timer<=0.0:
			send_timer=0.065
			var pkt=JSON.stringify({
				"type":"state",
				"captain":captain_name,
				"plane":plane_id,
				"paint":paint_id,
				"lon":ll.x,
				"lat":ll.y,
				"alt":d.pos.y,
				"heading":d.heading,
				"pitch":d.pitch,
				"bank":d.bank,
				"gear":d.gear,
				"speed":d.speed
			})
			socket.send_text(pkt)
	elif st==WebSocketPeer.STATE_CLOSED:
		connected=false
		reconnect_timer-=dt
		if reconnect_timer<=0.0:
			reconnect_timer=3.5
			_connect_ws()

	var k=minf(1.0,dt*10.0)
	for p in pilots.values():
		if not is_instance_valid(p.node):continue
		if p.ll.distance_to(p.target_ll)>0.2:
			p.ll=p.target_ll
			p.alt=p.target_alt
		else:
			var dx=wrapf(p.target_ll.x-p.ll.x,-180.0,180.0)
			var dy=p.target_ll.y-p.ll.y
			p.ll.x=wrapf(p.ll.x+dx*k,-180.0,180.0)
			p.ll.y+=dy*k
			p.alt=lerpf(p.alt,p.target_alt,k)
		p.heading=lerp_angle(p.heading,p.target_heading,k)
		p.pitch=lerpf(p.pitch,p.target_pitch,k)
		p.bank=lerpf(p.bank,p.target_bank,k)
		p.gear=lerpf(p.gear,p.target_gear,k)
		var xz=map.xy(p.ll)
		p.node.visible=xz.length()<76000.0
		p.node.position=Vector3(xz.x,p.alt,xz.y)
		p.node.rotation=Vector3(p.pitch,-p.heading,p.bank)
		p.node.rig.apply(p.gear)
		p.node.spin(dt,0.7)
	for i in range(chat_log.size()-1,-1,-1):
		chat_log[i].ttl-=dt
		if chat_log[i].ttl<=0.0:chat_log.remove_at(i)
	overlay.queue_redraw()

func send_chat(text):
	var clean=text.strip_edges().left(120)
	if clean.is_empty() or not enabled:return
	if socket.get_ready_state()==WebSocketPeer.STATE_OPEN:
		socket.send_text(JSON.stringify({"type":"chat","captain":captain_name,"text":clean}))
	else:
		chat_log.append({"captain":captain_name,"text":clean,"ttl":12.0})
		if chat_log.size()>5:chat_log.remove_at(0)

func _handle_msg(msg):
	var t=str(msg.get("type",""))
	if t=="welcome":
		my_id=str(msg.get("id",""))
	elif t=="chat":
		chat_log.append({"captain":str(msg.get("captain","Kaptan")),"text":str(msg.get("text","")),"ttl":14.0})
		if chat_log.size()>5:chat_log.remove_at(0)
	elif t=="world" and msg.get("pilots") is Array:
		var seen={}
		for item in msg.pilots:
			if not item is Dictionary:continue
			var id=str(item.get("id",""))
			if id.is_empty() or id==my_id:continue
			seen[id]=true
			var p_idx=clampi(int(item.get("plane",0)),0,Fleet.TYPES.size()-1)
			var c_idx=clampi(int(item.get("paint",0)),0,PAINTS.size()-1)
			var t_ll=Vector2(float(item.get("lon",0.0)),float(item.get("lat",0.0)))
			var t_alt=float(item.get("alt",0.0))
			if pilots.has(id):
				var p=pilots[id]
				if p.plane!=p_idx or p.paint!=c_idx:
					if is_instance_valid(p.node):p.node.queue_free()
					p.node=_spawn_craft(p_idx,c_idx)
					p.plane=p_idx
					p.paint=c_idx
				p.captain=str(item.get("captain","Kaptan"))
				p.target_ll=t_ll
				p.target_alt=t_alt
				p.target_heading=float(item.get("heading",0.0))
				p.target_pitch=float(item.get("pitch",0.0))
				p.target_bank=float(item.get("bank",0.0))
				p.target_gear=float(item.get("gear",1.0))
			else:
				var craft=_spawn_craft(p_idx,c_idx)
				pilots[id]={
					"node":craft,
					"captain":str(item.get("captain","Kaptan")),
					"plane":p_idx,
					"paint":c_idx,
					"ll":t_ll,
					"target_ll":t_ll,
					"alt":t_alt,
					"target_alt":t_alt,
					"heading":float(item.get("heading",0.0)),
					"target_heading":float(item.get("heading",0.0)),
					"pitch":float(item.get("pitch",0.0)),
					"target_pitch":float(item.get("pitch",0.0)),
					"bank":float(item.get("bank",0.0)),
					"target_bank":float(item.get("bank",0.0)),
					"gear":float(item.get("gear",1.0)),
					"target_gear":float(item.get("gear",1.0))
				}
		for id in pilots.keys():
			if not seen.has(id):
				var old=pilots[id]
				if is_instance_valid(old.node):old.node.queue_free()
				pilots.erase(id)

func _spawn_craft(p_idx,c_idx):
	var craft=Fleet.new()
	craft.create(p_idx,PAINTS[c_idx])
	add_child(craft)
	return craft

func _draw_labels():
	if not enabled or not is_instance_valid(cam):return
	var st=socket.get_ready_state()
	if st==WebSocketPeer.STATE_CONNECTING or connected_banner>0.0:
		var msg="Multiplayer  ·  Bağlandı" if connected else "Multiplayer  ·  Bağlanıyor..."
		var col=Color("51e3c3") if connected else Color("ffca52")
		var msz=bold.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,14)
		var mbox=Rect2(Vector2(640.0-msz.x*0.5-14.0,110.0),Vector2(msz.x+28.0,30.0))
		overlay.draw_rect(mbox,Color("071a29e8"))
		overlay.draw_rect(mbox,col,false,1.5)
		overlay.draw_string(bold,mbox.position+Vector2(14.0,20.0),msg,HORIZONTAL_ALIGNMENT_LEFT,-1,14,col)
	if not chat_log.is_empty():
		var cy=465.0
		for entry in chat_log:
			var line="%s: %s"%[entry.captain,entry.text]
			var csz=bold.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,13)
			var cbox=Rect2(Vector2(22.0,cy-18.0),Vector2(minf(420.0,csz.x+18.0),22.0))
			overlay.draw_rect(cbox,Color("071a29cc"))
			overlay.draw_rect(cbox,Color("51e3c366"),false,1.0)
			overlay.draw_string(bold,cbox.position+Vector2(8.0,15.0),line,HORIZONTAL_ALIGNMENT_LEFT,404.0,13,Color("e4f6ff"))
			cy-=25.0
	for p in pilots.values():
		if not is_instance_valid(p.node) or not p.node.visible:continue
		var world_pos=p.node.position
		if cam.is_position_behind(world_pos):continue
		var dist_km=cam.global_position.distance_to(world_pos)/1000.0
		if dist_km>75.0:continue
		var screen=cam.unproject_position(world_pos)
		if not Rect2(40,110,1200,560).has_point(screen):continue
		var alt_ft=roundi(p.alt*3.28084)
		var label="%s  ·  %.1f km  ·  %d ft"%[p.captain,dist_km,alt_ft]
		var sz=bold.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,13)
		var box=Rect2(screen+Vector2(-sz.x*0.5-8,-32),Vector2(sz.x+16,22))
		overlay.draw_rect(box,Color("071a29d8"))
		overlay.draw_rect(box,Color("51e3c3"),false,1.2)
		overlay.draw_circle(screen,4.0,Color("51e3c3"))
		overlay.draw_string(bold,box.position+Vector2(8,15),label,HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("f4f8ff"))
