extends SceneTree

func _init():
 var field=["TEST","Test",0.,0.,4000.,60.,0.,0.]
 var fleet=preload("res://Fleet.gd")
 for i in fleet.TYPES.size():
  var t=fleet.TYPES[i]
  var d=preload("res://Dynamics.gd").new()
  d.init(t,field,false)
  d.toggle_gear()
  assert(d.gear_down)
  d.ground=false
  d.pos=Vector3.UP*3200.
  d.vel=d.forward()*maxf(1.5*d.vr,125. if d.limit_kmh else 0.)
  d.flap=0
  d.power=1.
  d.spool=1.
  d.toggle_gear()
  var craft=fleet.new()
  craft.create(i,"1165b4")
  assert(craft.rig.mount.get_child_count()>0)
  for j in 181:d.step(1./60.,Vector3.ZERO,0.,false,field,Vector2.ZERO,0.)
  craft.rig.apply(d.gear)
  assert(d.gear==0. and not craft.rig.mount.visible)
  if d.limit_kmh:
   for j in 7200:
    d.step(1./60.,Vector3.ZERO,0.,false,field,Vector2.ZERO,0.)
    if roundi(d.speed*3.6)==d.limit_kmh:break
   print(t[0]," km/h ",d.speed*3.6," time ",d.elapsed," altitude ",d.pos.y)
   assert(roundi(d.speed*3.6)==d.limit_kmh)
  d.toggle_gear()
  for j in 181:d.step(1./60.,Vector3.ZERO,0.,false,field,Vector2.ZERO,0.)
  craft.rig.apply(d.gear)
  assert(d.gear==1. and craft.rig.mount.visible)
  craft.free()
 print("Gear checks passed")
 quit()
