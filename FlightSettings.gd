extends Control

var app
var toggle_btn=Button.new()
var panel_box=Panel.new()
var weather_opt=OptionButton.new()
var quality_opt=OptionButton.new()
var night_btn=Button.new()
var traffic_btn=Button.new()
var labels_btn=Button.new()
var close_btn=Button.new()
var accent=Color("51e3c3")

func style(bg,r=10,border="00000000",pad=0):
	var box=StyleBoxFlat.new()
	box.bg_color=Color(bg)
	box.set_corner_radius_all(r)
	box.set_border_width_all(1)
	box.border_color=Color(border)
	box.set_content_margin_all(pad)
	return box

func decorate(node):
	node.add_theme_font_size_override("font_size",14)
	node.add_theme_color_override("font_color",Color("f4f8ff"))
	for pair in [["normal","15283b","2a4257"],["focus","1a3346","56dfc2"],["hover","20394d","46657d"],["pressed","163b45","56dfc2"]]:
		node.add_theme_stylebox_override(pair[0],style(pair[1],9,pair[2],8))

func add_label(parent,text,x,y,w,h,sz=13,color="a9bfd3",bold=false):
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

func setup(host):
	app=host
	mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	hide()

	toggle_btn.text="Ayarlar   ·   O"
	toggle_btn.tooltip_text="Oyun içi ayarlar (O)"
	toggle_btn.position=Vector2(1118,14)
	toggle_btn.size=Vector2(140,40)
	toggle_btn.focus_mode=FOCUS_NONE
	decorate(toggle_btn)
	toggle_btn.add_theme_stylebox_override("normal",style("0b1c2bf5",10,"496073",8))
	toggle_btn.pressed.connect(toggle)
	add_child(toggle_btn)

	panel_box.position=Vector2(480,145)
	panel_box.size=Vector2(320,414)
	var bg=style("091827f2",16,"345067")
	bg.shadow_size=10
	bg.shadow_color=Color("07132244")
	panel_box.add_theme_stylebox_override("panel",bg)
	panel_box.hide()
	add_child(panel_box)

	add_label(panel_box,"Oyun İçi Ayarlar",22,16,220,28,18,"f7fbff",true)
	add_label(panel_box,"O / Esc",228,16,70,28,12,"85a7c2").horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT

	add_label(panel_box,"Hava",22,56,276,20)
	for item in ["Canlı hava","Açık","Parçalı bulutlu","Fırtına"]:
		weather_opt.add_item(item)
	weather_opt.position=Vector2(22,78)
	weather_opt.size=Vector2(276,38)
	weather_opt.fit_to_longest_item=false
	weather_opt.clip_text=true
	decorate(weather_opt)
	weather_opt.item_selected.connect(on_weather)
	panel_box.add_child(weather_opt)

	add_label(panel_box,"Grafik kalitesi",22,126,276,20)
	for item in ["Ekonomik","Dengeli","Yüksek"]:
		quality_opt.add_item(item)
	quality_opt.position=Vector2(22,148)
	quality_opt.size=Vector2(276,38)
	quality_opt.fit_to_longest_item=false
	quality_opt.clip_text=true
	decorate(quality_opt)
	quality_opt.item_selected.connect(on_quality)
	panel_box.add_child(quality_opt)

	add_label(panel_box,"Gece modu",22,196,170,38,14,"f4f8ff")
	night_btn.toggle_mode=true
	night_btn.position=Vector2(198,196)
	night_btn.size=Vector2(100,38)
	night_btn.focus_mode=FOCUS_NONE
	decorate(night_btn)
	night_btn.add_theme_stylebox_override("pressed",style("51e3c3",9,"64f4d6",8))
	night_btn.add_theme_color_override("font_pressed_color",Color("062927"))
	night_btn.toggled.connect(on_night)
	panel_box.add_child(night_btn)

	add_label(panel_box,"Gerçek trafik",22,244,170,38,14,"f4f8ff")
	traffic_btn.toggle_mode=true
	traffic_btn.position=Vector2(198,244)
	traffic_btn.size=Vector2(100,38)
	traffic_btn.focus_mode=FOCUS_NONE
	decorate(traffic_btn)
	traffic_btn.add_theme_stylebox_override("pressed",style("51e3c3",9,"64f4d6",8))
	traffic_btn.add_theme_color_override("font_pressed_color",Color("062927"))
	traffic_btn.toggled.connect(on_traffic)
	panel_box.add_child(traffic_btn)

	add_label(panel_box,"Uçak isimleri",22,292,170,38,14,"f4f8ff")
	labels_btn.toggle_mode=true
	labels_btn.position=Vector2(198,292)
	labels_btn.size=Vector2(100,38)
	labels_btn.focus_mode=FOCUS_NONE
	decorate(labels_btn)
	labels_btn.add_theme_stylebox_override("pressed",style("51e3c3",9,"64f4d6",8))
	labels_btn.add_theme_color_override("font_pressed_color",Color("062927"))
	labels_btn.toggled.connect(on_labels)
	panel_box.add_child(labels_btn)

	close_btn.text="Kapat"
	close_btn.position=Vector2(22,350)
	close_btn.size=Vector2(276,42)
	close_btn.focus_mode=FOCUS_NONE
	decorate(close_btn)
	for state in ["normal","pressed","hover","focus"]:
		close_btn.add_theme_stylebox_override(state,style("51e3c3" if state=="normal" else "7af5da",10))
		close_btn.add_theme_color_override("font_"+("" if state=="normal" else state+"_")+"color",Color("062927"))
	close_btn.pressed.connect(close)
	panel_box.add_child(close_btn)

func is_open():
	return panel_box.visible

func sync():
	weather_opt.select(app.weather.selected)
	quality_opt.select(app.quality.selected)
	var is_night=app.menu.night.button_pressed
	night_btn.set_pressed_no_signal(is_night)
	night_btn.text="Açık" if is_night else "Kapalı"
	traffic_btn.set_pressed_no_signal(app.traffic_enabled)
	traffic_btn.text="Açık" if app.traffic_enabled else "Kapalı"
	labels_btn.set_pressed_no_signal(app.traffic_labels)
	labels_btn.text="Açık" if app.traffic_labels else "Kapalı"

func open():
	sync()
	panel_box.show()

func close():
	panel_box.hide()
	get_viewport().gui_release_focus()

func toggle():
	if is_open():close()
	else:open()

func on_weather(idx):
	app.apply_weather(idx)
	get_viewport().gui_release_focus()

func on_quality(idx):
	app.apply_quality(idx)
	get_viewport().gui_release_focus()

func on_night(enabled):
	app.menu.night.button_pressed=enabled
	night_btn.text="Açık" if enabled else "Kapalı"
	get_viewport().gui_release_focus()

func on_traffic(enabled):
	app.apply_traffic(enabled)
	traffic_btn.text="Açık" if enabled else "Kapalı"
	get_viewport().gui_release_focus()

func on_labels(enabled):
	app.apply_traffic_labels(enabled)
	labels_btn.text="Açık" if enabled else "Kapalı"
	get_viewport().gui_release_focus()
