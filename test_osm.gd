extends SceneTree

func _init():
 call_deferred("check")

func check():
 var live="--online" in OS.get_cmdline_user_args()
 var points={"Adana":Vector2(35.32,36.99)}
 if live:points={"Istanbul":Vector2(28.974,41.015),"London":Vector2(-.126,51.51),"Tokyo":Vector2(139.768,35.681)}
 var success=true
 for city in points:
  var terrain=preload("res://Terrain.gd").new()
  root.add_child(terrain)
  terrain.setup(points[city],[],"",live)
  terrain.wanted.resize(1)
  var atlas=preload("res://Atlas.gd").new()
  root.add_child(atlas)
  atlas.setup(terrain,{},null,null,live)
  atlas.hide()
  atlas.pin_layer.hide()
  atlas.ll=points[city]
  for radius in [1,2,3]:
   atlas.radius_limit=radius
   atlas.refresh()
   assert(atlas.expected_blocks==(2*radius+1)*(2*radius+1))
  var key=atlas.desired[0]
  atlas.desired=[key]
  var end=Time.get_ticks_msec()+30000
  while Time.get_ticks_msec()<end:
   atlas.pump()
   if atlas.blocks.has(key) and atlas.blocks[key].finished:break
   await process_frame
  var cached=terrain.cache.read("14_%d_%d"%[key.x,key.y]).size()
  print(city," ",key," buildings=",atlas.count_houses," roads=",atlas.count_roads," DEM=",terrain.tiles.size()," cached bytes=",cached)
  if atlas.count_houses<=0 or terrain.tiles.is_empty() or (live and cached==0):success=false
  # Leaving the active square must not destroy the mesh on a short turn.
  var saved=atlas.blocks.get(key)
  var home=atlas.ll
  atlas.radius_limit=1
  atlas.ll.x+=.066
  atlas.refresh()
  assert(key not in atlas.desired and key in atlas.retained)
  atlas.ll=home
  atlas.refresh()
  assert(atlas.blocks.get(key)==saved and key not in atlas.retained)
  atlas.ll.x+=3.
  atlas.refresh()
  assert(atlas.count_houses==0 and atlas.blocks.is_empty())
  atlas.stop()
  terrain.active=false
  terrain.queue_free()
  await process_frame
 quit(0 if success else 1)