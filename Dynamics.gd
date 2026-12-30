extends RefCounted
var pos=Vector3.ZERO
var vel=Vector3.ZERO
var pitch=0.
var bank=0.
var heading=0.
var power=0.
var spool=0.
var flap=1
var t
var agl=0.
var speed=0.
var ground=true
var stall=false
var alpha=0.
var touchdown=0.
var landed=false
var result=""
var impact_velocity=Vector3.ZERO
var crashed=false
var assist=false
var ap_enabled=false
var speed_hold=false
var hold_speed=0.
var alt_hold=false
var hold_alt=0.
var ap_alt=1200.
var ap_speed=0.
var ap_course=0.
var fuel=1.0
var engine_fail=false
var windshear=false
var rate=Vector3.ZERO
var rho=1.225
var vr=0.
var wind=Vector3.ZERO
var gust=0.
var temp=15.
var elapsed=0.
var load_g=0.
var guidance=0.
var gear_down=true
var gear=1.
var limit_kmh=0.
var gear_lock=0.

func toggle_gear():
 if ground or result!="":
  gear_lock=1.6
  return
 gear_lock=0.
 gear_down=not gear_down

func toggle_ap(floor_y,course_deg):
 ap_enabled=not ap_enabled
 if ap_enabled:
  assist=false
  speed_hold=false
  alt_hold=false
  ap_course=course_deg
  ap_alt=maxf(pos.y,floor_y+t[7]+650.) if ground or agl<250. else pos.y
  ap_speed=vr*1.65
  if limit_kmh>0.:ap_speed=minf(ap_speed,limit_kmh/3.6*0.85)

func toggle_speed_hold():
 if ground or result!="":
  speed_hold=false
  return
 speed_hold=not speed_hold
 if speed_hold:
  hold_speed=maxf(speed,vr*1.12)
  if limit_kmh>0.:hold_speed=minf(hold_speed,limit_kmh/3.6)

func toggle_alt_hold():
 if ground or result!="":
  alt_hold=false
  return
 alt_hold=not alt_hold
 if alt_hold:
  hold_alt=pos.y

func gear_label():
 if gear_lock>0.:return "KİLİTLİ"
 if gear==1. and gear_down:return "AÇIK"
 if gear==0. and not gear_down:return "KAPALI"
 return "AÇILIYOR" if gear_down else "KAPANIYOR"

func forward():
 return Vector3(sin(heading),0,-cos(heading))
func init(profile,airport,approach):
 t=profile
 limit_kmh=t[10] if t.size()>10 else 0.
 heading=deg_to_rad(airport[6])
 vr=t[6]*exp(airport[7]/19000.)
 pos=Vector3.UP*(airport[7]+t[7])-forward()*(airport[4]*.5-65)
 if approach:
  assist=true
  ground=false
  flap=2
  speed=vr*1.12
  pos-=forward()*(65+vr*60.)
  agl=vr*60*.0524+13
  pos.y+=agl
  vel=forward()*speed-Vector3.UP*speed*.0524
  power=.29
  spool=power
  pitch=.06
