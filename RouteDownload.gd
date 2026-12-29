extends Panel
const Plan=preload("res://Corridor.gd")
const HEADER="User-Agent: OMIXMOD-Horizon/0.3 (Godot Flight Simulator; route maps)"
const LIMIT=50000000
const MAX_TILE=6000000
var cache=preload("res://TileCache.gd").new()
var host
var total=0
var ready_count=0
var todo=[]
var failed=[]
var requests={}
var server=""
var running=false
var sent=0
var received=0
var reserved=0
var interrupted=false
var heading
var status
var tally
var bar=ProgressBar.new()
var action=Button.new()
var skip=Button.new()
var cancel=Button.new()
var planning=Thread.new()
var plan=Plan.new()
var scanning=false
var disk_error=false

func add_control(node,x,y,w,h):
 add_child(node)
 node.position=Vector2(x,y)
 node.size=Vector2(w,h)

func label_at(text,y,px,color):
 var l=Label.new()
 l.text=text
 l.add_theme_color_override("font_color",Color(color))
 l.add_theme_font_size_override("font_size",px)
 l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 add_control(l,26,y,408,40)
 return l

func begin(app):
 host=app
 var menu=host.menu
 var a=host.selected(host.dep)
 var b=host.selected(host.dest)
 menu.hide()
 position=menu.position
 size=menu.size
 add_theme_stylebox_override("panel",menu.style("091827fa",22,"345067"))
 label_at("HORIZON    /    UÇUŞ PLANI",26,14,"65e4ca")
 heading=label_at("Rota hazırlanıyor",72,26,"ffffff")
 label_at(menu.places.city(a)+"   →   "+menu.places.city(b),122,18,"e1edf7")
 label_at("Binalar, yollar ve arazi   •   "+menu.distance_label.text,155,14,"a6bfd4")
 status=label_at("Uçuş koridoru hesaplanıyor…",219,16,"e1edf7")
 bar.show_percentage=false
 bar.add_theme_stylebox_override("fill",menu.style("51e3c3",5))
 bar.add_theme_stylebox_override("background",menu.style("1a3346",5))
 add_control(bar,26,267,408,11)
 tally=label_at("",295,14,"a6bfd4")
 label_at("Her paket en fazla 3.000 karo ve 50 MB içerir.",349,14,"a6bfd4")
 label_at("Kaydedilen bölgeler sonraki uçuşlarda kullanılır.",375,14,"a6bfd4")
 for button in [action,skip,cancel]:menu.decorate(button)
 add_control(action,26,438,408,48)
 action.hide()
 action.pressed.connect(start_batch)
 skip.text="Beklemeden uç"
 skip.pressed.connect(launch.bind(false))
 add_control(skip,26,501,198,46)
 cancel.text="Menüye dön"
 cancel.pressed.connect(back)
 add_control(cancel,236,501,198,46)
 label_at("OpenFreeMap  © OpenMapTiles  © OpenStreetMap",590,13,"95afc3")
 label_at("Terrain Tiles  © Mapzen & contributors",616,13,"95afc3")
 if planning.start(plan.build.bind(a,b,host.quality.selected+1))!=OK:
  scan(plan.build(a,b,host.quality.selected+1))

func _process(_dt):
 if planning.is_started() and not planning.is_alive():
  scan(planning.wait_to_finish())
 if running:dispatch()

func scan(keys):
 scanning=true
 total=keys.size()
 bar.max_value=maxi(total,1)
 status.text="Kayıtlı harita verileri kontrol ediliyor"
 var timestamp=Time.get_ticks_msec()
 for k in keys:
  if interrupted:return
  var name=Plan.name_for(k)
  if Plan.bundled(k) or FileAccess.file_exists(cache.archive_path(name)):
   ready_count+=1
  else:
   var data=cache.read(name)
   if not data.is_empty() and cache.store_route(name,data):ready_count+=1
   else:todo.append(k)
  if Time.get_ticks_msec()-timestamp>5:
   update_progress()
   await get_tree().process_frame
   timestamp=Time.get_ticks_msec()
 scanning=false
 if interrupted:return
 todo.reverse()
 start_batch()

func update_progress():
 bar.value=ready_count
 tally.text="%d / %d karo hazır"%[ready_count,total]
 if sent>0:tally.text+="     •     Paket %.1f MB"%(received/1000000.)

