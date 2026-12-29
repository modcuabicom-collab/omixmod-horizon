extends MeshInstance3D

# Logarithmic bands of a directional deep-water spectrum. Integrate each
# band in angular frequency, then use the dispersion relation w^2 = g*k.
const BANDS=16
const GRAVITY=9.81
var mat=ShaderMaterial.new()
var spectrum=PackedVector4Array()
var seed_phase=PackedFloat32Array()
var weather=Vector3.INF

func setup(quality):
 var plane=PlaneMesh.new()
 plane.size=Vector2(2,2)
 plane.subdivide_width=[96,160,224][quality]-1
 plane.subdivide_depth=plane.subdivide_width
 mesh=plane
 custom_aabb=AABB(Vector3(-70000,-8,-70000),Vector3(140000,16,140000))
 cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 mat.shader=preload("res://Ocean.gdshader")
 material_override=mat
 spectrum.resize(BANDS)
 seed_phase.clear()
 for i in BANDS:seed_phase.append(fposmod(i*13.291+i*i*3.7,TAU))
 mat.set_shader_parameter("band_count",[10,13,16][quality])

func rebuild(wind,storm):
 weather=Vector3(wind.x,storm,wind.z)
 var speed=clampf(6.+wind.length()*.48+storm*3.,6.,16.)
 var peak=.877*GRAVITY/speed
 var direction=Vector2(wind.x,wind.z)
 if direction.length()<.5:direction=Vector2(.8,-.6)
 direction=direction.normalized()
 var ratio=pow(180./.38, .5/(BANDS-1))
 for i in BANDS:
  var omega=sqrt(TAU*GRAVITY/180.)*pow(ratio,i)
  var k=omega*omega/GRAVITY
  var energy=.0081*GRAVITY*GRAVITY*pow(omega,-5.)*exp(-1.25*pow(peak/omega,4.))
  var amplitude=sqrt(2.*energy*omega*log(ratio))
  var dir=direction.rotated(sin(i*2.41+.7)*(.55+i*.055))
  spectrum[i]=Vector4(dir.x*k,dir.y*k,amplitude,omega)
 mat.set_shader_parameter("waves",spectrum)

func advance(eye,offset,wind,storm,time,fields,runways):
 if weather!=Vector3(wind.x,storm,wind.z):rebuild(wind,storm)
 position=Vector3(eye.x,0,eye.z)
 var phases=PackedFloat32Array()
 for i in BANDS:
  var w=spectrum[i]
  phases.append(fposmod(seed_phase[i]+w.x*offset.x+w.y*offset.y-w.w*time,TAU))
 mat.set_shader_parameter("phases",phases)
 mat.set_shader_parameter("storm",storm)
 # Keep the global ocean out of runways below mean sea level.
 for i in fields.size():
  var field=fields[i]
  if field[7]>5.:continue
  var p=runways[i].position
  mat.set_shader_parameter("field"+str(i),Vector4(p.x,p.z,deg_to_rad(field[6]),field[4]*.5))