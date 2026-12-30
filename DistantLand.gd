extends Node3D
# Zoom 7 Terrarium coverage, independent of the collision and foliage grids.
var ocean
var dirty=true
var last=Vector2i(-1,-1)
var wanted=[]
var loaded={}
var pending={}
var retry={}
var grid=PlaneMesh.new()

func _ready():
 grid.size=Vector2.ONE
 grid.subdivide_width=159
 grid.subdivide_depth=159

func follow(ll):
 var k=Vector2i(floori((ll.x+180.)/2.8125),floori(64.*(1.-asinh(tan(deg_to_rad(clampf(ll.y,-85.,85.))))/PI)))
 if k==last:return
 last=k
 wanted=[k]
 for y in range(k.y-1,k.y+2):
  for x in range(k.x-1,k.x+2):
   var tile=Vector2i(posmod(x,128),y)
   if y>=0 and y<128 and tile!=k:wanted.append(tile)
 for tile in loaded.keys():
  if not tile in wanted:
   loaded[tile].queue_free()
   loaded.erase(tile)
 retry.clear()
 dirty=true

func shift_origin(delta):
 for node in loaded.values():node.position-=delta
 dirty=true

func _process(_dt):
 var terrain=get_parent()
 if not terrain.active:return
 if dirty:sync_coverage(terrain)
 if pending.size()>=2:return
 for key in wanted:
  if loaded.has(key) or pending.has(key) or retry.get(key,0)>Time.get_ticks_msec():continue
  pending[key]=true
  request(terrain,key)
  break

func request(terrain,key):
 var name="dem_7_%d_%d"%[key.x,key.y]
 var path="res://dem/far/%d_%d.bin"%[key.x,key.y]
 var raw=FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else terrain.cache.read(name,true)
 var download=raw.is_empty() and terrain.online
 if download:
  raw=await terrain.fetch("https://s3.amazonaws.com/elevation-tiles-prod/terrarium/7/%d/%d.png"%[key.x,key.y],[])
 pending.erase(key)
 if not terrain.active or not key in wanted:return
 var im=Image.new()
 if raw.is_empty() or im.load_png_from_buffer(raw)!=OK or im.get_size()!=Vector2i(256,256):
  retry[key]=Time.get_ticks_msec()+30000
  return
 if download:terrain.cache.save(name,raw)
 var north=rad_to_deg(atan(sinh(PI*(1.-key.y/64.))))
 var south=rad_to_deg(atan(sinh(PI*(1.-(key.y+1)/64.))))
 var center=terrain.xy(Vector2((key.x+.5)*2.8125-180.,(north+south)*.5))
 var node=MeshInstance3D.new()
 node.mesh=grid
 node.scale=Vector3(2.8125*terrain.M*cos(deg_to_rad(terrain.center.y)),1.,(north-south)*terrain.M)
 node.position=Vector3(center.x,0.,center.y)
 node.custom_aabb=AABB(Vector3(-.5,-1000.,-.5),Vector3(1,11000,1))
 node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 var mat=ShaderMaterial.new()
 mat.shader=preload("res://DistantLand.gdshader")
 mat.set_shader_parameter("dem",ImageTexture.create_from_image(im))
 mat.set_shader_parameter("latitudes",Vector2(north,south))
 node.material_override=mat
 add_child(node)
 loaded[key]=node
 dirty=true
 sync_coverage(terrain)

func sync_coverage(terrain):
 var detailed=PackedVector4Array()
 var distant=PackedVector4Array()
 for entry in terrain.tiles.values():
  var box=entry[1].get_aabb()
  var p=box.position+entry[1].position
  detailed.append(Vector4(p.x,p.z,p.x+box.size.x,p.z+box.size.z))
 for node in loaded.values():
  var a=node.position-node.scale*.5
  var b=node.position+node.scale*.5
  distant.append(Vector4(a.x,a.z,b.x,b.z))
 detailed.resize(9)
 distant.resize(9)
 for node in loaded.values():
  node.material_override.set_shader_parameter("detail",detailed)
  node.material_override.set_shader_parameter("origin_offset",terrain.origin_offset)
  node.material_override.set_shader_parameter("city_lights",terrain.city_lights)
 if ocean:
  ocean.set_shader_parameter("detail",detailed)
  ocean.set_shader_parameter("distant",distant)
 dirty=false

func set_city_lights(lights):
 for node in loaded.values():
  node.material_override.set_shader_parameter("city_lights",lights)
