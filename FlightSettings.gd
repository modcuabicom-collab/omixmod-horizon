extends Control

var app
var toggle_btn=Button.new()
var panel_box=Panel.new()
var plane_opt=OptionButton.new()
var cam_opt=OptionButton.new()
var weather_opt=OptionButton.new()
var quality_opt=OptionButton.new()
var time_opt=OptionButton.new()
var emerg_opt=OptionButton.new()
var volume_slider=HSlider.new()
var volume_val=Label.new()
var traffic_btn=Button.new()
var ships_btn=Button.new()
var labels_btn=Button.new()
var ap_btn=Button.new()
var speed_btn=Button.new()
var alt_btn=Button.new()
var log_label=Label.new()
var close_btn=Button.new()
var menu_btn=Button.new()

func style(bg,r=10,border="00000000",pad=0):
	var box=StyleBoxFlat.new()
	box.bg_color=Color(bg)
	box.set_corner_radius_all(r)
	box.set_border_width_all(1)
	box.border_color=Color(border)
	box.set_content_margin_all(pad)
	return box

func decorate(node):
	node.add_theme_font_size_override("font_size",13)
	node.add_theme_color_override("font_color",Color("f4f8ff"))
	for pair in [["normal","15283b","2a4257"],["focus","1a3346","56dfc2"],["hover","20394d","46657d"],["pressed","163b45","56dfc2"]]:
		node.add_theme_stylebox_override(pair[0],style(pair[1],9,pair[2],8))

func add_label(parent,text,x,y,w,h,sz=12,color="a9bfd3",bold=false):
	var l=Label.new()
	l.text=text
	l.position=Vector2(x,y)
	l.size=Vector2(w,h)
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size",sz)
	l.add_theme_color_override("font_color",Color(color))
	if bold:
		var font=FontVariation.new()
		font.base_font=ThemeDB.fallback_font
		font.variation_embolden=.65
		l.add_theme_font_override("font",font)
	l.mouse_filter=MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _make_toggle(text,x,y,cb):
	add_label(panel_box,text,x,y,130,36,13,"f4f8ff")
	var btn=Button.new()
	btn.toggle_mode=true
	btn.position=Vector2(x+136,y)
	btn.size=Vector2(92,36)
	btn.focus_mode=FOCUS_NONE
	decorate(btn)
	btn.add_theme_stylebox_override("pressed",style("51e3c3",9,"64f4d6",8))
	btn.add_theme_color_override("font_pressed_color",Color("062927"))
	btn.toggled.connect(cb)
	panel_box.add_child(btn)
	return btn

