extends SceneTree

func _init():
 var plan=preload("res://Corridor.gd").new()
 var route=preload("res://RouteMap.gd").new()
 var a=["UTTT","Tashkent",41.2579,69.2812,4000,60,84.]
 var b=["LTAF","Adana",36.9822,35.2804,2750,45,53.]
 var keys=plan.build(a,b,2)
 assert(keys.size()>3000)
 route.setup([a,b])
 for point in route.plan:
  for level in [14,10,-10]:
   var cell=Vector2i((point*(1<<absi(level))).floor())
   var radius=2 if level==14 else 1
   for x in range(-radius,radius+1):
    for y in range(-radius,radius+1):
     assert(plan.keys.has(Vector3i(cell.x+x,cell.y+y,level)))
 a[2]=0.
 a[3]=179.96
 b[2]=0.
 b[3]=-179.96
 keys=plan.build(a,b,2)
 assert(keys.size()<200)
 for x in [16383,0]:
  assert(plan.keys.has(Vector3i(x,8192,14)))
 print("Corridor checks passed")
 quit()
