extends RefCounted
var key:Vector3i
var worker=Thread.new()
var builder
var items
var raw:PackedByteArray
var save_key=""
var compressed=PackedByteArray()

func run():
 if save_key!="":
  var data=raw if raw.size()<2 or raw[0]==31 and raw[1]==139 else raw.compress(FileAccess.COMPRESSION_GZIP)
  compressed=data
 if items==null:items=preload("res://VectorTile.gd").new().decode(raw,key.z)
 raw=PackedByteArray()
 if key.z!=14:
  var batch=preload("res://MapBatch.gd").new()
  batch.build(items)
  items=null
  return batch
 if builder==null:return items
 var result=builder.build(items)
 items=null
 return result