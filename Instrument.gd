extends Control

var visor=preload("res://HeadUp.gd").new()
var flight
var course=0.
var remaining=0.
var position_ll=Vector2.ZERO
var departure=""
var destination=""
var source=""
const WHITE=Color("f3f8ff")
const MUTED=Color("a1b9cf")
const MINT=Color("52f0cd")
const AMBER=Color("ffca52")
const MAGENTA=Color("fa85ff")
const INK=Color("06111e")
const FACE=Color("0b1c2bf5")
const R=74.
const DIAL_AREA=Rect2(1084,222,174,380)
var font=ThemeDB.fallback_font
var bold=FontVariation.new()
var strip=StyleBoxFlat.new()
var readout=StyleBoxFlat.new()

func _init():
 add_child(visor)
 bold.base_font=font
 bold.variation_embolden=.62
 strip.bg_color=FACE
 strip.set_corner_radius_all(12)
 strip.set_border_width_all(1)
 strip.border_color=Color("496073")
 strip.shadow_color=Color("00101f45")
 strip.shadow_size=5
 readout.bg_color=INK
 readout.set_corner_radius_all(5)
 readout.set_border_width_all(1)
 readout.border_color=Color("879cb3")

func text_at(x,y,txt,px,tint,strong=false,width=-1):
 draw_string(bold if strong else font,Vector2(x,y),txt,HORIZONTAL_ALIGNMENT_LEFT,width,px,tint)

func centered(pt,txt,px,tint):
 var width=bold.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
 text_at(roundf(pt.x-width*.5),roundf(pt.y+px*.36),txt,px,tint,true)

func angle_label(degrees):
 return "%03d°"%posmod(roundi(degrees),360)

func format_time(seconds):
 var total=maxi(0,roundi(seconds))
 var h=total/3600
 var m=(total%3600)/60
 var s=total%60
 if h>0:return "%d:%02d:%02d"%[h,m,s]
 return "%02d:%02d"%[m,s]

func metric(x,title,value,unit,color=WHITE):
 text_at(x,18,title,11,MUTED,true)
 text_at(x,45,value,23,color,true)
 var extent=bold.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,23).x
 text_at(x+extent+5,44,unit,12,MUTED,true)

func short_name(name):
 var short=name
 while short.length()>1 and bold.get_string_size(short,0,-1,14).x>107.:
  short=short.left(short.length()-1)
 return short+"…" if short!=name else name

