extends RefCounted
var verts=PackedVector3Array()
var colors=PackedColorArray()
var indices=PackedInt32Array()
var buildings=0
var roads=0
var scale_m
var heights:PackedFloat32Array
var start_uv:Vector2
var step_uv:Vector2
const N=96

# Copy references to immutable elevation samples before leaving the main thread.
# Each Z14 street tile lies inside one Z10 DEM tile (or one ion Z9 tile
# per sample for the geographic grid).
var geographic={}
var base_ll
var step_ll
func setup(map,corner,opposite):
 base_ll=corner
 step_ll=opposite-corner
 scale_m=Vector2(step_ll.x*111195*cos(deg_to_rad(corner.y)),-step_ll.y*111195)
 var mid=map.tile_coord((corner+opposite)*.5)
 var tile=Vector2i(mid.floor())
 if not map.tiles.has(tile):return false
 heights=map.tiles[tile][0]
 start_uv=(map.tile_coord(corner)-Vector2(tile))*N
 step_uv=(map.tile_coord(opposite)-Vector2(tile))*N-start_uv
 if not map.ion.is_empty():
  for key in map.tiles:geographic[key]=map.tiles[key][0]
 return true

func world(q,alt):
 return Vector3(q.x*scale_m.x,alt,q.y*scale_m.y)
func elevation(q):
 var v=start_uv+q*step_uv
 var samples=heights
 if not geographic.is_empty():
  var geo=base_ll+q*step_ll
  var cell=(geo+Vector2(180,90))/(180./512.)
  var key=Vector2i(cell.floor())
  if geographic.has(key):
   samples=geographic[key]
   v=(cell-cell.floor())*N
 v=v.clamp(Vector2.ZERO,Vector2.ONE*(N-.0001))
 var k=int(v.y)*(N+1)+int(v.x)
 var f=v-v.floor()
 return maxf(0.,lerpf(lerpf(samples[k],samples[k+1],f.x),lerpf(samples[k+N+1],samples[k+N+2],f.x),f.y))

func quad(a,b,c,d,tint):
 var n=verts.size()
 verts.append_array(PackedVector3Array([a,b,c,d]))
 var linear=tint.srgb_to_linear()
 for j in 4:colors.append(linear)
 indices.append_array(PackedInt32Array([n,n+1,n+2,n,n+2,n+3]))
func segment(a,b,width,bridge):
 var length=((b-a)*scale_m).length()
 if length<.3:return
 var across=((b-a)*scale_m).normalized().orthogonal()*width*.5
 var v=Vector3(across.x,0,across.y)
 var count=clampi(ceili(length/54.),1,80)
 var lift=4. if bridge else .72
 var start=world(a,elevation(a)+lift)
 for j in count:
  var q=a.lerp(b,float(j+1)/count)
  var finish=world(q,elevation(q)+lift)
  var mid=(q+a.lerp(b,float(j)/count))*.5
  if Rect2(0,0,1,1).has_point(mid):
   quad(start-v,start+v,finish+v,finish-v,Color("485360") if width>6 else Color("747c80"))
   if width>=9:
    var stripe=v*.037
    var u=Vector3.UP*.085
    quad(start-stripe+u,start+stripe+u,finish+stripe+u,finish-stripe+u,Color("eac780"))
   roads+=1
  start=finish
func building(poly,h,base):
 var center=Vector2.ZERO
 for q in poly:center+=q
 center/=poly.size()
 if not Rect2(0,0,1,1).has_point(center):return
 var idx=Geometry2D.triangulate_polygon(poly)
 if idx.is_empty():return
 var y=elevation(center)
 var low=y+base if base>0 else y-3.
 var roof=Color("c78462") if int(center.x*810)%4==0 else Color("acb4bf")
 var walls=Color("e4d9c6") if h<18 else Color("7b98ac")
 roof=roof.srgb_to_linear()
 walls=walls.srgb_to_linear()
 var n=verts.size()
 for q in poly:
  verts.append(world(q,y+h))
  colors.append(roof)
 for i in idx:indices.append(n+i)
 # Adjacent facades share the same pair of vertices. The shader computes
 # flat face normals from derivatives, so edges stay crisp.
 var first=verts.size()
 for q in poly:
  verts.append(world(q,low))
  verts.append(world(q,y+h))
  colors.append(walls)
  colors.append(walls)
 var a=verts.size()-2
 for b in range(first,verts.size(),2):
  indices.append_array(PackedInt32Array([a,b,b+1,a,b+1,a+1]))
  a=b
 buildings+=1

func build(paths):
 for item in paths:
  var line=item[1]
  if item[0]=="building":building(line,item[2],item[3])
  else:
   for i in range(1,line.size()):segment(line[i-1],line[i],item[2],item[3])
 var arrays=[]
 if not verts.is_empty():
  arrays.resize(Mesh.ARRAY_MAX)
  arrays[Mesh.ARRAY_VERTEX]=verts
  arrays[Mesh.ARRAY_COLOR]=colors
  arrays[Mesh.ARRAY_INDEX]=indices
 return [arrays,buildings,roads,verts.size()*28+indices.size()*4]