extends RefCounted

# Normalized Web Mercator coordinates share the OpenFreeMap tile grid.
const WORLD=40030173.
var center=Vector2(.5,.5)
var width=.001
var mini_km=19.
var plan=PackedVector2Array()
var target=Vector2.ZERO
var labels=[]
var viewport=Vector2(870,476)

func mercator(ll):
 return Vector2((ll.x+180.)/360.,(1.-asinh(tan(deg_to_rad(clampf(ll.y,-85.051128,85.051128))))/PI)*.5)

func sphere(ll):
 var lon=deg_to_rad(ll.x)
 var lat=deg_to_rad(ll.y)
 return Vector3(cos(lat)*cos(lon),sin(lat),cos(lat)*sin(lon))

func arc(origin,destination):
 var a=sphere(origin)
 var b=sphere(destination)
 var angle=a.angle_to(b)
 var axis=a.cross(b).normalized()
 if axis.length_squared()<.5:axis=a.cross(Vector3.UP).normalized()
 var steps=clampi(ceili(angle*180./PI*2.),1,360)
 var result=PackedVector2Array([mercator(origin)])
 for i in range(1,steps+1):
  var p=a.rotated(axis,angle*i/steps)
  var ll=Vector2(rad_to_deg(atan2(p.z,p.x)),rad_to_deg(asin(clampf(p.y,-1.,1.))))
  var q=mercator(destination if i==steps else ll)
  q.x+=roundf(result[-1].x-q.x)
  result.append(q)
 return result

func setup(fields):
 if fields.is_empty():return
 var a=fields[0]
 var b=fields[-1]
 target=Vector2(b[3],b[2])
 plan=arc(Vector2(a[3],a[2]),target)
 for field in fields:labels.append(field[1].replace(" International Airport","").replace(" Airport","").replace("Istanbul","İstanbul"))

func fit(ll):
 var box=Rect2(mercator(ll),Vector2.ZERO)
 if not plan.is_empty():
  var offset=roundf(box.position.x-plan[0].x)
  for pt in plan:box=box.expand(pt+Vector2(offset,0))
 center=box.get_center()
 width=clampf(maxf(box.size.x*1.42,box.size.y*viewport.x/viewport.y*1.48),.00035,1.05)

func follow(ll):
 center=mercator(ll)
 width=mini_km*1000./(WORLD*cos(deg_to_rad(ll.y)))

func zoom_at(cursor,factor):
 var next=clampf(width*factor,.00005,1.05)
 center+=(cursor-viewport*.5)/viewport.x*(width-next)
 width=next
 clamp_center()

func pan(delta):
 center-=delta*(width/viewport.x)
 clamp_center()

func clamp_center():
 center.x=wrapf(center.x,0.,1.)
 center.y=clampf(center.y,0.,1.)

func scale_km():
 return width*WORLD/cosh(PI*(1.-2.*center.y))*.001

func at(q):
 var diff=q-center
 diff.x=wrapf(diff.x,-.5,.5)
 return viewport*.5+diff*(viewport.x/width)

func ll_at(pixel):
 var q=center+(pixel-viewport*.5)*(width/viewport.x)
 var lon=wrapf(q.x*360.-180.,-180.,180.)
 var lat=clampf(rad_to_deg(atan(sinh(PI*(1.-2.*clampf(q.y,0.,1.))))),-85.,85.)
 return Vector2(lon,lat)

func path(coords):
 var points=PackedVector2Array()
 if coords.is_empty():return points
 var shift=roundf(center.x-coords[coords.size()/2].x)
 for p in coords:points.append(viewport*.5+(p+Vector2(shift,0)-center)*(viewport.x/width))
 return points

func level():
 return clampi(floori(log(3.1/width)/log(2.)),0,10)

func visible_tiles():
 var z=level()
 var n=1<<z
 var extent=viewport*(width*.5*n/viewport.x)
 var mid=center*n
 var keys=[]
 for y in range(maxi(0,floori(mid.y-extent.y)),mini(n,ceili(mid.y+extent.y))):
  for x in range(floori(mid.x-extent.x),ceili(mid.x+extent.x)):
   var k=Vector3i(posmod(x,n),y,z)
   if k not in keys:keys.append(k)
 return keys