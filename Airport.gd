extends Node3D
var shapes=[]
func box(x,y,z,w,h,d,c):
 shapes.append([Transform3D(Basis.IDENTITY.scaled(Vector3(w,h,d)),Vector3(x,y,z)),Color(c)])
func build(a):
 rotation.y=-deg_to_rad(a[6])
 var l=a[4]
 var w=maxf(16,a[5])
 box(0,-.52,0,w+86,.7,l+140,"788253")
 box(0,-.19,0,w,.38,l,"343943")
 box(w+48,-.22,0,20,.4,l*.9,"555860")
 box(w+145,-.24,0,200,.42,550,"71777b")
 for j in range(-2,3):
  box(w*.75+24,-.24,j*l*.21,w*.5+56,.44,20,"4d5459")
  box(w*.75+24,.02,j*l*.21,w*.5+47,.025,.25,"edbf58")
  box(w+202,9,j*86,70,18,65,"afbbc3")
  box(w+166,7,j*86,2,14,56,"485669")
  box(w+202,18,j*86,72,1.2,67,"ece7db")
 box(w+110,16,284,9,32,9,"c9c1b1")
 box(w+110,34,284,17,6,17,"22415b")
 box(w+110,38,284,19,2,19,"eeeae0")
 for i in range(65,int(l)-60,52):box(0,.022,i-l*.5,.9,.042,28,"f5f3e5")
 for side in [-1,1]:
  box(side*(w*.5-1),.02,0,.5,.04,l,"ffffff")
  for j in range(0,int(l),40):box(side*(w*.5+1),.2,j-l*.5,.6,.4,.6,"fff7d0")
  for i in 12:box((i-5.5)*w/14,.026,side*(l*.5-25),w/22,.05,32,"fcf8f1")
  for s in [-1,1]:box(w*.26*s,.028,side*(l*.5-minf(310,l*.24)),w*.125,.054,44,"fffdf2")
 var mm=MultiMesh.new()
 mm.transform_format=MultiMesh.TRANSFORM_3D
 mm.use_colors=true
 mm.use_custom_data=true
 mm.mesh=BoxMesh.new()
 mm.instance_count=shapes.size()
 for i in shapes.size():
  mm.set_instance_transform(i,shapes[i][0])
  var tint=shapes[i][1]
  mm.set_instance_color(i,tint.srgb_to_linear())
  var finish=Color(.88,0,.28,0)
  match tint.to_html(false):
   "22415b":finish=Color(.10,.03,.55,0)
   "4d5459","485669":finish=Color(.34,.79,.51,0)
   "fff7d0":finish=Color(.19,.02,.48,1.)
   "ffffff","fcf8f1","fffdf2","edbf58":finish=Color(.52,0,.37,0)
   "afbbc3","ece7db","c9c1b1":finish=Color(.64,.12,.42,0)
  mm.set_instance_custom_data(i,finish)
 var mat=ShaderMaterial.new()
 mat.shader=preload("res://Airport.gdshader")
 mm.mesh.material=mat
 var node=MultiMeshInstance3D.new()
 node.multimesh=mm
 add_child(node)
 runway_lights(l,w)

func runway_lights(length_m,width_m):
 var lamps=[]
 var end=length_m*.5
 for i in range(0,int(length_m),15):
  var z=i-end
  var tint=Color("ff4832") if absf(z)>end-280. else Color("fff6d8")
  lamps.append([Vector3(0,.12,z),tint])
  if i%45==0:
   for s in [-1,1]:
    lamps.append([Vector3(s*(width_m*.5+1.),.49,z),Color("fff2cc")])
    if absf(z)<end*.9:lamps.append([Vector3(width_m+48+s*10,.38,z),Color("448aff")])
 for s in [-1,1]:
  for j in 17:
   lamps.append([Vector3((j-8)*width_m/16.,.37,s*(end-2.)),Color("26ff89")])
  for j in range(1,11):
   for x in [-2.,0.,2.]:
    lamps.append([Vector3(x,.52,s*(end+j*30.)),Color("fff2d1")])
  for j in 13:
   lamps.append([Vector3((j-6)*2.4,.52,s*(end+300.)),Color("fff2d1")])
 var mm=MultiMesh.new()
 mm.transform_format=MultiMesh.TRANSFORM_3D
 mm.use_colors=true
 var quad=QuadMesh.new()
 var mat=ShaderMaterial.new()
 mat.shader=preload("res://RunwayLamp.gdshader")
 quad.material=mat
 mm.mesh=quad
 mm.instance_count=lamps.size()
 for i in lamps.size():
  mm.set_instance_transform(i,Transform3D(Basis.IDENTITY,lamps[i][0]))
  mm.set_instance_color(i,lamps[i][1].srgb_to_linear())
 var lights=MultiMeshInstance3D.new()
 lights.multimesh=mm
 lights.extra_cull_margin=40.
 lights.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(lights)
