extends RefCounted

var mount=Node3D.new()
var travel=0.
var previous=1.

func setup(craft,id,height):
 mount.name="LandingGear"
 craft.add_child(mount)
 travel=height*.67
 if id in [1,2,3,4]:
  for part in craft.gear:part.reparent(mount,false)
  return
 for part in craft.find_children("*","MeshInstance3D",true,false):
  var local=part.transform
  var parent=part.get_parent()
  while parent!=craft:
   local=parent.transform*local
   parent=parent.get_parent()
  var box=local*part.get_aabb()
  var p=box.get_center()
  var whole=false
  match id:
   0:whole=part.name.begins_with("Main_") or part.name.begins_with("Nose_") or part.name.begins_with("Gear_door")
   5:whole=box.size.z<3.1 and p.y<-.92 and ((absf(p.x)<.65 and absf(p.z+13.8)<1.6) or (absf(absf(p.x)-3.72)<.85 and absf(p.z+1.4)<1.1))
   7:whole=box.size.z<5.0 and p.y< -1.8 and (p.z< -29. or absf(absf(p.x)-5.3)<1.6)
   6,8,9:
    if box.position.y<-.12:split(part,local,id,height)
  if whole:
   part.owner=null
   part.reparent(mount,false)
   part.transform=local

# Some exports merge tires, struts and fuselage by material. Partition
# their triangles once, in aircraft coordinates, keeping imported UVs.
func moving(id,x,y,z):
 match id:
  6:return (x<.65 and z< -14.8 and z> -17.6 and y<1.4) or (absf(x-3.3)<.78 and absf(z)<1.1 and y<1.46)
  8:return (x<.33 and absf(z+2.29)<.48 and y<.94) or (x>.39 and x<1.66 and z>.26 and z<2.16 and y<1.12)
  9:return (x<.68 and absf(z+4.12)<1.26 and y<1.12) or (x>1.15 and x<2.5 and z>1.13 and z<3.35 and y<1.38)
 return false

func split(part,local,id,height):
 var fixed=ArrayMesh.new()
 var moving_mesh=ArrayMesh.new()
 for surface in part.mesh.get_surface_count():
  var arrays=part.mesh.surface_get_arrays(surface)
  var verts=local*arrays[Mesh.ARRAY_VERTEX]
  var indices=arrays[Mesh.ARRAY_INDEX]
  if indices==null:
   indices=PackedInt32Array()
   for j in verts.size():indices.append(j)
  var groups=[PackedInt32Array(),PackedInt32Array()]
  for j in range(0,indices.size(),3):
   var p=(verts[indices[j]]+verts[indices[j+1]]+verts[indices[j+2]])/3.
   var out=groups[int(moving(id,absf(p.x),p.y+height,p.z))]
   out.append(indices[j])
   out.append(indices[j+1])
   out.append(indices[j+2])
  for g in 2:
   if groups[g].is_empty():continue
   var mesh=moving_mesh if g else fixed
   arrays[Mesh.ARRAY_INDEX]=groups[g]
   mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
   mesh.surface_set_material(mesh.get_surface_count()-1,part.get_active_material(surface))
 if moving_mesh.get_surface_count()==0:return
 var wheels=MeshInstance3D.new()
 wheels.mesh=moving_mesh
 wheels.transform=local
 mount.add_child(wheels)
 if fixed.get_surface_count():part.mesh=fixed
 else:part.hide()

func apply(extension):
 if previous==extension:return
 previous=extension
 mount.visible=extension>0.
 var f=smoothstep(0.,1.,extension)
 mount.scale=Vector3(1.,.45+.55*f,1.)
 mount.position.y=travel*.4*(1.-f)