func telemetry():
 draw_set_transform(Vector2(22,14))
 draw_style_box(strip,Rect2(0,0,836,86))
 for x in [112,239,365,456,578,681,755]:
  draw_line(Vector2(x,12),Vector2(x,45),Color("344a5e"),1.)
 draw_line(Vector2(14,55),Vector2(822,55),Color("344a5e"),1.)
 metric(15,"HAVA HIZI","%03d"%roundi(flight.speed*1.944),"KT",AMBER if flight.stall else MINT)
 metric(127,"İRTİFA  MSL","%d"%roundi(flight.pos.y*3.28084),"FT")
 metric(254,"YERDEN  AGL","%d"%roundi(flight.agl*3.28084),"FT")
 metric(380,"YÖN",angle_label(rad_to_deg(flight.heading)),"",AMBER)
 var rate=flight.vel.y
 metric(471,"DİKEY HIZ","%+.1f"%(rate if absf(rate)>.05 else 0.),"m/s",MINT if rate>.5 else WHITE)
 metric(593,"GAZ","%d"%roundi(flight.power*100),"%")
 for i in 10:
  var x=631+i*3.7
  draw_rect(Rect2(x,11,2.5,8),MINT if flight.power*10>=i+1 else Color("355065"))
 metric(695,"FLAP",str(flight.flap),"")
 metric(769,"YÜK","%.1f"%flight.load_g,"G")
 var route_name=short_name(departure)+"   →   "+short_name(destination)
 var route_width=minf(272.,bold.get_string_size(route_name,0,-1,14).x)
 draw_colored_polygon(PackedVector2Array([Vector2(15,76),Vector2(21,62),Vector2(27,76),Vector2(21,73)]),MINT)
 text_at(37,76,route_name,14,WHITE,true,272)
 text_at(52+route_width,76,"%.1f km"%remaining,14,MUTED)
 text_at(440,76,"HEDEF",11,MUTED,true)
 text_at(489,76,angle_label(course),15,MAGENTA,true)
 text_at(552,76,"%.4f° %s   %.4f° %s"%[absf(position_ll.y),"N" if position_ll.y>=0 else "S",absf(position_ll.x),"E" if position_ll.x>=0 else "W"],13,MUTED)
 text_at(741,76,source,12,MINT,true,84)
 draw_set_transform(Vector2.ZERO)
 draw_style_box(readout,Rect2(871,14,151,86))
 text_at(882,33,"G   İNİŞ TAKIMI",11,MUTED,true)
 text_at(882,56,flight.gear_label(),15,MINT if flight.gear==1. else AMBER,true)
 text_at(882,88,"%d km/sa"%roundi(flight.speed*3.6),16,WHITE,true)
 var f_pct=roundi(flight.fuel*100.0)
 text_at(966,56,"YAKIT %d%%"%f_pct,11,AMBER if f_pct<=15 else MUTED,true)
 draw_style_box(readout,Rect2(1034,62,224,52))
 draw_line(Vector2(1142,71),Vector2(1142,105),Color("344a5e"),1.)
 text_at(1046,79,"GEÇEN SÜRE",10,MUTED,true)
 text_at(1046,103,format_time(flight.elapsed),17,WHITE,true)
 var gspd=maxf(Vector2(flight.vel.x,flight.vel.z).length(),flight.speed)
 var est_spd=flight.vr*1.65
 if flight.limit_kmh>0.:est_spd=minf(est_spd,flight.limit_kmh/3.6*0.85)
 var calc_spd=gspd if gspd>15.0 else maxf(est_spd,30.0)
 var eta_txt=format_time((remaining*1000.0)/calc_spd)
 text_at(1154,79,"KALAN SÜRE",10,MUTED,true)
 text_at(1154,103,eta_txt,17,MINT,true)
 draw_style_box(readout,Rect2(1034,120,224,82))
 draw_line(Vector2(1046,147),Vector2(1246,147),Color("344a5e"),1.)
 draw_line(Vector2(1046,174),Vector2(1246,174),Color("344a5e"),1.)
 var ap_on=flight.ap_enabled or flight.assist
 var ap_txt="OTOPİLOT: OTO İNİŞ" if flight.assist else ("OTOPİLOT: AÇIK" if flight.ap_enabled else "B  OTOPİLOT: KAPALI")
 text_at(1046,139,ap_txt,12,MINT if ap_on else MUTED,true)
 var sh_txt="HIZ SABİT: %d km/sa"%roundi(flight.hold_speed*3.6) if flight.speed_hold else "X  HIZ SABİT: KAPALI"
 text_at(1046,166,sh_txt,12,MINT if flight.speed_hold else MUTED,true)
 var ah_txt="İRTİFA SABİT: %d ft"%roundi(flight.hold_alt*3.28084) if flight.alt_hold else "Z  İRTİFA SABİT: KAPALI"
 text_at(1046,193,ah_txt,12,MINT if flight.alt_hold else MUTED,true)

func bezel(center):
 draw_set_transform(center)
 draw_circle(Vector2(0,3),83,Color("03111c40"),true,-1,true)
 draw_circle(Vector2.ZERO,81,INK,true,-1,true)
 draw_arc(Vector2.ZERO,79,0,TAU,128,Color("51677b"),1.5,true)
 draw_arc(Vector2.ZERO,79,PI*1.08,PI*1.89,64,Color("9db2c4"),1.4,true)
 draw_circle(Vector2.ZERO,R,FACE,true,-1,true)

func compass(center):
 bezel(center)
 draw_arc(Vector2.ZERO,37,0,TAU,96,Color("364d62"),1.,true)
 for i in 72:
  var v=Vector2.UP.rotated(deg_to_rad(i*5.)-flight.heading)
  var major=i%6==0
  draw_line(v*(61. if major else (65. if i%2==0 else 69.)),v*73.,WHITE if i%2==0 else MUTED,2. if major else 1.,true)
  if major:
   var name=["N","E","S","W"][i/18] if i%18==0 else "%02d"%(i*5/10)
   centered(v*50.,name,15 if i%18==0 else 11,WHITE if i%18==0 else MUTED)
 # Ground track comes from horizontal velocity, independent of heading.
 var velocity=Vector2(flight.vel.x,flight.vel.z)
 if velocity.length()>1.:
  var track=Vector2.UP.rotated(atan2(velocity.x,-velocity.y)-flight.heading)*61.
  draw_polyline(PackedVector2Array([track+Vector2.UP*4,track+Vector2.RIGHT*4,track+Vector2.DOWN*4,track+Vector2.LEFT*4,track+Vector2.UP*4]),MINT,1.6,true)
 draw_set_transform(center,deg_to_rad(course)-flight.heading)
 draw_line(Vector2(0,38),Vector2(0,-32),MAGENTA,2.,true)
 draw_colored_polygon(PackedVector2Array([Vector2(0,-42),Vector2(6,-27),Vector2(0,-31),Vector2(-6,-27)]),MAGENTA)
 draw_line(Vector2(0,-64),Vector2(0,-73),MAGENTA,4.,true)
 draw_set_transform(center)
 var plane=PackedVector2Array([Vector2(0,-16),Vector2(2,-12),Vector2(2,-4),Vector2(15,3),Vector2(15,6),Vector2(2,3),Vector2(1.5,11),Vector2(6,14),Vector2(6,16),Vector2(0,14),Vector2(-6,16),Vector2(-6,14),Vector2(-1.5,11),Vector2(-2,3),Vector2(-15,6),Vector2(-15,3),Vector2(-2,-4),Vector2(-2,-12),Vector2(0,-16)])
 draw_polyline(plane,INK,3.,true)
 draw_colored_polygon(plane,WHITE)
 draw_colored_polygon(PackedVector2Array([Vector2(-6,-77),Vector2(6,-77),Vector2(0,-66)]),AMBER)
 draw_style_box(readout,Rect2(-31,-102,62,26))
 centered(Vector2(0,-89),angle_label(rad_to_deg(flight.heading)),17,AMBER)
 draw_set_transform(Vector2.ZERO)

