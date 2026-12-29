extends Control

# Coordinates match the shared 1280 x 720 cockpit canvas.
const C=Vector2(640,360)
const GREEN=Color("87ffb5")
const CYAN=Color("86eeff")
const AMBER=Color("ffda72")
const INK=Color("031c1be0")
const SHADE=Color("04221f80")
var font=FontVariation.new()
var d
var focal=706.
var runway=[]
var offset=Vector2.ZERO

func _init():
 mouse_filter=MOUSE_FILTER_IGNORE
 font.base_font=ThemeDB.fallback_font
 font.variation_embolden=.5
 hide()

func line(a,b,width=1.45,tint=GREEN):
 draw_line(a,b,INK,width+1.9,true)
 draw_line(a,b,tint,width,true)

func stroke(points,tint=GREEN,width=1.6):
 var pts=PackedVector2Array(points)
 draw_polyline(pts,INK,width+2.,true)
 draw_polyline(pts,tint,width,true)

func caption(p,s,px=14,tint=GREEN):
 var w=font.get_string_size(s,0,-1,px).x
 var origin=(p+Vector2(-w*.5,px*.35)).round()
 draw_string_outline(font,origin,s,0,-1,px,4,INK)
 draw_string(font,origin,s,0,-1,px,tint)

func diamond(p,tint=CYAN):
 stroke([p+Vector2.UP*6,p+Vector2.RIGHT*6,p+Vector2.DOWN*6,p+Vector2.LEFT*6,p+Vector2.UP*6],tint,2.)

func bearing(deg):
 return "%03d"%posmod(roundi(deg),360)

func heading(course):
 var hdg=rad_to_deg(d.heading)
 var mid=Vector2(640,110)
 line(mid-Vector2(226,0),mid+Vector2(226,0))
 for i in range(floori(hdg)-25,floori(hdg)+26):
  var x=roundf((i-hdg)*9.)
  if absf(x)>225:continue
  var p=mid+Vector2(x,0)
  line(p,p-Vector2(0,13 if i%5==0 else 5),1.2)
  if i%10==0:caption(p-Vector2(0,26),bearing(i),14)
 var diff=wrapf(course-hdg,-180.,180.)
 var bug=mid+Vector2(clampf(diff*9.,-226.,226.),0)
 if absf(diff)<=25.:diamond(bug)
 else:
  var sign_x=signf(diff)
  stroke([bug+Vector2(-8*sign_x,-6),bug,bug+Vector2(-8*sign_x,6)],CYAN,2.)
 var tag=Rect2(600,30,80,35)
 draw_rect(tag,SHADE)
 draw_rect(tag,GREEN,false,1.5,true)
 caption(Vector2(640,47),bearing(hdg)+"°",23)
 stroke([Vector2(632,69),Vector2(640,79),Vector2(648,69)],GREEN,2.)
 caption(Vector2(468,48),"HDG",14)
 caption(Vector2(812,48),"BRG  "+bearing(course)+"°",15,CYAN)

func tape(speed):
 var side=-1 if speed else 1
 var x=640+side*208
 var value=d.speed*1.94384 if speed else d.pos.y*3.28084
 var interval=5. if speed else 50.
 var unit="KT" if speed else "FT"
 var anchor=Vector2(x,360)
 var outward=Vector2(side,0)
 var right=anchor+outward*56
 draw_rect(Rect2(Vector2(x if not speed else x-92,236),Vector2(92,248)),Color("02191c29"))
 line(anchor+Vector2.UP*124,anchor+Vector2.DOWN*124)
 for n in range(floori(value/interval)-8,floori(value/interval)+9):
  var y=roundf((value/interval-n)*16.)
  if absf(y)>123 or absf(y)<20 or (speed and n<0):continue
  var p=anchor+Vector2(0,y)
  line(p,p+outward*(15 if n%2==0 else 7),1.3)
  if n%2==0 and absf(y)>28:caption(p+outward*49,str(roundi(n*interval)),14)
 var box=PackedVector2Array([anchor,anchor+Vector2(side*13,-18),anchor+Vector2(side*96,-18),anchor+Vector2(side*96,18),anchor+Vector2(side*13,18),anchor])
 draw_colored_polygon(box,Color("031b1ddc"))
 stroke(box,AMBER if speed and d.stall else GREEN,1.8)
 caption(right,str(roundi(value)),23)
 caption(Vector2(x+side*46,214),("TAS  " if speed else "MSL  ")+unit,15)
 if speed:
  if d.ground and not d.landed:
   var vr=d.vr*1.94384
   caption(Vector2(x-46,505),"VR  %d"%roundi(vr),15,CYAN)
   var y=(value-vr)/interval*16.
   if absf(y)<124:diamond(anchor+Vector2(9,y))
  else:
   caption(Vector2(x-46,505),"GS  %d"%roundi(Vector2(d.vel.x,d.vel.z).length()*1.94384),15)
 else:
  caption(Vector2(x+49,505),"AGL  %d"%roundi(d.agl*3.28084),15)
  var fpm=d.vel.y*196.8504
  var marker=Vector2(x+113,360)
  line(marker+Vector2.UP*105,marker+Vector2.DOWN*105,1.2)
  for j in range(-3,4):
   var step=marker+Vector2(0,j*35)
   line(step,step+Vector2(8 if j==0 else 5,0))
  var tip=marker+Vector2(0,-clampf(fpm/3000.,-1.,1.)*105.)
  stroke([tip+Vector2(10,-5),tip,tip+Vector2(10,5)])
  caption(marker+Vector2(45,-13),"V/S",12)
  caption(marker+Vector2(45,7),"%+d"%(roundi(fpm/10.)*10),15)
  caption(marker+Vector2(45,26),"FT/MIN",11)

