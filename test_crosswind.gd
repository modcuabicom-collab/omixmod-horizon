extends SceneTree

func _init():
 var field=["UTTT","Tashkent",41.26,69.28,4000.,60.,84.,435.]
 var failed=false
 for wind in [Vector3.ZERO,Vector3(5,0,10),Vector3(-5,0,-10)]:
  var d=preload("res://Dynamics.gd").new()
  d.init(preload("res://Fleet.gd").TYPES[0],field,false)
  d.wind=wind
  d.gust=0. if wind==Vector3.ZERO else 4.
  var right=d.forward().cross(Vector3.UP)
  var airborne=0.
  var peak=0.
  var early=0.
  for i in 7200:
   var rotate=1. if d.speed>d.vr and d.pitch<.138 else 0.
   d.step(1./60.,Vector3(rotate,0,0),1.,false,field,Vector2(d.pos.x,d.pos.z),field[7])
   if not d.ground:airborne+=1./60.
   peak=maxf(peak,absf(d.pos.dot(right)))
   if airborne<3.:early=peak
   if airborne>=30. or d.result!="":break
  print("Wind ",wind," lateral m at 3 s / peak 30 s: ",early," / ",peak," ",d.result)
  if airborne<30. or peak>.1 or d.result!="":failed=true
  var hdg=d.heading
  for i in 30:
   d.step(1./60.,Vector3(0,1,0),0.,false,field,Vector2(d.pos.x,d.pos.z),field[7])
  if d.heading<=hdg or d.vel.dot(right)<=0.:failed=true
 quit(1 if failed else 0)
