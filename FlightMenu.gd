extends Panel

var places=preload("res://Places.gd").new()
var app
var terrain_credits=""
var sources=AcceptDialog.new()
var editing
var matches=[]
var results=ItemList.new()
var distance_label
var actions=[]
var night=Button.new()
var before=-1
var first_click=false
var path_color=Color("51e3c3")

func style(bg,r=10,border="00000000",pad=0):
 var box=StyleBoxFlat.new()
 box.bg_color=Color(bg)
 box.set_corner_radius_all(r)
 box.set_border_width_all(1)
 box.border_color=Color(border)
 box.set_content_margin_all(pad)
 return box

func put(node,x,y,w,h):
 add_child(node)
 node.position=Vector2(x,y)
 node.size=Vector2(w,h)
 return node

func title(text,x,y,w,h,sz=14,color="a9bfd3",bold=false):
 var l=Label.new()
 l.text=text
 l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 l.add_theme_font_size_override("font_size",sz)
 l.add_theme_color_override("font_color",Color(color))
 if bold:
  var font=FontVariation.new()
  font.base_font=ThemeDB.fallback_font
  font.variation_embolden=.65
  l.add_theme_font_override("font",font)
 l.mouse_filter=MOUSE_FILTER_IGNORE
 return put(l,x,y,w,h)

func decorate(node):
 node.add_theme_font_size_override("font_size",15)
 node.add_theme_color_override("font_color",Color("f4f8ff"))
 for pair in [["normal","15283b","2a4257"],["focus","1a3346","56dfc2"],["hover","20394d","46657d"],["pressed","163b45","56dfc2"]]:
  node.add_theme_stylebox_override(pair[0],style(pair[1],9,pair[2],10))
 if node is LineEdit:
  node.add_theme_color_override("font_placeholder_color",Color("93aabd"))
  node.add_theme_color_override("caret_color",path_color)
  node.add_theme_color_override("selection_color",Color("29637a"))

func option(node,text,items,x,y):
 title(text,x,y,193,19,13)
 decorate(node)
 node.fit_to_longest_item=false
 node.clip_text=true
 for item in items:node.add_item(item)
 put(node,x,y+24,197,42)

func route_field(node,text,code,y):
 title(text,53,y,195,18,13)
 title("Şehir veya havalimanı",204,y,181,18,12,"849eb7").horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
 decorate(node)
 node.placeholder_text="Şehir veya havalimanı ara"
 node.clear_button_enabled=true
 node.select_all_on_focus=true
 put(node,53,y+22,333,43)
 node.text_changed.connect(lookup.bind(node))
 node.gui_input.connect(keys.bind(node))
 node.focus_entered.connect(begin.bind(node))
 node.focus_exited.connect(blur.bind(node))
 choose(node,places.codes[places.fold(code)])

func begin(node):
 before=node.get_meta("airport",-1)
 editing=node
 first_click=true
 node.select_all.call_deferred()

func blur(node):
 if editing==node and (not results.visible or not results.get_global_rect().has_point(get_global_mouse_position())):
  finish()

func choose(node,idx):
 node.set_meta("airport",idx)
 node.text=places.display(app.ports[idx]) if idx>=0 else ""
 node.tooltip_text=node.text
 node.caret_column=0
 node.deselect()

func finish():
 if editing==null:return
 var node=editing
 editing=null
 results.hide()
 if node.get_meta("airport",-1)>=0:choose(node,node.get_meta("airport"))
 node.release_focus()
 app.refresh()

func lookup(text,node):
 editing=node
 matches=places.find_airports(text)
 results.clear()
 results.position=Vector2(53,node.position.y+46)
 node.set_meta("airport",-1)
 node.tooltip_text=""
 for hit in matches:
  var a=app.ports[hit[0]]
  var suffix=hit[1] if hit[1]!="" else ("Türkiye" if a[12]=="TR" else a[12])
  var name=places.display(a)+"   ·   "+suffix
  results.add_item(name)
  results.set_item_tooltip(results.item_count-1,name+"  ("+a[0]+")")
 if matches.is_empty():
  results.add_item("Eşleşme yok. Başka bir yer dene.")
  results.set_item_disabled(0,true)
 else:
  node.set_meta("airport",matches[0][0])
  results.select(0)
  results.ensure_current_is_visible()
 results.size=Vector2(378,mini(results.item_count,6)*36+16)
 results.visible=text.strip_edges()!=""
 app.refresh()

