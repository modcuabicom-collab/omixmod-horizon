extends RefCounted

# One batch per nearby DEM cell, parented to its tile for origin shifts.
var dirty=true
var last_eye=Vector3.INF
var patches={}
var queue=[]
var radius=1650.0
var spacing=19.0
var pine:ArrayMesh
var noise=FastNoiseLite.new()

func configure(quality):
 radius=[1050.,1650.,2200.][quality]
 spacing=[26.,19.,16.][quality]
 noise.seed=473
 noise.frequency=.19
 noise.fractal_octaves=3

func density(x,y):
 return smoothstep(-.39,.24,noise.get_noise_2d(x,y))

func tree_mesh():
 var st=SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 # radius, base, tip and relative brightness for each tier
 for tier in [Vector4(.32,-.8,5.,.0),Vector4(3.3,2.,9.,.65),Vector4(2.7,5.,11.5,.84),Vector4(1.9,8.,14.,1.)]:
  for i in 6:
   var a=Vector3.RIGHT.rotated(Vector3.UP,i*TAU/6)*tier.x+Vector3.UP*tier.y
   var b=Vector3.RIGHT.rotated(Vector3.UP,(i+1)*TAU/6)*tier.x+Vector3.UP*tier.y
   var tip=Vector3.UP*tier.z
   st.set_normal((b-a).cross(tip-a).normalized())
   st.set_color(Color(.29,.16,.075) if tier.w==0 else Color(.085,.235,.115)*tier.w)
   for pt in [a,tip,b]:st.add_vertex(pt)
 var mat=ShaderMaterial.new()
 mat.shader=preload("res://Pine.gdshader")
 mat.set_shader_parameter("radius",radius)
 st.set_material(mat)
 return st.commit()

func tick(tiles,eye,n):
 if dirty or last_eye.distance_squared_to(eye)>10000:
  dirty=false
  last_eye=eye
  refresh(tiles,eye,n)
 for i in mini(queue.size(),4):
  var job=queue.pop_back()
  var key=job[1]
  var tile=tiles.get(job[2])
  if tile!=null:patches[key]=plant(tile,key.z,n)

func refresh(tiles,eye,n):
 queue.clear()
 var keep={}
 for t in tiles:
  var tile=tiles[t]
  var v=tile[2]
  var local=eye-tile[1].position
  var cell=(v[n*(n+2)]-v[0])/n
  var x=(local.x-v[0].x)/cell.x
  var y=(local.z-v[0].z)/cell.z
  var rx=radius/absf(cell.x)+2.
  var ry=radius/absf(cell.z)+2.
  for j in range(maxi(0,floori(y-ry)),mini(n,ceili(y+ry))):
   for i in range(maxi(0,floori(x-rx)),mini(n,ceili(x+rx))):
    var k=j*(n+1)+i
    var mid=(v[k]+v[k+n+2])*.5
    var dist=mid.distance_squared_to(local)
    if dist>pow(radius+350,2):continue
    var key=Vector3i(t.x,t.y,k)
    keep[key]=true
    if not patches.has(key):queue.append([dist,key,t])
 for key in patches.keys():
  if not keep.has(key):
   if is_instance_valid(patches[key]):patches[key].queue_free()
   patches.erase(key)
 queue.sort_custom(func(a,b):return a[0]>b[0])

func plant(tile,k,n):
 var v=tile[2]
 var uv=tile[3]
 var rng=RandomNumberGenerator.new()
 rng.seed=hash([v[k].y,uv[k].y,k])
 var transforms=[]
 # Same diagonal and barycentric interpolation as the visible terrain.
 for tri in [[k,k+1,k+n+1],[k+n+2,k+n+1,k+1]]:
  var a=tri[0]
  var b=tri[1]
  var c=tri[2]
  var ab=v[b]-v[a]
  var ac=v[c]-v[a]
  var normal=ab.cross(ac)
  var area=absf(normal.y)*.5
  var slope=Vector2(normal.x,normal.z).length()/maxf(.001,absf(normal.y))
  var weight=smoothstep(.035,.14,slope)*(1.-smoothstep(.65,1.05,slope))
  if weight<=0 or maxf(v[a].y,maxf(v[b].y,v[c].y))<=90:continue
  for i in roundi(area*weight/(spacing*spacing)):
   var u=rng.randf()
   var w=rng.randf()
   if u+w>1:
    u=1.-u
    w=1.-w
   var p=v[a]+ab*u+ac*w
   var mask=uv[a]*(1.-u-w)+uv[b]*u+uv[c]*w
   var chance=mask.y*smoothstep(90.,350.,p.y)*(1.-smoothstep(1750.,2350.,p.y))
   if mask.x<.98 or rng.randf()>=chance:continue
   var height=rng.randf_range(.65,1.45)
   var width=height*rng.randf_range(.8,1.25)
   var basis=Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(width,height,width))
   transforms.append(Transform3D(basis,p-v[k]))
 if transforms.is_empty():return null
 if not pine:pine=tree_mesh()
 var mm=MultiMesh.new()
 mm.transform_format=MultiMesh.TRANSFORM_3D
 mm.mesh=pine
 mm.instance_count=transforms.size()
 for i in transforms.size():mm.set_instance_transform(i,transforms[i])
 var node=MultiMeshInstance3D.new()
 node.multimesh=mm
 node.position=v[k]
 node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 tile[1].add_child(node)
 return node

