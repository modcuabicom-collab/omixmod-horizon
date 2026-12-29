extends RefCounted
# Z14 buildings and streets, Z10 overview and elevation. A negative zoom
# denotes a Terrarium elevation tile on the same grid.
var keys={}
var unsupported=false

func add_square(cell,radius,z):
 var n=1<<absi(z)
 for y in range(cell.y-radius,cell.y+radius+1):
  if y<0 or y>=n:continue
  for x in range(cell.x-radius,cell.x+radius+1):
   keys[Vector3i(posmod(x,n),y,z)]=true

func build(a,b,radius):
 keys.clear()
 unsupported=false
 var route=preload("res://RouteMap.gd").new()
 route.setup([a,b])
 route.fit(Vector2(a[3],a[2]))
 for k in route.visible_tiles():keys[k]=true
 # The aircraft starts near the runway threshold, not at its midpoint.
 var angle=deg_to_rad(a[6])
 var start_pos=Vector2(a[3],a[2])+Vector2(-sin(angle)/cos(deg_to_rad(a[2])),-cos(angle))*(a[4]*.5-65.)/111195.
 var start_tile=route.mercator(start_pos)
 add_square(Vector2i((start_tile*16384).floor()),radius,14)
 add_square(Vector2i((start_tile*1024).floor()),1,10)
 add_square(Vector2i((start_tile*1024).floor()),1,-10)
 add_square(Vector2i((start_tile*128).floor()),1,-7)
 var previous=Vector2i(-99999,-99999)
 var coarse=previous
 # Work in unwrapped coordinates across the date line. Include both ends
 # of each great-circle segment, sampling at most half a tile apart.
 for i in range(1,route.plan.size()):
  var start=route.plan[i-1]*16384.
  var end=route.plan[i]*16384.
  if minf(start.y,end.y)<27. or maxf(start.y,end.y)>16357.:unsupported=true
  var count=maxi(1,ceili(start.distance_to(end)*2.))
  for j in count+1:
   var p=Vector2i(start.lerp(end,float(j)/count).floor())
   if p==previous:continue
   var parent=Vector2i(floori(p.x/16.),floori(p.y/16.))
   if parent!=coarse:
    add_square(parent,1,-10)
    add_square(Vector2i(parent.x>>3,parent.y>>3),1,-7)
    add_square(parent,1,10)
    coarse=parent
   if previous.x!=-99999 and p.x!=previous.x and p.y!=previous.y:
    # Include corner crossings so neither side of a diagonal is skipped.
    add_square(Vector2i(previous.x,p.y),radius,14)
    add_square(Vector2i(p.x,previous.y),radius,14)
   add_square(p,radius,14)
   previous=p
 return keys.keys()

static func name_for(k):
 return ("dem_%d_%d_%d"%[-k.z,k.x,k.y]) if k.z<0 else "%d_%d_%d"%[k.z,k.x,k.y]

static func bundled(k):
 if k.z==-7:return FileAccess.file_exists("res://dem/far/%d_%d.bin"%[k.x,k.y])
 var path="res://dem/%d_%d.bin"%[k.x,k.y] if k.z<0 else "res://vector/"+name_for(k)+".bin"
 return FileAccess.file_exists(path)
