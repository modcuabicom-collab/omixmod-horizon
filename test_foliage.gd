extends SceneTree

func _init():
 call_deferred("check")

func check():
 var terrain=preload("res://Terrain.gd").new()
 root.add_child(terrain)
 terrain.set_process(false)
 var t=Vector2i(609,398)
 var ll=terrain.geo(Vector2(t)+Vector2(92.,181.)/256.)
 terrain.setup(ll,[],"",false)
 terrain.load_tile(t)
 var eye=Vector3(0,terrain.height(ll)+150,0)
 for quality in 3:
  var f=preload("res://Foliage.gd").new()
  f.configure(quality)
  f.tick(terrain.tiles,eye,terrain.N)
  while not f.queue.is_empty():f.tick(terrain.tiles,eye,terrain.N)
  var count=0
  var v=terrain.tiles[t][2]
  for key in f.patches:
   var node=f.patches[key]
   if not node:continue
   var k=key.z
   var a=v[k]
   var b=v[k+1]
   var c=v[k+97]
   var d=v[k+98]
   for i in node.multimesh.instance_count:
    var p=node.position+node.multimesh.get_instance_transform(i).origin
    var u=(p.x-a.x)/(b.x-a.x)
    var w=(p.z-a.z)/(c.z-a.z)
    var h=a.y+(b.y-a.y)*u+(c.y-a.y)*w if u+w<=1 else d.y+(c.y-d.y)*(1-u)+(b.y-d.y)*(1-w)
    assert(absf(h-p.y)<.01 and p.y>90 and p.y<2350)
    count+=1
  print("Forest quality ",quality," trees ",count)
  assert(count>0)
  f.tick(terrain.tiles,eye+Vector3.UP*10000,terrain.N)
  assert(f.patches.is_empty())
 terrain.free()
 quit()