func take(index):
 if editing==null or index<0 or index>=matches.size():return
 choose(editing,matches[index][0])
 finish()

func keys(event,node):
 if event is InputEventKey:first_click=false
 if not event is InputEventKey or not event.pressed:return
 if event.keycode==KEY_ESCAPE:
  choose(node,before)
  finish()
 elif event.keycode in [KEY_ENTER,KEY_KP_ENTER]:
  finish()
 elif event.keycode in [KEY_DOWN,KEY_UP] and results.visible and matches.size()>0:
  var idx=clampi(results.get_selected_items()[0]+(1 if event.keycode==KEY_DOWN else -1),0,matches.size()-1)
  results.select(idx)
  results.ensure_current_is_visible()
  node.set_meta("airport",matches[idx][0])
  app.refresh()
 else:return
 node.accept_event()

func _input(event):
 if not visible or editing==null:return
 if event is InputEventMouseButton and not event.pressed and event.button_index==MOUSE_BUTTON_LEFT and first_click:
  first_click=false
  if editing.get_global_rect().has_point(event.position):editing.select_all.call_deferred()
 if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
  if editing.get_global_rect().has_point(event.position):return
  if results.visible and results.get_global_rect().has_point(event.position):return
  finish()

func swap():
 finish()
 var old=app.dep.get_meta("airport")
 choose(app.dep,app.dest.get_meta("airport"))
 choose(app.dest,old)
 app.refresh()

func _draw():
 # Swept wing mark and the origin/destination line.
 draw_colored_polygon(PackedVector2Array([Vector2(24,39),Vector2(70,24),Vector2(51,58),Vector2(45,44),Vector2(60,32),Vector2(40,41)]),path_color)
 draw_line(Vector2(24,83),Vector2(436,83),Color("233a50"))
 draw_dashed_line(Vector2(32,178),Vector2(32,234),Color("5f8b9e"),1.6,4.)
 draw_circle(Vector2(32,170),6,path_color,false,2,true)
 draw_circle(Vector2(32,244),6,path_color)
 draw_line(Vector2(24,312),Vector2(436,312),Color("233a50"))

func show_sources():
 sources.dialog_text="OpenFreeMap © OpenMapTiles © OpenStreetMap contributors"+char(10)+"GeoNames  ·  OurAirports  ·  Open-Meteo CC BY 4.0"+char(10)+"Terrain Tiles © Mapzen & contributors  /  Terrain.txt"
 if terrain_credits!="":sources.dialog_text+=char(10)+terrain_credits
 sources.popup_centered()

