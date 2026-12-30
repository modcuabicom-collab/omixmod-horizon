extends Control
const TileJob=preload("res://TileJob.gd")
const Block=preload("res://StreetBlock.gd")
const Streets=preload("res://StreetMesh.gd")
var map
var towns
var camera
var plane
var ll=Vector2.ZERO
var prior=Vector2(555,555)
var desired=[]
var pending={}
var missing={}
var tiles={}
var blocks={}
var layers={}
var background=ColorRect.new()
var trail=PackedVector2Array()
var near=[]
var closest=""
var server=""
var net=false
var radius_limit=2
var metadata_pending=false
var next_metadata=0
var expected_blocks=0
var running=[]
var jobs={}
var retained=[]
var street_material=ShaderMaterial.new()
const MAX_RETAINED=40
const EXTRA_BYTES=160*1024*1024
const KEEP_DISTANCE=22000.
var route=preload("res://RouteMap.gd").new()
var dragging=false
var map_delay=-1.
var remaining=Vector2.ZERO
var traffic
var ships
var mp
var last_traffic_count=0
var has_custom_target=false
var custom_target=Vector2.ZERO
var custom_label=""
var drag_origin=Vector2.ZERO
var drag_moved=false
var regional=[]
var last_view=Vector3.INF
var pins=true
var hud_active=false
var large=false
var visible_map=true
var timer=0.

var active=true
var font=ThemeDB.fallback_font
var panel=StyleBoxFlat.new()
var pin_layer=Control.new()
var count_houses=0
var count_roads=0
var teal=Color("63f4d2")
var map_size=Vector2(305,213)
var gold=Color("ffca62")
func tile(ll0,z):
 var n=pow(2,z)
 return Vector2((ll0.x+180.)/360.,(1.-asinh(tan(deg_to_rad(clampf(ll0.y,-85,85))))/PI)*.5)*n
func geo(x,y,z):
 var n=pow(2,z)
 return Vector2(x/n*360-180,rad_to_deg(atan(sinh(PI*(1.-2*y/n)))))
func setup(terrain,data,cam,flight,network):
 map=terrain
 street_material.shader=preload("res://Blocks.gdshader")
 route.setup(map.airfields)
 towns=data
 camera=cam
 plane=flight
 net=network
 mouse_filter=MOUSE_FILTER_IGNORE
 clip_contents=true
 background.color=Color("203b41")
 background.mouse_filter=MOUSE_FILTER_IGNORE
 background.show_behind_parent=true
 add_child(background)
 panel.bg_color=Color("0c1b2af9")
 panel.set_corner_radius_all(9)
 panel.set_border_width_all(2)
 panel.border_color=Color("6999ac")
 layout()
 pin_layer.mouse_filter=MOUSE_FILTER_IGNORE
 add_sibling(pin_layer)
 pin_layer.draw.connect(draw_pins)
 if net:metadata()
func layout():
 map_size=Vector2(870,476) if large else Vector2(305,213)
 size=map_size
 background.size=size
 position=Vector2(205,104) if large else Vector2(22,369)
 visible=visible_map
 route.viewport=size
 mouse_filter=MOUSE_FILTER_STOP if large and visible_map else MOUSE_FILTER_IGNORE
 if not large:route.follow(ll)
 dragging=false
 queue_redraw()
func stop():
 active=false
 if is_instance_valid(pin_layer):pin_layer.queue_free()
 queue_free()
func _exit_tree():
 for job in running:
  if job.worker.is_started():job.worker.wait_to_finish()
 running.clear()
func metadata():
 metadata_pending=true
 next_metadata=Time.get_ticks_msec()+30000
 var bytes=await map.fetch("https://tiles.openfreemap.org/planet",[])
 metadata_pending=false
 if not active or bytes.is_empty():return
 var info=JSON.parse_string(bytes.get_string_from_utf8())
 if info is Dictionary and info.has("tiles") and info.tiles.size() and str(info.tiles[0]).begins_with("https://tiles.openfreemap.org/"):
  server=info.tiles[0]
  missing.clear()
