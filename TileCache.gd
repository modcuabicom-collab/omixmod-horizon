extends RefCounted

# Direct-mapped disk cache. Each slot carries its full key, so collisions
# can evict a tile but cannot substitute another location's geometry.
const ROOT="user://horizon_tiles_v1"
const SLOTS=256
const MAX_BYTES=1048576
const WEEK=604800
var folder=ROOT
var archive="user://horizon_routes_v1"

func archive_path(key):
 return archive.path_join(key+".bin")

func store_route(key,data):
 if data.is_empty() or data.size()>6000000:return false
 if DirAccess.make_dir_recursive_absolute(archive)!=OK:return false
 var name=archive_path(key)
 var tmp=name+".part"
 var out=FileAccess.open(tmp,FileAccess.WRITE)
 if not out:return false
 out.store_buffer(data)
 out.flush()
 var ok=out.get_error()==OK and out.get_length()==data.size()
 out.close()
 return ok and DirAccess.rename_absolute(tmp,name)==OK

func path(key):
 return folder.path_join("%03d.bin"%posmod(hash(key),SLOTS))

func read(key,stale=false):
 var saved=archive_path(key)
 if FileAccess.file_exists(saved):
  var bytes=FileAccess.get_file_as_bytes(saved)
  if not bytes.is_empty() and bytes.size()<=6000000:return bytes
 var name=path(key)
 if not FileAccess.file_exists(name):return PackedByteArray()
 if not stale and Time.get_unix_time_from_system()-FileAccess.get_modified_time(name)>WEEK:return PackedByteArray()
 var file=FileAccess.open(name,FileAccess.READ)
 if not file or file.get_length()>MAX_BYTES+128 or file.get_line()!=key:return PackedByteArray()
 var length=file.get_32()
 if length<=0 or length!=file.get_length()-file.get_position():return PackedByteArray()
 return file.get_buffer(length)

func save(key,data):
 if data.is_empty() or data.size()>MAX_BYTES:return
 if DirAccess.make_dir_recursive_absolute(folder)!=OK:return
 var file=FileAccess.open(path(key),FileAccess.WRITE)
 if file:
  file.store_line(key)
  file.store_32(data.size())
  file.store_buffer(data)