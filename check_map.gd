extends SceneTree
func _init():
 var count={}
 for f in DirAccess.get_files_at("res://vector"):
  var data=preload("res://VectorTile.gd").new().decode(FileAccess.get_file_as_bytes("res://vector/"+f),int(f.left(2)))
  for a in data:count[a[0]]=count.get(a[0],0)+1
 print(count)
 quit()