func ladder():
 # The horizon rotates opposite the bank perceived through the camera.
 draw_set_transform(C,d.bank)
 for deg in range(-85,86,5):
  var delta=d.pitch-deg_to_rad(deg)
  if absf(delta)>.205:continue
  var y=focal*tan(delta)
  var span=135 if deg==0 else (83 if deg%10==0 else 65)
  for side in [-1,1]:
   var inner=Vector2(side*35,y)
   var outer=Vector2(side*span,y)
   if deg<0:
    for i in 4:line(inner.lerp(outer,i*.25),inner.lerp(outer,i*.25+.16))
   else:line(inner,outer,1.9 if deg==0 else 1.45)
   if deg!=0:line(outer,outer+Vector2(0,sign(deg)*6.))
   caption(outer+Vector2(side*19,0),str(deg),13)
 draw_set_transform(Vector2.ZERO)
 for angle in [-60,-45,-30,-20,-10,0,10,20,30,45,60]:
  var v=Vector2.UP.rotated(deg_to_rad(angle))
  line(C+v*185,C+v*(198 if angle%30==0 else 192))
 var roll=clampf(-d.bank,-PI/3,PI/3)
 var vec=Vector2.UP.rotated(roll)
 var tip=C+vec*181
 var tail=C+vec*169
 stroke([tail+vec.orthogonal()*6,tip,tail-vec.orthogonal()*6],AMBER)
 # Fixed aircraft reference and projected ground-relative velocity.
 stroke([C+Vector2(-29,0),C+Vector2(-14,0),C+Vector2(-6,6),C,C+Vector2(6,6),C+Vector2(14,0),C+Vector2(29,0)],AMBER,2.)
 if not d.ground and d.vel.length()>1.:
  var v=get_viewport().get_camera_3d().global_basis.inverse()*d.vel
  var delta=Vector2(v.x,-v.y)*focal/maxf(.1,-v.z)
  var p=C+delta.limit_length(146.)
  var tint=GREEN if delta.length()<=146. and v.z<0 else AMBER
  draw_arc(p,9,0,TAU,40,INK,4.,true)
  draw_arc(p,9,0,TAU,40,tint,2.,true)
  for side in [-1,1]:line(p+Vector2(side*9,0),p+Vector2(side*26,0),2.,tint)
  line(p+Vector2.UP*9,p+Vector2.UP*18,2.,tint)

func guidance():
 var threshold=offset.y-runway[4]*.5
 var approach=not d.ground and threshold>0 and threshold<18000 and absf(offset.x)<5000
 var state="YER" if d.ground else "UÇUŞ"
 if d.ground and not d.landed:state="BURNU KALDIR" if d.speed>=d.vr else "KALKIŞ"
 if d.landed:state="FREN"
 if approach:
  state="YAKLAŞMA"
  var error=d.pos.y-d.t[7]-runway[7]-13.-threshold*.0524
  for i in range(-2,3):
   var a=C+Vector2(i*36,157)
   var b=C+Vector2(197,i*36)
   draw_circle(a,3,INK)
   draw_circle(a,2,GREEN)
   draw_circle(b,3,INK)
   draw_circle(b,2,GREEN)
  diamond(C+Vector2(clampf(-offset.x/maxf(threshold*.043,20.),-1.,1.)*72,157))
  diamond(C+Vector2(197,clampf(error/maxf(threshold*.012,6.),-1.,1.)*72))
 if d.stall:state="STALL"
 caption(Vector2(640,551),state,17,AMBER if d.stall or state=="BURNU KALDIR" else GREEN)
 if d.ground or approach:caption(Vector2(640,574),"RWY "+str(runway[8]),13)
 else:caption(Vector2(640,574),"%+.1f G"%d.load_g,13)

func _draw():
 var panel=get_parent()
 d=panel.flight
 if not d or runway.is_empty():return
 focal=360./tan(deg_to_rad(get_viewport().get_camera_3d().fov)*.5)
 heading(panel.course)
 tape(true)
 tape(false)
 ladder()
 guidance()
 caption(Vector2(415,545),"GAZ  %d%%"%roundi(d.power*100),16)
 caption(Vector2(415,570),"FLAP  %d"%d.flap,14)
 caption(Vector2(415,595),"G  "+d.gear_label(),13,GREEN if d.gear==1. else AMBER)
 caption(Vector2(868,545),panel.short_name(panel.destination),16,CYAN)
 caption(Vector2(868,570),"%.1f km"%panel.remaining,15,CYAN)
