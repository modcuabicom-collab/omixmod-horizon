extends Node3D
var sun=DirectionalLight3D.new()
var env=Environment.new()
var mat=ShaderMaterial.new()
var cloud=MeshInstance3D.new()
var rain=MultiMeshInstance3D.new()
var cover=.59
var storm=0.
var water=0.
var flash=0.
var drift=Vector2.ZERO
var base=1450.
var timer=0.
var desc="Parçalı bulutlu"
var mode=0
var req=HTTPRequest.new()
var next=0.
var lastpos=Vector2.ZERO
var thunder=AudioStreamPlayer.new()
var night=false
var time_mode=0
var daylight
var starlight=ShaderMaterial.new()

func set_time_mode(m):
 time_mode=posmod(m,4)
 night=time_mode==3
 RenderingServer.global_shader_parameter_set("horizon_night",night)
 env.sky.sky_material=starlight if night else daylight
 match time_mode:
  0:
   sun.rotation_degrees=Vector3(-42,148,0)
   sun.light_color=Color("fff0d8")
   daylight.sky_top_color=Color("2867aa")
   daylight.sky_horizon_color=Color("7899ba")
   daylight.ground_bottom_color=Color("45596a")
   env.ambient_light_color=Color("b4ceec")
   env.ambient_light_energy=.65
  1:
   sun.rotation_degrees=Vector3(-7,72,0)
   sun.light_color=Color("ffad6e")
   daylight.sky_top_color=Color("2a4d7d")
   daylight.sky_horizon_color=Color("e89166")
   daylight.ground_bottom_color=Color("3a3542")
   env.ambient_light_color=Color("cfa18a")
   env.ambient_light_energy=.46
  2:
   sun.rotation_degrees=Vector3(-6,-108,0)
   sun.light_color=Color("ff8c4a")
   daylight.sky_top_color=Color("233764")
   daylight.sky_horizon_color=Color("e8724e")
   daylight.ground_bottom_color=Color("342c3b")
   env.ambient_light_color=Color("c98d7e")
   env.ambient_light_energy=.42
  3:
   sun.rotation_degrees=Vector3(-18,148,0)
   sun.light_color=Color("92baff")
   env.ambient_light_color=Color("7495cb")
   env.ambient_light_energy=.12
 daylight.ground_horizon_color=daylight.sky_horizon_color
 mat.set_shader_parameter("sun_dir",sun.basis.z)
 env.glow_enabled=(night or time_mode in [1,2]) and DisplayServer.get_name()!="headless"
 env.glow_intensity=.72 if night else .38
 env.glow_bloom=.035 if night else .02
 var base_e=.14 if night else (1.08 if time_mode in [1,2] else 1.45)
 sun.light_energy=base_e*(1.-storm*.8)
 update_visibility()

func set_night(enabled):
 set_time_mode(3 if enabled else 0)

func setup(cam):
 sun.rotation_degrees=Vector3(-18,148,0)
 sun.light_color=Color("fff0d8")
 sun.shadow_enabled=true
 sun.directional_shadow_max_distance=470
 add_child(sun)
 env.ssr_enabled=RenderingServer.get_current_rendering_method()=="forward_plus" and DisplayServer.get_name()!="headless"
 env.ssr_depth_tolerance=.55
 env.tonemap_mode=Environment.TONE_MAPPER_ACES
 env.tonemap_exposure=1.0
 env.background_mode=Environment.BG_SKY
 env.sky=Sky.new()
 var sky=ProceduralSkyMaterial.new()
 sky.sky_top_color=Color("2867aa")
 sky.sky_horizon_color=Color("7899ba")
 sky.ground_horizon_color=sky.sky_horizon_color
 sky.ground_bottom_color=Color("45596a")
 sky.ground_curve=1.0
 env.sky.sky_material=sky
 daylight=sky
 starlight.shader=preload("res://NightSky.gdshader")
 env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.ambient_light_color=Color("b4ceec")
 env.ambient_light_energy=.65
 env.fog_enabled=true
 update_visibility()
 cam.environment=env
 var im=Image.create_empty(256,256,false,Image.FORMAT_L8)
 var rng=RandomNumberGenerator.new()
 rng.seed=379
 for j in 256:
  for i in 256:
   var x=rng.randf()
   im.set_pixel(i,j,Color(x,x,x))
 mat.shader=load("res://Clouds.gdshader")
 mat.set_shader_parameter("rand_tex",ImageTexture.create_from_image(im))
 mat.set_shader_parameter("sun_dir",sun.basis.z)
 cloud.mesh=SphereMesh.new()
 cloud.mesh.radius=50
 cloud.mesh.height=100
 cloud.material_override=mat
 cloud.cast_shadow=0
 cloud.extra_cull_margin=200.
 add_child(cloud)
 var mm=MultiMesh.new()
 mm.transform_format=MultiMesh.TRANSFORM_3D
 mm.mesh=BoxMesh.new()
 mm.mesh.size=Vector3(.014,.56,.014)
 var m=StandardMaterial3D.new()
 m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 m.albedo_color=Color(.75,.85,1,.43)
 m.roughness=.12
 m.metallic_specular=.36
 m.render_priority=2
 mm.mesh.material=m
 mm.instance_count=900
 rain.multimesh=mm
 rain.cast_shadow=0
 add_child(rain)
 add_child(req)
 req.timeout=10
 add_child(thunder)
 thunder.stream=load("res://thunder.wav")