func start_batch():
 if interrupted or scanning or running:return
 action.hide()
 sent=0
 received=0
 reserved=0
 disk_error=false
 todo.append_array(failed)
 failed.clear()
 update_progress()
 if todo.is_empty():
  complete()
  return
 if server=="" and todo.any(func(k):return k.z>0):
  status.text="Harita sunucusuna bağlanılıyor…"
  var req=HTTPRequest.new()
  add_child(req)
  req.timeout=12
  var info=null
  if req.request("https://tiles.openfreemap.org/planet",[HEADER])==OK:
   var response=await req.request_completed
   if response[1]==200:info=JSON.parse_string(response[3].get_string_from_utf8())
  req.queue_free()
  if interrupted:return
  if info is Dictionary and info.get("tiles",[]).size()>0 and str(info.tiles[0]).begins_with("https://tiles.openfreemap.org/"):
   server=info.tiles[0]
  else:
   prompt("Sunucuya ulaşılamadı.","Tekrar dene")
   return
 status.text="Uçuş koridoru indiriliyor"
 running=true

func prompt(message,button):
 running=false
 status.text=message
 action.text=button
 action.show()

func dispatch():
 while requests.size()<4 and not todo.is_empty() and sent<3000 and received+reserved+MAX_TILE<=LIMIT and not disk_error:
  var k=todo.pop_back()
  var url="https://s3.amazonaws.com/elevation-tiles-prod/terrarium/%d/%d/%d.png"%[-k.z,k.x,k.y] if k.z<0 else server.replace("{z}",str(k.z)).replace("{x}",str(k.x)).replace("{y}",str(k.y))
  var req=HTTPRequest.new()
  req.accept_gzip=false
  req.body_size_limit=MAX_TILE
  req.timeout=18
  add_child(req)
  requests[req]=k
  sent+=1
  reserved+=MAX_TILE
  req.request_completed.connect(on_tile.bind(req))
  var headers=PackedStringArray([HEADER])
  if k.z>0:headers.append("Accept-Encoding: gzip")
  if req.request(url,headers)!=OK:
   on_tile(-1,0,[],PackedByteArray(),req)
   break
 if not requests.is_empty():return
 if disk_error:prompt("Dosya yazılamadı. Disk alanını kontrol et.","Tekrar dene")
 elif not todo.is_empty():prompt("Paket tamamlandı. Kalan bölgeyi indir.","Sonraki paketi indir")
 elif not failed.is_empty():prompt("%d karo alınamadı."%failed.size(),"Eksikleri yeniden dene")
 else:complete()

func on_tile(result,code,_headers,body,req):
 if interrupted:return
 var k=requests[req]
 requests.erase(req)
 req.queue_free()
 reserved-=MAX_TILE
 received+=body.size() if result==HTTPRequest.RESULT_SUCCESS else MAX_TILE
 if k.z>0 and result==HTTPRequest.RESULT_SUCCESS and (code==204 or (code==200 and body.is_empty())):
  # An empty protobuf Tile represents an area without any features.
  body=PackedByteArray([26,0])
  code=200
 var ok=result==HTTPRequest.RESULT_SUCCESS and code==200 and body.size()>0
 if ok and k.z<0:
  var image=Image.new()
  ok=image.load_png_from_buffer(body)==OK and image.get_size()==Vector2i(256,256)
 elif ok:
  ok=body[0]==26 or (body.size()>2 and body[0]==31 and body[1]==139)
 if ok:
  if cache.store_route(Plan.name_for(k),body):ready_count+=1
  else:
   disk_error=true
   failed.append(k)
 else:failed.append(k)
 update_progress()

func complete():
 running=false
 update_progress()
 if plan.unsupported:
  status.text="85° ötesinde harita kapsamı sınırlı."
 else:status.text="Rota verileri hazır"
 heading.text="Rota hazır"
 skip.text="Uçuşa başla"
 await get_tree().create_timer(.35).timeout
 if not interrupted:launch(true)

func launch(prepared):
 if interrupted:return
 interrupted=true
 host.start(false)
 if prepared or (total>0 and ready_count==total):host.wait_for_origin()
 queue_free()

func back():
 interrupted=true
 host.menu.show()
 queue_free()

func _unhandled_key_input(event):
 if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:back()

func _exit_tree():
 if planning.is_started():planning.wait_to_finish()