func region_labels():
 var view=Vector3(route.center.x,route.center.y,route.width)
 if last_view==view:return
 last_view=view
 regional.clear()
 var mid=geo(route.center.x,route.center.y,0)
 var span=route.width*360.
 var min_pop=clampf(route.scale_km()*110.,5000.,1500000.)
 for cell in towns:
  var pair=cell.split(",")
  if absf(wrapf(float(pair[0])+.5-mid.x,-180.,180.))>span*.5+1.:continue
  if absf(float(pair[1])+.5-mid.y)>span*.3+1.:continue
  for town in towns[cell]:
   if town[3]<min_pop:continue
   var pt=Vector2(town[1],town[2])
   if Rect2(Vector2.ZERO,size).has_point(point(pt)):regional.append([pt,town[0],town[3]])
 regional.sort_custom(func(a,b):return a[2]>b[2])
 if regional.size()>80:regional.resize(80)

func refresh():
 prior=ll
 desired=[]
 expected_blocks=0
 for radius in range(radius_limit+1):
  for z in [14,10]:
   if z==10 and radius>1:continue
   var base=Vector2i(tile(ll,z).floor())
   for x in range(-radius,radius+1):
    for y in range(-radius,radius+1):
     if max(abs(x),abs(y))!=radius:continue
     var key=Vector3i(posmod(base.x+x,1<<z),base.y+y,z)
     if key.y>=0 and key.y<(1<<z):
      desired.append(key)
      if z==14:expected_blocks+=1
 prioritize_streets()
 if large and visible_map:
  region_labels()
  var at=mini(2,desired.size())
  for key in route.visible_tiles():
   if key not in desired:
    desired.insert(at,key)
    at+=1
 for key in jobs.keys():
  if key not in desired:
   pending.erase(key)
   jobs.erase(key)
 for key in tiles.keys():
  if key in desired:
   retained.erase(key)
  elif blocks.has(key):
   if key not in retained:retained.append(key)
  else:
   if layers.has(key):
    layers[key].queue_free()
    layers.erase(key)
   tiles.erase(key)
 trim_retained()
 for key in missing.keys():
  if not key in desired:missing.erase(key)
 near.clear()
 var best=120000.
 closest="Açık bölge"
 for dx in range(-2,3):
  for dy in range(-1,2):
   var cell="%d,%d"%[wrapi(floori(ll.x)+dx,-180,180),floori(ll.y)+dy]
   for a in towns.get(cell,[]):
    var point=Vector2(a[1],a[2])
    var dist=distance(point).length()
    if dist<best:
     best=dist
     closest="%s · %s"%[a[0],a[4]]
    if dist<48000:near.append([point,a[0],dist,a[3]])
 near.sort_custom(func(a,b):return a[2]-minf(a[3]*.012,8500)<b[2]-minf(b[3]*.012,8500))
 if near.size()>32:near.resize(32)
func distance(pt):
 return Vector2(wrapf(pt.x-ll.x,-180,180)*cos(deg_to_rad(ll.y)),ll.y-pt.y)*111195
func prioritize_streets():
 if not plane:return
 var velocity=Vector2(plane.vel.x,plane.vel.z)
 var direction=velocity.normalized() if velocity.length()>10. else Vector2(sin(plane.heading),-cos(plane.heading))
 var origin=tile(ll,14)
 var base=Vector2i(origin.floor())
 # Keep the full square around the aircraft. Add a leading strip without
 # moving the trailing boundary when the aircraft changes direction.
 if velocity.length()>35.:
  var step=Vector2i(roundi(direction.x),roundi(direction.y))
  var cross=Vector2i(-step.y,step.x)
  for i in [0,-1,1]:
   var p=base+step*(radius_limit+1)+cross*i
   var k=Vector3i(posmod(p.x,16384),p.y,14)
   if k.y>=0 and k.y<16384 and k not in desired:
    desired.append(k)
    expected_blocks+=1
 var score={}
 for k in desired:
  if k.z==10:
   score[k]=.1 if k==desired[1] else 7.5
  else:
   var delta=Vector2(wrapf(k.x+.5-origin.x,-8192.,8192.),k.y+.5-origin.y)
   score[k]=delta.length_squared()-.95*delta.dot(direction)
   if k.x==base.x and k.y==base.y:score[k]=-5.
 desired.sort_custom(func(a,b):return score[a]<score[b])