func configure(n,d,alt,quality):
 mode=n
 if n!=0:req.cancel_request()
 if n!=3:thunder.stop()
 env.ssr_max_steps=[32,64,112][quality]
 mat.set_shader_parameter("steps",[12,28,48][quality])
 base=alt+1450
 next=0
 cover=[.56,.08,.59,.97][n]
 storm=1. if n==3 else 0.
 water=storm*7
 update_visibility()
 desc=["Hava bekleniyor","Açık","Parçalı bulutlu","Fırtına"][n]
 if n==3 and d!=null:
  d.wind=Vector3(5,0,10)
  d.gust=4
 elif n in [1,2] and d!=null:
  d.wind=Vector3.ZERO
  d.gust=0.
func forecast(ll,d):
 next=600
 lastpos=ll
 var url="https://api.open-meteo.com/v1/forecast?latitude=%.4f&longitude=%.4f&current=temperature_2m,wind_speed_10m,wind_direction_10m,wind_gusts_10m,precipitation,cloud_cover,weather_code&wind_speed_unit=ms"%[ll.y,ll.x]
 desc="Veri bekleniyor"
 if req.request(url)!=OK:
  desc="API meşgul"
  next=20
  return
 var res=await req.request_completed
 var data=JSON.parse_string(res[3].get_string_from_utf8()) if res[1]==200 else null
 if not data is Dictionary or not data.has("current"):
  desc="Çevrimdışı / son ayar"
  next=90
  return
 var c=data.current
 for k in ["cloud_cover","temperature_2m","precipitation","weather_code","wind_direction_10m","wind_speed_10m","wind_gusts_10m"]:
  if c.get(k)==null:
   desc="Eksik veri / son ayar"
   return
 cover=c.cloud_cover/100.
 d.temp=c.temperature_2m
 water=c.precipitation
 storm=1. if c.weather_code>=95 else clampf(water*.17,0,.75)
 var angle=deg_to_rad(c.wind_direction_10m)
 d.wind=Vector3(-sin(angle),0,cos(angle))*c.wind_speed_10m
 d.gust=clampf((c.wind_gusts_10m-c.wind_speed_10m)*.45,0,6)
 update_visibility()
 desc="Open-Meteo  %d°C  •  %d%% bulut  •  %s UTC"%[d.temp,cover*100,str(c.time).right(5)]
func update_visibility():
 # Keep a blue sky and distant terrain contrast on clear days.
 var haze=maxf(smoothstep(.12,.56,cover),smoothstep(0.,1.,water))
 env.fog_sky_affect=lerpf(.015,1.,haze)
 env.fog_light_color=Color("7495b3").lerp(Color("bfd5e4"),haze)
 if night:env.fog_light_color=Color("142640").lerp(Color("243347"),haze)
 elif time_mode==1:env.fog_light_color=Color("b3816b").lerp(Color("d9a88e"),haze)
 elif time_mode==2:env.fog_light_color=Color("a86b5e").lerp(Color("cf8d76"),haze)
 env.fog_density=lerpf(.000009,.000038,haze)+storm*.00026
 cloud.visible=mode!=1

func advance(dt,cam,ll,d):
 timer+=dt
 if mode==0 and d:
  next-=dt
  if next<=0 or (next<540 and next>100 and ll.distance_to(lastpos)>.35):forecast(ll,d)
 var wind=d.wind if d else Vector3.ZERO
 drift-=(Vector2(wind.x,wind.z)+Vector2(3,1))*dt
 flash=move_toward(flash,0,dt*8)
 if storm>.85 and randf()<dt*.105:
  flash=1.45
  thunder.play()
 cloud.position=cam.position
 for pair in [["cover",cover],["storm",storm],["drift",drift],["base_height",base],["flash",flash]]:mat.set_shader_parameter(pair[0],pair[1])
 var base_e=.14 if night else (1.08 if time_mode in [1,2] else 1.45)
 sun.light_energy=base_e*(1.-storm*.8)+flash*2
 rain.visible=water>.04 and cam.position.y<base+1200
 if rain.visible:
  rain.position=cam.position
  var count=clampi(int(water*180),60,900)
  rain.multimesh.visible_instance_count=count
  for i in count:
   var pt=Vector3(fposmod(37.31*i+wind.x*timer,32)-16,fposmod(5.227*i-timer*24,24)-12,fposmod(i*7.93+timer*wind.z,32)-16)
   rain.multimesh.set_instance_transform(i,Transform3D(Basis(Vector3.FORWARD,.18),pt))