func setup(host):
	app=host
	mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	hide()

	toggle_btn.text="Ayarlar   ·   Esc"
	toggle_btn.tooltip_text="Oyun içi ayarlar (Esc / O)"
	toggle_btn.position=Vector2(1108,14)
	toggle_btn.size=Vector2(150,40)
	toggle_btn.focus_mode=FOCUS_NONE
	decorate(toggle_btn)
	toggle_btn.add_theme_stylebox_override("normal",style("0b1c2bf5",10,"496073",8))
	toggle_btn.pressed.connect(toggle)
	add_child(toggle_btn)

	panel_box.position=Vector2(380,82)
	panel_box.size=Vector2(520,556)
	var bg=style("091827f2",16,"345067")
	bg.shadow_size=10
	bg.shadow_color=Color("07132244")
	panel_box.add_theme_stylebox_override("panel",bg)
	panel_box.hide()
	add_child(panel_box)

	add_label(panel_box,"Oyun İçi Ayarlar",22,14,240,28,18,"f7fbff",true)
	add_label(panel_box,"Esc / O",428,14,70,28,12,"85a7c2").horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT

	add_label(panel_box,"Uçak",22,50,228,18)
	for t in app.Fleet.TYPES:
		plane_opt.add_item(t[0].replace("  •  "," · "))
	plane_opt.position=Vector2(22,70)
	plane_opt.size=Vector2(228,36)
	plane_opt.fit_to_longest_item=false
	plane_opt.clip_text=true
	decorate(plane_opt)
	plane_opt.item_selected.connect(on_plane)
	panel_box.add_child(plane_opt)

	add_label(panel_box,"Kamera (C / V)",270,50,228,18)
	for item in ["Takip","Kokpit","Kanat","Ön","Serbest"]:
		cam_opt.add_item(item)
	cam_opt.position=Vector2(270,70)
	cam_opt.size=Vector2(228,36)
	cam_opt.fit_to_longest_item=false
	cam_opt.clip_text=true
	decorate(cam_opt)
	cam_opt.item_selected.connect(on_cam)
	panel_box.add_child(cam_opt)

	add_label(panel_box,"Hava",22,114,228,18)
	for item in ["Canlı hava","Açık","Parçalı bulutlu","Fırtına"]:
		weather_opt.add_item(item)
	weather_opt.position=Vector2(22,134)
	weather_opt.size=Vector2(228,36)
	weather_opt.fit_to_longest_item=false
	weather_opt.clip_text=true
	decorate(weather_opt)
	weather_opt.item_selected.connect(on_weather)
	panel_box.add_child(weather_opt)

	add_label(panel_box,"Grafik kalitesi",270,114,228,18)
	for item in ["Ekonomik","Dengeli","Yüksek"]:
		quality_opt.add_item(item)
	quality_opt.position=Vector2(270,134)
	quality_opt.size=Vector2(228,36)
	quality_opt.fit_to_longest_item=false
	quality_opt.clip_text=true
	decorate(quality_opt)
	quality_opt.item_selected.connect(on_quality)
	panel_box.add_child(quality_opt)

	add_label(panel_box,"Zaman (T)",22,178,228,18)
	for item in ["Öğle","Gün Doğumu","Gün Batımı","Gece"]:
		time_opt.add_item(item)
	time_opt.position=Vector2(22,198)
	time_opt.size=Vector2(228,36)
	time_opt.fit_to_longest_item=false
	time_opt.clip_text=true
	decorate(time_opt)
	time_opt.item_selected.connect(on_time)
	panel_box.add_child(time_opt)

	add_label(panel_box,"Acil Durum",270,178,228,18)
	for item in ["Normal","Motor Arızası","Rüzgar Makası"]:
		emerg_opt.add_item(item)
	emerg_opt.position=Vector2(270,198)
	emerg_opt.size=Vector2(228,36)
	emerg_opt.fit_to_longest_item=false
	emerg_opt.clip_text=true
	decorate(emerg_opt)
	emerg_opt.item_selected.connect(on_emerg)
	panel_box.add_child(emerg_opt)

	add_label(panel_box,"Ses düzeyi",22,246,160,18)
	volume_val=add_label(panel_box,"100%",410,246,88,18,13,"51e3c3",true)
	volume_val.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	volume_slider.min_value=0.0
	volume_slider.max_value=1.0
	volume_slider.step=0.05
	volume_slider.value=1.0
	volume_slider.position=Vector2(22,266)
	volume_slider.size=Vector2(476,22)
	volume_slider.focus_mode=FOCUS_NONE
	volume_slider.value_changed.connect(on_volume)
	panel_box.add_child(volume_slider)

	traffic_btn=_make_toggle("Gerçek trafik",22,300,on_traffic)
	ships_btn=_make_toggle("Deniz trafiği",270,300,on_ships)
	labels_btn=_make_toggle("Trafik isimleri",22,344,on_labels)
	ap_btn=_make_toggle("Otopilot (B)",270,344,on_ap)
	speed_btn=_make_toggle("Hız sabitle (X)",22,388,on_speed_hold)
	alt_btn=_make_toggle("İrtifa sabitle (Z)",270,388,on_alt_hold)

	log_label=add_label(panel_box,"",22,436,476,26,12,"51e3c3",true)
	log_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER

	close_btn.text="Devam Et"
	close_btn.position=Vector2(22,480)
	close_btn.size=Vector2(228,44)
	close_btn.focus_mode=FOCUS_NONE
	decorate(close_btn)
	for state in ["normal","pressed","hover","focus"]:
		close_btn.add_theme_stylebox_override(state,style("51e3c3" if state=="normal" else "7af5da",10))
		close_btn.add_theme_color_override("font_"+("" if state=="normal" else state+"_")+"color",Color("062927"))
	close_btn.pressed.connect(close)
	panel_box.add_child(close_btn)

	menu_btn.text="Ana Menüye Dön"
	menu_btn.position=Vector2(270,480)
	menu_btn.size=Vector2(228,44)
	menu_btn.focus_mode=FOCUS_NONE
	decorate(menu_btn)
	menu_btn.pressed.connect(func():
		close()
		app.show_menu())
	panel_box.add_child(menu_btn)