func step(dt,control,throttle,brake,field,offset,floor_y):
 if result!="":return
 elapsed+=dt
 gear_lock=maxf(0.,gear_lock-dt)
 gear=move_toward(gear,1. if gear_down else 0.,dt/3.)
 var local=offset.rotated(-deg_to_rad(field[6]))
 var runway=absf(local.x)<field[5]*.5 and absf(local.y)<field[4]*.5
 var strip=absf(local.x)<field[5]*.5+80 and absf(local.y)<field[4]*.5+140
 var level=field[7] if strip else floor_y
 agl=maxf(0,pos.y-level-t[7])
 rho=clampf(1.225*exp(-pos.y/9390.)*288.15/(273.15+temp),.10,1.52)
 vr=t[6]*sqrt(1.225/rho)
 var air_motion=wind+Vector3(sin(elapsed*1.7),.45*sin(elapsed*2.9),cos(elapsed*2.2))*gust
 if windshear and not ground:
  air_motion+=Vector3(sin(elapsed*3.9)*14.,sin(elapsed*2.7)*6.5-2.5,cos(elapsed*4.3)*14.)
 var flow=vel-air_motion
 speed=flow.length()
 var f=forward()
 var side=f.cross(Vector3.UP)
 var q=.5*rho*speed*speed*t[2]
 var path=atan2(flow.y,maxf(1,flow.dot(f)))
 if control.length()>.03 or throttle!=0 or brake:
  assist=false
  ap_enabled=false
 if brake:speed_hold=false
 if absf(control.x)>.03 or brake:alt_hold=false
 if ground:
  speed_hold=false
  alt_hold=false
 if assist and not ground:
  var dist=local.y-field[4]*.5
  var err=dist*.0524+13-(pos.y-field[7]-t[7])
  guidance=clampf(-vr*.058+err*.25,-10.,-1.1)
  if agl<9:guidance=minf(-1.05,-agl*.4)
  var target=vr*1.12
  var need=t[1]*(9.81+(guidance-vel.y)*1.4)/maxf(q,1.)
  var trim=(need-.24-flap*.23)/5.45
  pitch=move_toward(pitch,path+clampf(trim,-.05,.237),dt*.36)
  var req=(q*(t[8]+.018*flap+t[9]*need*need)+t[1]*(9.81*sin(path)+(target-speed)*.7))/t[3]
  power=clampf(req,0,1)
  heading=lerp_angle(heading,deg_to_rad(field[6])-clampf(local.x*.004,-.25,.25),dt)
 elif ap_enabled:
  if ground:
   heading=lerp_angle(heading,deg_to_rad(field[6]),dt*1.5)
   bank=move_toward(bank,0.,dt*2.)
   flap=1
   gear_down=true
   power=1.0
   if speed>vr*.92:pitch=move_toward(pitch,.14,dt*.25)
  else:
   if agl>45.:
    gear_down=false
    flap=0
   var hdg_err=wrapf(deg_to_rad(ap_course)-heading,-PI,PI)
   var target_bank=clampf(-hdg_err*.8,-.42,.42)
   bank=move_toward(bank,target_bank,dt*.55)
   heading+=dt*(-9.81*tan(bank)/maxf(speed,18.))
   var alt_err=ap_alt-pos.y
   var target_vy=clampf(alt_err*.12,-12.,12.)
   var need=t[1]*(9.81+(target_vy-vel.y)*1.1)/maxf(q,1.)
   var trim=(need-.24-flap*.23)/5.45
   pitch=move_toward(pitch,path+clampf(trim,-.14,.24),dt*.5)
   var req=(q*(t[8]+.018*flap+t[9]*need*need)+t[1]*(9.81*sin(path)+(ap_speed-speed)*.55))/t[3]
   power=clampf(req,.08,1.)
 else:
  if speed_hold and not ground:
   if throttle!=0:
    var max_s=limit_kmh/3.6 if limit_kmh>0. else 400.
    hold_speed=clampf(hold_speed+throttle*dt*35.,vr*1.05,max_s)
   var cl_est=clampf(.24+5.45*(pitch-path)+.23*flap,-1.23,1.59+.20*flap)
   var req=(q*(t[8]+.018*flap+t[9]*cl_est*cl_est)+t[1]*(9.81*sin(path)+(hold_speed-speed)*.75))/t[3]
   power=clampf(req,0.,1.)
  else:
   power=clampf(power+throttle*dt*.31,0,1)
  var rot=clampf((speed/vr-.69)*3.,0,1)
  rate=rate.lerp(Vector3(control.x*.33,control.y*.77,control.z*.23),minf(1,dt*5))
  pitch+=rate.x*dt*rot
  if ground:
   pitch=clampf(pitch,0,.21)
   if control.x<=0:pitch=move_toward(pitch,0,dt*.17)
   heading+=(control.z+control.y)*dt*.37*clampf(vel.length()*.17,0,1)/(1+vel.length()*.035)
  else:
   if alt_hold:
    var alt_err=hold_alt-pos.y
    var target_vy=clampf(alt_err*.15,-12.,12.)
    var need=t[1]*(9.81+(target_vy-vel.y)*1.2)/maxf(q,1.)
    var trim=(need-.24-flap*.23)/5.45
    pitch=move_toward(pitch,path+clampf(trim,-.14,.24),dt*.55)
   else:
    pitch=clampf(pitch,-1.18,1.18)
   bank=clampf(bank-rate.y*dt,-1.38,1.38)
   heading+=dt*(rate.z-9.81*tan(bank)/maxf(speed,18))
   if speed<vr*.8 or stall:pitch=move_toward(pitch,path-.08,.33*dt)
 spool=move_toward(spool,power,dt*(.8 if t[5]<10 else .34))
 if not ground or power>.05:
  fuel=maxf(0.,fuel-(0.00018+spool*0.00075)*dt)
 if fuel<=0.:
  power=0.
  spool=move_toward(spool,0.,dt*.6)
  ap_enabled=false
  speed_hold=false
 alpha=clampf(pitch-path,-1.45,1.45)
 stall=absf(alpha)>.29 and not ground
 var cl=clampf(.24+5.45*alpha+.23*flap,-1.23,1.59+.20*flap)
 if stall:cl*=maxf(.22,1.-(absf(alpha)-.29)*3.6)
 # High-speed game profiles use automatic lift trim and a thrust governor.
 var fast=smoothstep(115.,195.,speed) if limit_kmh>0. and not ground else 0.
 if fast>0.:
  var demand=clampf(1.+alpha*speed*.16,-4.,9.)
  cl=lerpf(cl,demand*t[1]*9.81/q,fast)
 var drag=t[8]+t[9]*cl*cl+.018*flap+.65*pow(sin(alpha),2)+.012*gear
 var thrust=spool*t[3]*pow(rho/1.225,.76)*(0.42 if engine_fail else 1.0)
 if fast>0.:
  var target=limit_kmh/3.6
  var clean=(1.-gear)*(1. if flap==0 else .55)
  var boost=spool*(1.5 if limit_kmh<3000. else 2.65)*t[3]
  var cruise=q*t[8]*spool
  thrust=lerpf(thrust,boost+cruise,fast*clean)
  thrust=minf(thrust,q*drag+maxf(0.,target-speed)*t[1]*2.)
 if t[0].contains("Eğitim") or t[0].contains("turboprop"):thrust*=minf(1,vr*1.15/maxf(speed,1.))
 var lift=(side.cross(flow.normalized())).normalized().rotated(f,bank*-1.)
 load_g=q*cl/(t[1]*9.81)
 var accel=((f*cos(pitch)+Vector3.UP*sin(pitch))*thrust+q*(cl*lift-drag*flow.normalized()))/t[1]-Vector3.UP*9.81
 if ground:
  var run=maxf(0,vel.dot(f)+(accel.dot(f)-.18-(4.8 if brake or landed and assist else 0.))*dt)
  vel=f*run
  if accel.y>.1 and not landed and pitch>.032 and speed>vr*.85:
   ground=false
   vel.y=maxf(.25,accel.y*dt)
 else:
  # Track assist counters lateral wind drag and damps ground-relative
  # sideslip. Banked lift and pilot steering still turn the aircraft.
  var crosswind_drag=q*drag*air_motion.dot(side)/(t[1]*maxf(speed,.001))
  accel-=side*(vel.dot(side)*1.54+crosswind_drag)
  vel+=accel*dt
  if limit_kmh>0.:
   vel=air_motion+(vel-air_motion).limit_length(limit_kmh/3.6)
 pos+=vel*dt
 if (pos.y<=level+t[7] and (vel.y<=0 or pos.y<level)) or ground:
  var severe=vel.y< -10. or (vel.length()>45. and (absf(bank)>.55 or pitch<-.24 or pitch>.52 or pos.y<level))
  if not ground and (severe or (not runway and vel.length()>35.) or (gear<1. and vel.length()>55.)):
   crashed=true
   impact_velocity=vel
   result="Yere çarpma"
   vel=Vector3.ZERO
   power=0.
   spool=0.
  elif not ground and gear<1.:result="İniş takımı kilitlenmeden temas"
  elif not runway:result="Pist dışı temas"
  elif not ground:
   touchdown=-vel.y
   if touchdown>5.2 or absf(bank)>.19 or pitch<-.08 or pitch>.27:result="Sert iniş"
   else:
    landed=true
    power=0
    bank=0
  ground=true
  pos.y=level+t[7]
  vel.y=0
  if landed and vel.length()<.8 and result=="":result="İniş tamamlandı  •  %.2f m/s"%touchdown