func release_block(key):
 var block=blocks[key]
 count_houses-=block.buildings
 count_roads-=block.roads
 block.queue_free()
 blocks.erase(key)
 tiles.erase(key)
 retained.erase(key)

func trim_retained():
 var total=0
 for key in retained.duplicate():
  if distance(geo(key.x+.5,key.y+.5,14)).length()>KEEP_DISTANCE:
   release_block(key)
  else:total+=blocks[key].byte_size
 while retained.size()>MAX_RETAINED or total>EXTRA_BYTES:
  var oldest=retained[0]
  total-=blocks[oldest].byte_size
  release_block(oldest)

func request_tile(k):
 var key="%d_%d_%d"%[k.z,k.x,k.y]
 var path="res://vector/"+key+".bin"
 var raw=PackedByteArray()
 var save=false
 if FileAccess.file_exists(path):
  raw=FileAccess.get_file_as_bytes(path)
 elif net or FileAccess.file_exists(map.cache.archive_path(key)):
  raw=map.cache.read(key)
  if raw.is_empty() and server!="":
   var url=server.replace("{z}",str(k.z)).replace("{x}",str(k.x)).replace("{y}",str(k.y))
   raw=await map.fetch(url,[])
   if not active:return
   save=not raw.is_empty()
  if raw.is_empty():raw=map.cache.read(key,true)
 if raw.is_empty() or raw.size()>6000000:
  missing[k]=Time.get_ticks_msec()+(30000 if server!="" else 5000)
  pending.erase(k)
 elif k in desired:
  var job=TileJob.new()
  job.key=k
  job.raw=raw
  if save:job.save_key=key
  jobs[k]=job
 else:pending.erase(k)

func pump():
 var now=Time.get_ticks_msec()
 if net and server=="" and not metadata_pending and now>=next_metadata:metadata()
 for key in missing.keys():
  if net and now>=missing[key]:missing.erase(key)
 # Only publish one finished mesh per frame. All scene changes stay here.
 for job in running:
  if job.worker.is_alive():continue
  var result=job.worker.wait_to_finish()
  running.erase(job)
  var k=job.key
  pending.erase(k)
  if job.save_key!="":map.cache.save(job.save_key,job.compressed)
  if k in desired:
   if k.z!=14:
    var layer=preload("res://MapLayer.gd").new()
    layer.batch=result
    layer.show_behind_parent=true
    layer.hide()
    add_child(layer)
    layers[k]=layer
    tiles[k]=true
   elif job.builder==null:tiles[k]=result
   else:
    var block=Block.new()
    var origin=map.xy(geo(k.x,k.y,14))
    block.position=Vector3(origin.x,0,origin.y)
    block.upload(result,street_material)
    map.add_child(block)
    blocks[k]=block
    tiles[k]=[]
    count_houses+=block.buildings
    count_roads+=block.roads
  break
 for k in desired:
  if pending.size()>=6:break
  if not tiles.has(k) and not pending.has(k) and not missing.has(k):
   pending[k]=true
   request_tile(k)
 for k in desired:
  if running.size()>=3:break
  var job=jobs.get(k)
  var builder=null
  if k.z==14:
   if blocks.has(k) or (job==null and (not tiles.has(k) or pending.has(k))):continue
   var mesh=Streets.new()
   if mesh.setup(map,geo(k.x,k.y,14),geo(k.x+1,k.y+1,14)):builder=mesh
   if not job:
    if not builder:continue
    job=TileJob.new()
    job.key=k
    job.items=tiles[k]
    pending[k]=true
  if not job:continue
  job.builder=builder
  if job.worker.start(job.run)!=OK:
   jobs[k]=job
   break
  jobs.erase(k)
  running.append(job)