func is_open():
	return panel_box.visible

func sync():
	plane_opt.select(app.plane.selected)
	cam_opt.select(app.view)
	weather_opt.select(app.weather.selected)
	quality_opt.select(app.quality.selected)
	time_opt.select(app.sky.time_mode)
	var em=0
	if app.d:
		if app.d.engine_fail:em=1
		elif app.d.windshear:em=2
	emerg_opt.select(em)
	volume_slider.set_value_no_signal(app.master_volume)
	volume_val.text="%d%%"%roundi(app.master_volume*100.0)
	traffic_btn.set_pressed_no_signal(app.traffic_enabled)
	traffic_btn.text="Açık" if app.traffic_enabled else "Kapalı"
	ships_btn.set_pressed_no_signal(app.ships_enabled)
	ships_btn.text="Açık" if app.ships_enabled else "Kapalı"
	labels_btn.set_pressed_no_signal(app.traffic_labels)
	labels_btn.text="Açık" if app.traffic_labels else "Kapalı"
	var ap_on=app.d!=null and app.d.ap_enabled
	ap_btn.set_pressed_no_signal(ap_on)
	ap_btn.text="Açık" if ap_on else "Kapalı"
	var sh_on=app.d!=null and app.d.speed_hold
	speed_btn.set_pressed_no_signal(sh_on)
	speed_btn.text="Açık" if sh_on else "Kapalı"
	var ah_on=app.d!=null and app.d.alt_hold
	alt_btn.set_pressed_no_signal(ah_on)
	alt_btn.text="Açık" if ah_on else "Kapalı"
	log_label.text=app.flight_log.summary_text()

func open():
	sync()
	panel_box.show()

func close():
	panel_box.hide()
	get_viewport().gui_release_focus()

func toggle():
	if is_open():close()
	else:open()

func on_plane(idx):
	app.apply_plane(idx)
	get_viewport().gui_release_focus()

func on_cam(idx):
	app.set_view(idx)
	get_viewport().gui_release_focus()

func on_weather(idx):
	app.apply_weather(idx)
	get_viewport().gui_release_focus()

func on_quality(idx):
	app.apply_quality(idx)
	get_viewport().gui_release_focus()

func on_time(idx):
	app.apply_time_mode(idx)
	get_viewport().gui_release_focus()

func on_emerg(idx):
	app.apply_emergency(idx)
	get_viewport().gui_release_focus()

func on_volume(val):
	app.apply_volume(val)
	volume_val.text="%d%%"%roundi(val*100.0)

func on_traffic(enabled):
	app.apply_traffic(enabled)
	traffic_btn.text="Açık" if enabled else "Kapalı"
	get_viewport().gui_release_focus()

func on_ships(enabled):
	app.apply_ships(enabled)
	ships_btn.text="Açık" if enabled else "Kapalı"
	get_viewport().gui_release_focus()

func on_labels(enabled):
	app.apply_traffic_labels(enabled)
	labels_btn.text="Açık" if enabled else "Kapalı"
	get_viewport().gui_release_focus()

func on_ap(_enabled):
	app.toggle_ap()
	sync()
	get_viewport().gui_release_focus()

func on_speed_hold(_enabled):
	app.toggle_speed_hold()
	sync()
	get_viewport().gui_release_focus()

func on_alt_hold(_enabled):
	app.toggle_alt_hold()
	sync()
	get_viewport().gui_release_focus()
