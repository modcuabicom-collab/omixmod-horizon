extends RefCounted
# Mapbox Vector Tile 2.x protobuf subset. Geometry coordinates normalized to tile.
var b:PackedByteArray
var p=0
func number():
 var n=0
 for shift in range(0,64,7):
  if p>=b.size():return 0
  var v=b[p]
  p+=1
  n|=(v&127)<<shift
  if v<128:return n
 return n
func signed_value(n):
 return (n>>1)^(-(n&1))
func message(end):
 var out={}
 while p<end and p<b.size():
  var key=number()
  var id=key>>3
  var value
  match key&7:
   0:value=number()
   1:
    value=b.decode_double(p) if p+8<=end else 0
    p+=8
   2:
    var n=number()
    if n<0 or n>end-p:
     p=end
     break
    value=Vector2i(p,p+n)
    p+=n
   5:
    value=b.decode_float(p) if p+4<=end else 0
    p+=4
   _:
    p=end
    break
  if not out.has(id):out[id]=[]
  out[id].append(value)
 return out
func unpack(r):
 p=r.x
 return message(r.y)
func string_at(r):
 return b.slice(r.x,r.y).get_string_from_utf8()
func geometry(span,extent):
 p=span.x
 var x=0
 var y=0
 var result=[]
 var line=PackedVector2Array()
 while p<span.y:
  var op=number()
  var count=op>>3
  var code=op&7
  if code==7:continue
  if code!=1 and code!=2 or count<0 or count>span.y-p:return []
  for i in count:
   if code==1 and line.size():
    result.append(line)
    line=PackedVector2Array()
   x+=signed_value(number())
   y+=signed_value(number())
   line.append(Vector2(x,y)/extent)
 if line.size()>1:result.append(line)
 return result
func decode(raw,zoom):
 b=raw
 p=0
 if b.size()>2 and b[0]==31 and b[1]==139:b=b.decompress_dynamic(24000000,FileAccess.COMPRESSION_GZIP)
 var layers=message(b.size()).get(3,[])
 var output=[]
 for entry in layers:
  var l=unpack(entry)
  if not l.has(1):continue
  var kind=string_at(l[1][0])
  if kind not in (["building","transportation"] if zoom==14 else ["water","transportation","waterway","landuse"]):continue
  var keys=[]
  var values=[]
  for k in l.get(3,[]):keys.append(string_at(k))
  for v in l.get(4,[]):
   var data=unpack(v)
   if data.is_empty():values.append(null)
   else:
    var idx=data.keys()[0]
    var n=data[idx][0]
    values.append(string_at(n) if idx==1 else (signed_value(n) if idx==6 else n))
  var extent=l.get(5,[4096])[0]
  if extent<=0:continue
  for f in l.get(2,[]):
   var feature=unpack(f)
   if not feature.has(4):continue
   var attrs={}
   if feature.has(2):
    var span=feature[2][0]
    p=span.x
    while p<span.y:
     var key=number()
     var val=number()
     if key>=0 and key<keys.size() and val>=0 and val<values.size():attrs[keys[key]]=values[val]
   var cls=attrs.get("class","")
   if kind=="transportation" and (cls in ["path","rail","transit","ferry","aerialway"] or attrs.get("brunnel")=="tunnel"):continue
   if kind=="landuse" and cls not in ["residential","commercial","industrial","suburb"]:continue
   var width=14 if cls in ["motorway","trunk","primary"] else (9 if cls in ["secondary","tertiary"] else 5)
   var h=width
   var base=0.
   if kind=="building":
    var fallback=float(attrs.get("building:levels",2))*3.
    h=clampf(float(attrs.get("render_height",attrs.get("height",fallback))),1.,1050.)
    base=clampf(float(attrs.get("render_min_height",attrs.get("min_height",0.))),0.,h-.5)
   for line in geometry(feature[4][0],extent):
    if line.size()<2:continue
    if kind=="water" and line.size()>=850:
     # Simplify long coastlines once in the tile worker, not on every redraw.
     var coast=PackedVector2Array()
     var tolerance=1./1024.
     for pt in line:
      if coast.is_empty() or pt.distance_squared_to(coast[-1])>tolerance*tolerance:coast.append(pt)
     line=coast
    if kind=="building" and (line.size()<3 or line.size()>320 or Geometry2D.is_polygon_clockwise(line)):continue
    output.append([kind,line,h,base if kind=="building" else attrs.get("brunnel")=="bridge"])
 return output