func tick(pos_ll,dt):
 ll=pos_ll
 if not large:route.follow(ll)
 if map_delay>=0:
  map_delay-=dt
  if map_delay<0:refresh()
 if prior.x>400 or distance(prior).length()>250 or Vector2i(tile(ll,14))!=Vector2i(tile(prior,14)):refresh()
 if trail.is_empty() or distance(trail[-1]).length()>100:
  trail.append(ll)
  if trail.size()>1600:trail.remove_at(0)
 pump()
 var live_count=(traffic.planes.size() if traffic and traffic.enabled else 0)+(ships.ships.size() if ships and ships.enabled else 0)+(mp.pilots.size() if mp and mp.enabled else 0)
 if live_count>0 or last_traffic_count!=0:
  last_traffic_count=live_count
  if visible_map:queue_redraw()
 timer-=dt
 if timer<0:
  timer=.095
  queue_redraw()
 pin_layer.queue_redraw()
func view_changed():
 map_delay=.15
 queue_redraw()

func zoom_map(direction,cursor):
 if large:
  route.zoom_at(cursor,pow(1.5,-direction))
  view_changed()
 else:
  route.mini_km=clampf(route.mini_km*pow(2.,-direction),2.375,38.)
  route.follow(ll)
  queue_redraw()

func _gui_input(event):
 if not large or not visible_map:return
 if event is InputEventMouseButton:
  if event.button_index==MOUSE_BUTTON_LEFT:
   if event.pressed:
    dragging=true
    drag_origin=event.position
    drag_moved=false
   else:
    var was_click=dragging and not drag_moved and not event.double_click
    dragging=false
    if was_click and event.position.y>=32.0 and event.position.y<=size.y-32.0:
     set_custom_target(route.ll_at(event.position))
   if event.double_click:
    dragging=false
    route.fit(ll)
    view_changed()
   accept_event()
  elif event.button_index==MOUSE_BUTTON_RIGHT and event.pressed:
   if has_custom_target:clear_custom_target()
   accept_event()
  elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
   var direction=1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1
   zoom_map(direction,event.position)
   accept_event()
 elif event is InputEventMouseMotion and dragging:
  if event.position.distance_to(drag_origin)>5.0:drag_moved=true
  if drag_moved:
   route.pan(event.relative)
   view_changed()
  accept_event()

func set_custom_target(dest_ll):
 has_custom_target=true
 custom_target=dest_ll
 route.target=dest_ll
 route.plan=route.arc(ll,dest_ll)
 custom_label="%.2f°%s %.2f°%s"%[absf(dest_ll.y),"N" if dest_ll.y>=0 else "S",absf(dest_ll.x),"E" if dest_ll.x>=0 else "W"]
 var best_d=28000.0
 for town in regional:
  var d_m=(town[0]-dest_ll).length()*111195.0
  if d_m<best_d:
   best_d=d_m
   custom_label=town[1]
 queue_redraw()

func clear_custom_target():
 has_custom_target=false
 custom_label=""
 if map and not map.airfields.is_empty():
  var a=map.airfields[0]
  var b=map.airfields[-1]
  route.target=Vector2(b[3],b[2])
  route.plan=route.arc(Vector2(a[3],a[2]),route.target)
 queue_redraw()

