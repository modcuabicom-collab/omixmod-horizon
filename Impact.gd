extends Node3D

var age=0.
var span=0.
var strength=0.
var drift=Vector3.ZERO
var flash=OmniLight3D.new()
var clouds=[]
var shards=[]
var rng=RandomNumberGenerator.new()
var quad=QuadMesh.new()
var cloud_material=ShaderMaterial.new()
var direction=Vector3.ZERO

static func noise_map():
 var tex=NoiseTexture2D.new()
 var noise=FastNoiseLite.new()
 noise.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
 noise.frequency=.026
 noise.fractal_octaves=5
 tex.noise=noise
 tex.width=256
 tex.height=256
 tex.seamless=true
 return tex

func start(d,texture):
 position=d.pos-Vector3.UP*(d.t[7]-.36)
 direction=d.forward()
 strength=clampf(log(1.+d.impact_velocity.length()/45.),.52,1.65)
 span=clampf(sqrt(d.t[5])*4.5*strength,8.,48.)
 drift=d.wind*.56
 cloud_material.shader=preload("res://Impact.gdshader")
 cloud_material.set_shader_parameter("turbulence",texture)
 quad.size=Vector2.ONE
 quad.material=cloud_material
 add_child(flash)
 flash.position.y=span*.24
 flash.light_color=Color("ffad59")
 flash.omni_range=span*2.8
 for i in 48:
  var puff=MeshInstance3D.new()
  puff.mesh=quad
  puff.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  add_child(puff)
  var angle=i*2.39996
  var radial=Vector3(cos(angle),0,sin(angle))
  var dust=i<14
  var smoke=i>=32
  var delay=(i-32)*.31 if smoke else rng.randf_range(0.,.19)
  if i==14:delay=0.
  var duration=rng.randf_range(2.2,4.) if dust else rng.randf_range(4.,7.)
  clouds.append([puff,radial*rng.randf_range(.24,1.),delay,duration,dust,smoke,rng.randf_range(.74,1.27)])
 var steel=StandardMaterial3D.new()
 steel.albedo_color=Color("37393b")
 steel.metallic=.65
 var ember=StandardMaterial3D.new()
 ember.emission_enabled=true
 ember.emission=Color("ff670c")
 ember.emission_energy_multiplier=6.
 var box=BoxMesh.new()
 # Bent, torn panels have a varied silhouette as they tumble.
 var scrap=SurfaceTool.new()
 scrap.begin(Mesh.PRIMITIVE_TRIANGLES)
 var corners=[Vector3(-.4,0,-.48),Vector3(.46,.08,-.22),Vector3(.32,-.18,.46),Vector3(-.21,.12,.36),Vector3(-.52,.34,.1)]
 for idx in [0,1,2,0,2,3,0,3,4]:scrap.add_vertex(corners[idx])
 scrap.generate_normals()
 var panel=scrap.commit()
 steel.cull_mode=BaseMaterial3D.CULL_DISABLED
 for i in 72:
  var bit=MeshInstance3D.new()
  var hot=i>=24
  bit.mesh=box if hot else panel
  bit.material_override=ember if hot else steel
  bit.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  add_child(bit)
  var side=Vector3(rng.randf_range(-1.,1.),0,rng.randf_range(-1.,1.))
  var velocity=(side+direction*.63+Vector3.UP*rng.randf_range(.16,1.2))*sqrt(span)*4.6
  if hot:velocity*=1.62
  bit.position=side*span*.16
  bit.scale=Vector3(.003,.003,.062)*span if hot else Vector3(.074,.062,.12)*span*rng.randf_range(.14,.96)
  shards.append([bit,velocity,side.normalized(),hot])

func advance(dt,cam):
 age+=dt
 var aim=position+Vector3.UP*span*.38+direction*span*.16
 var side=direction.cross(Vector3.UP)
 var distance_back=span*(2.5+.6*(1.-exp(-age*.68)))
 cam.position=position+(-direction*.82+side*.55+Vector3.UP*.42)*distance_back
 cam.position+=Vector3(sin(age*64.),sin(age*79.),0.)*span*.044*exp(-age*3.)
 cam.look_at(aim)
 flash.light_energy=28.*exp(-age*8.)+4.*exp(-age*1.6)
 for item in clouds:
  var node=item[0]
  var t=age-item[2]
  var u=t/item[3]
  node.visible=u>=0. and u<1.
  if not node.visible:continue
  var spread=1.-exp(-t*3.2)
  var dust=item[4]
  var smoke=item[5]
  var size=span*item[6]*(.15+.58*spread+u*.67)
  var offset=item[1]*span*spread*(1.45 if dust else .32)
  offset+=direction*span*spread*.18+drift*t*.64
  offset.y=span*(.055 if dust else (.08+(.29 if smoke else .17)*t)*item[6])
  node.position=offset
  node.basis=cam.basis.scaled_local(Vector3(size,size*(.29 if dust else 1.),1.))
  var heat=-1. if dust else (1.-smoothstep(.08,1.85,t))*item[6]*(.42 if smoke else .84)
  var opacity=(1.-smoothstep(.46,1.,u))*(.46 if dust else .94)
  if smoke:opacity*=smoothstep(0.,.36,t)
  node.set_instance_shader_parameter("state",Vector4(t*.42,item[2]*9.,heat,opacity))
 for item in shards:
  var bit=item[0]
  if not bit.visible:continue
  item[1].y-=dt*9.81
  bit.position+=item[1]*dt
  if item[3]:
   if age>1.15 or bit.position.y<0.:bit.hide()
   else:bit.look_at(bit.global_position+item[1])
  elif bit.position.y<=0.:
   bit.position.y=.06
   bit.rotation=Vector3(0.,bit.rotation.y,0.)
   item[1]=Vector3.ZERO
  else:bit.rotate(item[2],dt*6.)