func setup(host):
 app=host
 places.setup(app.ports,app.towns)
 position=Vector2(24,22)
 size=Vector2(460,676)
 var bg=style("091827fa",22,"345067")
 bg.shadow_size=10
 bg.shadow_color=Color("07132244")
 add_theme_stylebox_override("panel",bg)
 title("HORIZON",81,19,220,41,29,"f7fbff",true)
 night.toggle_mode=true
 night.text="Gece"
 night.tooltip_text="Gece modu  •  Uçuşta T"
 decorate(night)
 night.add_theme_stylebox_override("pressed",style("51e3c3",9,"64f4d6"))
 night.add_theme_color_override("font_pressed_color",Color("062927"))
 night.toggled.connect(app.sky.set_night)
 put(night,228,12,76,34)
 title("OMIXMOD   /   UÇUŞ SİMÜLATÖRÜ",83,55,310,16,11,"85a7c2")
 sources.title="Veri kaynakları"
 sources.ok_button_text="Kapat"
 add_child(sources)
 var credits_button=Button.new()
 credits_button.text="Kaynaklar"
 credits_button.flat=true
 credits_button.add_theme_font_size_override("font_size",13)
 credits_button.add_theme_color_override("font_color",Color("a9bfd3"))
 credits_button.pressed.connect(show_sources)
 put(credits_button,308,26,88,28)
 title("0.3",394,26,41,27,13,"62e1c8").horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
 title("Uçuş planı",24,94,190,28,19,"ffffff",true)
 distance_label=title("",257,94,178,28,15,"5be0c6",true)
 distance_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
 route_field(app.dep,"Kalkış","LTDB",127)
 route_field(app.dest,"Varış","LTAF",201)
 var flip=Button.new()
 decorate(flip)
 flip.text="⇅"
 flip.add_theme_font_size_override("font_size",21)
 flip.tooltip_text="Kalkış ve varışı değiştir"
 flip.pressed.connect(swap)
 put(flip,395,185,41,43)
 app.details.add_theme_font_size_override("font_size",13)
 app.details.add_theme_color_override("font_color",Color("9ebad1"))
 app.details.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 put(app.details,53,277,384,22)
 var names=[]
 for t in app.Fleet.TYPES:names.append(t[0].replace("  •  "," · "))
 option(app.plane,"Uçak",names,24,329)
 option(app.paint,"Gövde rengi",["Okyanus mavisi","Kızıl","Petrol yeşili","Altın","Grafit"],239,329)
 option(app.weather,"Hava",["Canlı hava","Açık","Parçalı bulutlu","Fırtına"],24,408)
 option(app.quality,"Grafik kalitesi",["Ekonomik","Dengeli","Yüksek"],239,408)
 app.quality.select(1)
 title("Kaptan adı",24,478,193,18,13)
 decorate(app.captain)
 app.captain.placeholder_text="Kaptan adı"
 app.captain.text="Kaptan"
 app.captain.max_length=24
 put(app.captain,24,500,197,38)
 title("Çoklu oyuncu",239,478,193,18,13)
 app.mp_toggle.toggle_mode=true
 app.mp_toggle.button_pressed=true
 app.mp_toggle.text="Açık"
 decorate(app.mp_toggle)
 app.mp_toggle.add_theme_stylebox_override("pressed",style("51e3c3",9,"64f4d6",8))
 app.mp_toggle.add_theme_color_override("font_pressed_color",Color("062927"))
 app.mp_toggle.toggled.connect(func(on):app.mp_toggle.text="Açık" if on else "Kapalı")
 put(app.mp_toggle,239,500,197,38)
 var mp_play=Button.new()
 decorate(mp_play)
 mp_play.text="Multiplayer Oyna"
 for state in ["normal","pressed","hover","focus"]:
  mp_play.add_theme_stylebox_override(state,style("1a4c56" if state=="normal" else "246875",10,"51e3c3"))
  mp_play.add_theme_color_override("font_"+("" if state=="normal" else state+"_")+"color",Color("f4f8ff"))
 mp_play.pressed.connect(func():
  app.mp_toggle.button_pressed=true
  app.prepare_departure())
 put(mp_play,24,544,412,38)
 actions.append(mp_play)
 for i in 3:
  var btn=Button.new()
  decorate(btn)
  btn.text=["Kalkış","Yaklaşma","Şehir turu"][i]
  if i==0:
   for state in ["normal","pressed","hover","focus"]:
    btn.add_theme_stylebox_override(state,style("51e3c3" if state=="normal" else "7af5da",11))
    btn.add_theme_color_override("font_"+("" if state=="normal" else state+"_")+"color",Color("062927"))
  if i==0:
   btn.tooltip_text="Önce uçuş koridorundaki binaları, yolları ve araziyi hazırla"
   btn.pressed.connect(app.prepare_departure)
  else:btn.pressed.connect(app.start.bind(i==1,i==2))
  put(btn,24+i*140,590,132,48)
  actions.append(btn)
 title("W/S  Gaz    ↑/↓  Burun    A/D  Yatış    C  Kamera    G  İniş takımı",24,644,412,23,12,"96afc4").horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 results.focus_mode=Control.FOCUS_NONE
 results.add_theme_stylebox_override("panel",style("0d2134",10,"386075",7))
 results.add_theme_stylebox_override("selected",style("1f5360",6))
 results.add_theme_constant_override("v_separation",13)
 results.add_theme_font_size_override("font_size",15)
 results.add_theme_color_override("font_color",Color("e1ebf6"))
 results.item_clicked.connect(func(i,_p,button):
  if button==MOUSE_BUTTON_LEFT:take(i))
 results.hide()
 add_child(results)