func keypress(k):
 match k:
  KEY_M:
   large=not large
   visible_map=true
   layout()
   if large:route.fit(ll)
   view_changed()
  KEY_N:
   visible_map=not visible_map
   layout()
   view_changed()
  KEY_L:pins=not pins
  KEY_EQUAL,KEY_PLUS,KEY_KP_ADD:zoom_map(1,size*.5)
  KEY_MINUS,KEY_KP_SUBTRACT:zoom_map(-1,size*.5)
  KEY_HOME:
   if large:
    route.fit(ll)
    view_changed()

func draw_pins():
 if not active or large and visible_map:return
 var c=pin_layer
 c.draw_string_outline(font,Vector2(26,123),"EN YAKIN   /   "+closest,0,-1,17,6,Color("071b2b"))
 c.draw_string(font,Vector2(26,123),"EN YAKIN   /   "+closest,0,-1,17,teal)
 if not pins:return
 var dials=preload("res://Instrument.gd").DIAL_AREA
 var used=[Rect2(310,20,735,568)] if hud_active else [dials]
 for town in near:
  var xy=map.xy(town[0])
  var pt=Vector3(xy.x,map.height(town[0])+110,xy.y)
  if camera.is_position_behind(pt):continue
  var screen=camera.unproject_position(pt)
  if not Rect2(80,150,1100,400).has_point(screen) or (visible_map and get_rect().has_point(screen)):continue
  var rect=Rect2(screen-Vector2(88,32),Vector2(176,35))
  if not hud_active and rect.intersects(dials) and screen.x<dials.position.x:
   rect.position.x=dials.position.x-rect.size.x-8
  if used.any(func(r):return r.intersects(rect)):continue
  used.append(rect)
  c.draw_style_box(panel,rect)
  c.draw_line(screen,screen+Vector2(0,17),teal,1.5)
  c.draw_circle(screen+Vector2(0,17),3,teal)
  c.draw_string(font,rect.position+Vector2(4,23),"%s  %.1f km"%[town[1].left(15),distance(town[0]).length()/1000],HORIZONTAL_ALIGNMENT_CENTER,168,14,Color.WHITE)
  if used.size()==5:break
func point(pt):
 return route.at(route.mercator(pt))

func draw_base():
 var z=route.level() if large else 10
 var n=1<<z
 var pixels=size.x/(route.width*n)
 var mid=route.center*n
 var loaded=0
 for k in layers:
  if k.z!=z:
   layers[k].hide()
   continue
  var dx=wrapf(k.x+.5-mid.x,-n*.5,n*.5)-.5
  var offset=size*.5+Vector2(dx,k.y-mid.y)*pixels
  if not Rect2(offset,Vector2.ONE*pixels).intersects(Rect2(Vector2.ZERO,size)):
   layers[k].hide()
   continue
  loaded+=1
  layers[k].place(offset,pixels)
 return loaded

func airport_label(pos,name,tint,above):
 var w=minf(font.get_string_size(name,0,-1,14).x+18,208.)
 var x=clampf(pos.x-w*.5,5,size.x-w-5)
 var y=clampf(pos.y+(-43 if above else 17),35,size.y-60)
 var box=Rect2(x,y,w,26)
 if box.grow(15).has_point(point(ll)):
  box.position.y=clampf(pos.y+(17 if above else -43),35,size.y-60)
 draw_circle(pos,7,Color("081928"),true,-1,true)
 draw_circle(pos,5,tint,true,-1,true)
 draw_style_box(panel,box)
 draw_string(font,box.position+Vector2(9,18),name,0,w-16,14,tint)
 return box