func hemisphere(h,side,edge,far_color):
 # Each circular segment ends exactly at the moving horizon chord.
 if h*side>=R-.05:return
 var full=h*side<=-R+.05
 var angle=PI if full else acos(h*side/R)
 var points=PackedVector2Array()
 var colors=PackedColorArray()
 var steps=maxi(4,ceili(48.*angle/PI))
 for i in range(steps if full else steps+1):
  var a=lerpf(-angle,angle,float(i)/steps)
  var p=Vector2(sin(a),cos(a)*side)*R
  points.append(p)
  colors.append(edge.lerp(far_color,clampf(absf(p.y-h)/R,0.,1.)))
 draw_polygon(points,colors)

func attitude(center):
 bezel(center)
 draw_set_transform(center,flight.bank)
 var h=rad_to_deg(flight.pitch)*2.25
 hemisphere(h,-1.,Color("499ed2"),Color("134986"))
 hemisphere(h,1.,Color("aa693b"),Color("603b2c"))
 if absf(h)<R:
  var w=sqrt(R*R-h*h)
  draw_line(Vector2(-w,h),Vector2(w,h),WHITE,2.,true)
 for deg in range(-90,91,5):
  var y=h-deg*2.25
  if deg==0 or absf(y)>45:continue
  var span=17. if deg%10==0 else 8.
  draw_line(Vector2(-span,y),Vector2(span,y),WHITE,1.4,true)
  if deg%10==0:
   for side in [-1,1]:
    draw_line(Vector2(side*span,y),Vector2(side*span,y+sign(deg)*3.),WHITE,1.3,true)
    var label_pos=Vector2(side*28.,y)
    var fixed=label_pos.rotated(flight.bank)
    if absf(fixed.x)<16 or absf(fixed.y)>10:
     centered(label_pos,str(absi(deg)),10,WHITE)
 for deg in [-60,-45,-30,-20,-10,10,20,30,45,60]:
  var v=Vector2.UP.rotated(deg_to_rad(deg))
  draw_line(v*(60 if deg%30==0 else 65),v*71,WHITE,2.,true)
 draw_colored_polygon(PackedVector2Array([Vector2(0,-62),Vector2(-5,-72),Vector2(5,-72)]),WHITE)
 draw_set_transform(center)
 draw_colored_polygon(PackedVector2Array([Vector2(0,-62),Vector2(-5,-53),Vector2(5,-53)]),AMBER)
 for side in [-1,1]:
  var wing=PackedVector2Array([Vector2(57*side,0),Vector2(21*side,0),Vector2(21*side,7)])
  draw_polyline(wing,INK,7.,true)
  draw_polyline(wing,AMBER,3.5,true)
 draw_rect(Rect2(-5,-5,10,10),INK)
 draw_rect(Rect2(-3,-3,6,6),AMBER)
 draw_arc(Vector2.ZERO,R,0,TAU,128,INK,2.,true)
 var bank=roundi(rad_to_deg(flight.bank))
 var value="%d°"%absi(bank)
 if bank!=0:value=("L  " if bank>0 else "R  ")+value
 draw_style_box(readout,Rect2(-28,61,56,22))
 centered(Vector2(0,72),value,13,AMBER if absi(bank)>30 else WHITE)
 draw_set_transform(Vector2.ZERO)

func _draw():
 if not flight or visor.visible:return
 telemetry()
 compass(Vector2(1171,330))
 attitude(Vector2(1171,514))
