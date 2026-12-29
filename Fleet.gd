extends Node3D
# mass kg, S m², peak N, span, length, rotation m/s, body clearance, drag, efficiency factor
const TYPES=[
 ["737-800",63000.,124.6,238000.,35.8,39.5,72.,3.28,.023,.043],
 ["Toros  •  Eğitim",1080.,16.2,3200.,11.,8.3,29.,1.27,.031,.057],
 ["Akdeniz  •  Çift turboprop",6900.,36.,26500.,17.7,15.,46.,1.95,.029,.052],
 ["Poyraz  •  İş jeti",8800.,31.,34000.,16.,16.7,53.,1.7,.021,.046],
 ["Şimşek  •  Delta",12700.,42.,106000.,11.,16.,66.,1.62,.024,.085],
 ["Airbus A320",62000.,122.6,236000.,34.1,37.57,72.,3.3,.023,.043],
 ["Boeing 737 MAX 8",66000.,127.,260000.,35.9,39.52,73.,3.2,.022,.042],
 ["Boeing 777-300ER",262000.,436.8,1026000.,64.8,73.86,78.,5.8,.022,.042],
 ["F-16 Falcon",12000.,27.9,129000.,10.84,15.06,72.,1.75,.021,.068,2000.],
 ["F-22 Raptor",25000.,78.,312000.,13.25,18.9,68.,2.16,.022,.058,5000.]]
const MIN_RUNWAY=[1800,650,1100,1350,1350,1800,1900,2600,1100,1200]
# Original GLB axes and origins differ. Align the nose with -Z and wheels with the runway.
const AIRLINERS={
 5:["res://Airliners/A320.glb",PI,Vector3(0,.0113,.0658),37.5644],
 6:["res://Airliners/Max8.glb",PI*.5,Vector3(293.9745,36.0764,-139.8183),150.451],
 7:["res://Airliners/B777.glb",PI,Vector3(0,.0345,-.017),23.9995],
 8:["res://Fighters/F16.glb",PI,Vector3(-1069,-5493.994,2937.615),56711.059],
 9:["res://Fighters/F22.glb",-PI*.5,Vector3(13.8162,-.0151,-11.5644),19.979]
}
var props=[]
var paints=[]
var gear=[]
var rig=preload("res://GearRig.gd").new()
func material(c,metal=.28,rough=.31):
 var m=StandardMaterial3D.new()
 m.albedo_color=Color(c)
 m.metallic=metal
 m.roughness=rough
 if rough<.4 and metal<.6:
  m.clearcoat_enabled=true
  m.clearcoat=.46
  m.clearcoat_roughness=.17
 return m
func piece(mesh,pos,sz,mat,parent=self):
 var n=MeshInstance3D.new()
 n.mesh=mesh
 n.material_override=mat
 n.position=pos
 n.scale=sz
 parent.add_child(n)
 return n
func ball(pos,sz,m):
 return piece(SphereMesh.new(),pos,sz,m)
func block(pos,sz,m,parent=self):
 return piece(BoxMesh.new(),pos,sz,m,parent)
func wing(side,root,tip,chord,end_chord,back,y,mat):
 var st=SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var v=[]
 for sec in [[root,0.,0.,chord],[tip,tip*.055,back,end_chord]]:
  for p in [[-.45,0.],[-.24,.07],[.55,0.],[-.24,-.045]]:
   v.append(Vector3(sec[0]*side,y+sec[1]+p[1]*sec[3],sec[2]+p[0]*sec[3]))
 for f in [[0,1,5,4],[1,2,6,5],[2,3,7,6],[3,0,4,7],[4,5,6,7],[3,2,1,0]]:
  for i in [0,1,2,0,2,3]:st.add_vertex(v[f[i]])
 st.generate_normals()
 mat.cull_mode=BaseMaterial3D.CULL_DISABLED
 piece(st.commit(),Vector3.ZERO,Vector3.ONE,mat)
func create(id,paint):
 create_visual(id,paint)
 rig.setup(self,id,TYPES[id][7])