func _draw():
 if not active or desired.is_empty():return
 var loaded=draw_base()
 var screen=Rect2(Vector2.ZERO,size)
 var path=PackedVector2Array()
 for t in trail:path.append(point(t))
 for i in range(1,path.size()):
  if absf(path[i].x-path[i-1].x)<size.x:draw_line(path[i-1],path[i],teal,2,true)
 var plane_pos=point(ll)
 if map.airfields.size()>1 or has_custom_target:
  var planned=route.path(route.plan)
  draw_polyline(planned,Color("0b1b2b"),5.,true)
  draw_polyline(planned,Color("ed82ff"),3.,true)
 var direct=route.path(route.arc(ll,route.target))
 for i in range(1,direct.size()):
  var a=direct[i-1]
  var b=direct[i]
  var length=a.distance_to(b)
  if length<.1:continue
  var dir=(b-a)/length
  # Limit dashed line tessellation when zoomed into a long flight.
  var along=(size*.5-a).dot(dir)
  var lo=maxf(0.,along-size.x)
  var hi=minf(length,along+size.x)
  if hi>lo:draw_dashed_line(a+dir*lo,a+dir*hi,gold,2.,8.,false,true)
 var taken=[Rect2(plane_pos-Vector2(17,17),Vector2(34,34))]
 for i in map.airfields.size():
  var a=map.airfields[i]
  var pos=point(Vector2(a[3],a[2]))
  if not screen.has_point(pos):continue
  if large:
   taken.append(airport_label(pos,route.labels[i],gold if i==map.airfields.size()-1 else teal,i==map.airfields.size()-1))
  else:
   draw_circle(pos,5,gold)
   draw_string(font,pos+Vector2(7,-5),a[0],0,-1,13,gold)
   taken.append(Rect2(pos-Vector2(8,21),Vector2(65,34)))
 for town in (regional if large and not regional.is_empty() else near):
  var pos=point(town[0])
  var rect=Rect2(pos-Vector2(5,16),Vector2(font.get_string_size(town[1],0,-1,13).x+16,23))
  if not Rect2(0,30,size.x-25,size.y-55).has_point(pos) or taken.any(func(r):return r.intersects(rect)):continue
  taken.append(rect)
  draw_circle(pos,2.7,Color.WHITE)
  draw_string_outline(font,pos+Vector2(6,4),town[1],0,-1,13,4,Color("102332"))
  draw_string(font,pos+Vector2(6,4),town[1],0,-1,13,Color.WHITE)
 if traffic and traffic.enabled:
  var map_rect=Rect2(4,34 if large else 26,size.x-8,size.y-(68 if large else 52))
  for p in traffic.planes.values():
   var pos=point(p.ll)
   if not map_rect.has_point(pos):continue
   draw_set_transform(pos,deg_to_rad(p.track))
   var jet_icon=PackedVector2Array([Vector2(0,-9),Vector2(7,7),Vector2(0,4),Vector2(-7,7)])
   draw_colored_polygon(jet_icon,gold)
   draw_set_transform(Vector2.ZERO)
   if traffic.show_labels:
    if large:
     var tag="%s  %d ft"%[p.call,roundi(p.alt*3.28084)]
     draw_string_outline(font,pos+Vector2(9,4),tag,0,-1,12,4,Color("081928"))
     draw_string(font,pos+Vector2(9,4),tag,0,-1,12,gold)
    else:
     draw_string_outline(font,pos+Vector2(8,4),p.call,0,-1,11,3,Color("081928"))
     draw_string(font,pos+Vector2(8,4),p.call,0,-1,11,gold)
 if ships and ships.enabled:
  var ship_rect=Rect2(4,34 if large else 26,size.x-8,size.y-(68 if large else 52))
  var ship_col=Color("56e0ff")
  for s in ships.ships.values():
   var pos=point(s.ll)
   if not ship_rect.has_point(pos):continue
   draw_set_transform(pos,deg_to_rad(s.heading))
   var ship_icon=PackedVector2Array([Vector2(0,-8),Vector2(4,0),Vector2(4,7),Vector2(-4,7),Vector2(-4,0)])
   draw_colored_polygon(ship_icon,ship_col)
   draw_set_transform(Vector2.ZERO)
   if ships.show_labels:
    var slabel=s.name if not large else "%s (%s · %.1f kt)"%[s.name,s.kind_tr,s.sog]
    draw_string_outline(font,pos+Vector2(8,4),slabel,0,-1,11,3,Color("081928"))
    draw_string(font,pos+Vector2(8,4),slabel,0,-1,11,ship_col)
 if mp and mp.enabled:
  var mp_rect=Rect2(4,34 if large else 26,size.x-8,size.y-(68 if large else 52))
  for p in mp.pilots.values():
   var pos=point(p.ll)
   if not mp_rect.has_point(pos):continue
   draw_set_transform(pos,p.heading)
   var mp_icon=PackedVector2Array([Vector2(0,-11),Vector2(8,8),Vector2(0,5),Vector2(-8,8)])
   draw_colored_polygon(mp_icon,Color("ffffff"))
   draw_set_transform(Vector2.ZERO)
   var label=p.captain if not large else "%s  %d ft"%[p.captain,roundi(p.alt*3.28084)]
   draw_string_outline(font,pos+Vector2(10,4),label,0,-1,12 if large else 11,4,Color("081928"))
   draw_string(font,pos+Vector2(10,4),label,0,-1,12 if large else 11,teal)
 if has_custom_target:
  var cpos=point(custom_target)
  if screen.has_point(cpos):
   if large:
    taken.append(airport_label(cpos,"Hedef: "+custom_label,Color("ed82ff"),true))
   else:
    draw_circle(cpos,5,Color("ed82ff"))
    draw_circle(cpos,2.5,Color.WHITE)
 draw_set_transform(plane_pos,plane.heading)
 var arrow=PackedVector2Array([Vector2(0,-14),Vector2(10,10),Vector2(0,6),Vector2(-10,10)])
 draw_colored_polygon(arrow,teal)
 draw_set_transform(Vector2.ZERO)
 var h=32 if large else 24
 for y in [0,size.y-h]:draw_rect(Rect2(0,y,size.x,h),Color("081928f5"))
 if large:
  var end_label=custom_label if has_custom_target else route.labels[-1].left(26)
  draw_string(font,Vector2(13,21),"K ↑    "+route.labels[0].left(26)+"   →   "+end_label,0,342,15,teal)
  draw_string(font,Vector2(540,21),"Kalan   %.1f km     •     Hedef   %03d°"%[remaining.x,remaining.y],2,314,15,gold)
  draw_string(font,Vector2(13,size.y-11),"Tıkla  Rota seç   •   Sağ tık  Sıfırla   •   Tekerlek  Ölçek   •   Sürükle  Kaydır   •   M  Küçült",0,710,13,Color.WHITE)
  draw_string(font,Vector2(720,size.y-11),"%.1f km"%route.scale_km(),2,134,13,teal)
  draw_set_transform(Vector2(350,-38))
  draw_line(Vector2(19,54),Vector2(43,54),Color("ed82ff"),3.)
  draw_string(font,Vector2(49,59),"Plan",0,-1,13,Color.WHITE)
  draw_dashed_line(Vector2(96,54),Vector2(122,54),gold,2.,5.)
  draw_string(font,Vector2(127,59),"Hedef",0,-1,13,Color.WHITE)
  draw_line(Vector2(182,54),Vector2(205,54),teal,2.)
  draw_string(font,Vector2(211,59),"İz",0,-1,13,Color.WHITE)
  draw_set_transform(Vector2.ZERO)
  if loaded==0:draw_string(font,Vector2(15,54),"Harita verisi bekleniyor" if net and missing.is_empty() else "Çevrimdışı rota",0,-1,13,Color("b0c7d2"))
 else:
  draw_string(font,Vector2(9,17),"K ↑   •   "+closest.left(18)+("   •   GPS" if loaded==0 else ""),0,-1,13,teal)
  draw_string(font,Vector2(9,size.y-7),"M  Harita    ±  Ölçek    L  İsimler    /    %.1f km"%route.mini_km,0,-1,12,Color.WHITE)