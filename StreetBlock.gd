extends MeshInstance3D
var buildings=0
var roads=0
var byte_size=0
var finished=true

func upload(data,material):
 buildings=data[1]
 roads=data[2]
 byte_size=data[3]
 if data[0].is_empty():return
 cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 material_override=material
 mesh=ArrayMesh.new()
 mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data[0])