func create_visual(id,paint):
 var color=material(paint,.38,.23)
 if AIRLINERS.has(id):
  var info=AIRLINERS[id]
  var model=load(info[0]).instantiate()
  var mount=Node3D.new()
  add_child(mount)
  mount.add_child(model)
  mount.rotation.y=info[1]
  mount.scale=Vector3.ONE*(TYPES[id][5]/info[3])
  mount.position=Vector3.DOWN*TYPES[id][7]-mount.basis*info[2]
  if id in [6,7]:
   for part in model.find_children("*","MeshInstance3D",true,false):
    var local=part.transform
    var parent=part.get_parent()
    while parent!=self:
     local=parent.transform*local
     parent=parent.get_parent()
    var bounds=local*part.get_aabb()
    if bounds.size.z<TYPES[id][5]*.55:continue
    var body=ShaderMaterial.new()
    body.shader=preload("res://Airliners/Cabin.gdshader")
    body.set_shader_parameter("to_body",local)
    body.set_shader_parameter("wide",id==7)
    body.set_shader_parameter("stripe",Color(paint))
    part.material_override=body
  if id==6:
   var enamel=material("d3dae2",.24,.35)
   var rubber=material("232a31",.04,.8)
   var alloy=material("677583",.64,.42)
   var windows=material("193247",.12,.21)
   for mesh in model.find_children("*","MeshInstance3D",true,false):
    for surface in mesh.mesh.get_surface_count():
     var mat=mesh.get_active_material(surface)
     if not mat:continue
     match mat.resource_name:
      "LeftTail1Mtl","RightTail1Mtl","Engine1Mtl","Winglets1Mtl":mesh.set_surface_override_material(surface,color)
      "FrontBodyPart1Mtl":mesh.set_surface_override_material(surface,windows)
      "Trims1Mtl","Blades1Mtl":mesh.set_surface_override_material(surface,rubber)
      "Gear1Mtl","Gear2Mtl":mesh.set_surface_override_material(surface,alloy)
      _:
       if mat is StandardMaterial3D and mat.albedo_color==Color.WHITE:mesh.set_surface_override_material(surface,enamel)
  return
 var white=material("e3eaf0")
 var glass=material("163048",.035,.105)
 var tire=material("18212c",0.,.87)
 var metal=material("687683",.78,.28)
 if id==0:
  var jet=preload("res://Jet.glb").instantiate()
  add_child(jet)
  var coated={}
  for n in jet.find_children("*","MeshInstance3D",true,false):
   for j in n.mesh.get_surface_count():
    var m=n.mesh.surface_get_material(j)
    if m and ("Deep_ocean" in m.resource_name or "Teal_accent" in m.resource_name):n.set_surface_override_material(j,color)
    elif m is StandardMaterial3D and ("Painted_fuselage" in m.resource_name or "Porcelain" in m.resource_name or "Wing_panelled" in m.resource_name):
     if not coated.has(m):
      var coat=m.duplicate()
      coat.clearcoat_enabled=true
      coat.clearcoat=.42
      coat.clearcoat_roughness=.21
      coated[m]=coat
     n.set_surface_override_material(j,coated[m])
  return
 var t=TYPES[id]
 var l=t[5]
 var s=t[4]*.5
 var r=[0,.66,1.,1.04,.91][id]
 var h=[0,.52,-.32,-.47,-.24][id]
 var sweep=[0,.18,.65,1.92,3.7][id]
 var chord=[0,1.7,2.8,3.1,8.1][id]
 ball(Vector3.ZERO,Vector3(r,r,l),white if id!=4 else metal)
 ball(Vector3(0,.04,-.02*l),Vector3(r*1.018,r*.43,l*.97),color)
 ball(Vector3(0,r*.67,-l*.23),Vector3(.84*r,.65*r,l*.225),glass)
 for side in [-1,1]:
  wing(side,.12,s,chord,chord*(.1 if id==4 else .49),sweep,h,white if id!=4 else color)
  if id!=4:
   var old=get_child_count()
   wing(side,.06,.39*s,l*.145,l*.065,l*.066,.32*r,color)
   get_child(old).position.z=.36*l
  if id in [2,3]:
   for j in 6:
    ball(Vector3(side*r*sqrt(1.-pow((j-3)*.089,2))*.95,.24*r,(j-3)*.044*l),Vector3(.11,.31,.28),glass)
  if id==1:
   block(Vector3(side*1.7,-.14,0),Vector3(.067,3.05,.09),metal).rotation.z=-side*1.15
  if id>1:
   var p=Vector3(side*[0,0,3.2,1.38,.71][id],h+.26,[0,0,-.63,3.52,3.6][id])
   ball(p,Vector3(.53,.53,3.65),metal)
   ball(p+Vector3(0,0,-1.32),Vector3(.43,.43,.38),tire)
   if id==2:prop(p+Vector3(0,0,-1.88),1.48,tire)
  var lamp=material("ef2020" if side<0 else "15ff99")
  lamp.emission_enabled=true
  lamp.emission=lamp.albedo_color
  ball(Vector3(side*s,h+s*.055,sweep),Vector3(.09,.09,.12),lamp)
  if id==4 or side==1:
   var fin=block(Vector3(side*.62 if id==4 else 0,1.05*r,l*.38),Vector3(.15,r*2.65,l*.127),color)
   fin.rotation.x=.42
   if id==4:fin.rotation.z=-side*.32
 if id==1:prop(Vector3(0,0,-l*.5),1.,tire)
 for side in [-1,0,1]:
  var p=Vector3(side*r*1.45,-t[7]+.23,.085*l if side else -.27*l)
  gear.append(block(p+Vector3.UP*t[7]*.36,Vector3(.09,t[7]*.8,.09),metal))
  var wheel=piece(CylinderMesh.new(),p,Vector3(.46,.17,.46),tire)
  wheel.rotation.z=PI*.5
  gear.append(wheel)
func prop(p,size,m):
 var hub=Node3D.new()
 add_child(hub)
 hub.position=p
 props.append(hub)
 for i in 3:
  var a=i*TAU/3.
  block(Vector3(-sin(a),cos(a),0)*size*.5,Vector3(.12,size,.054),m,hub).rotation.z=a
func spin(dt,throttle):
 for p in props:p.rotation.z+=dt*(6+throttle*93)
