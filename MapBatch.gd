extends RefCounted

# A vector tile is immutable. Triangulate once off the render thread and
# submit one fill batch plus three line batches when the map moves.
var points=PackedVector2Array()
var indices=PackedInt32Array()
var colors=PackedColorArray()
var lines=[PackedVector2Array(),PackedVector2Array(),PackedVector2Array()]
const TINT=[Color("5ba6cc"),Color("a2b2aa"),Color("e7b666")]

func build(items):
 for rec in items:
  var kind=rec[0]
  var pts=rec[1]
  if kind=="landuse" or kind=="water":
   if pts.size()<3 or pts.size()>=850:continue
   var triangles=Geometry2D.triangulate_polygon(pts)
   if triangles.is_empty():continue
   var base=points.size()
   var tint=Color("3e5960") if kind=="landuse" else Color("175987")
   for i in triangles:indices.append(base+i)
   points.append_array(pts)
   for pt in pts:colors.append(tint)
  else:
   var group=0 if kind=="waterway" else (2 if rec[2]>10 else 1)
   for i in range(1,pts.size()):
    lines[group].append(pts[i-1])
    lines[group].append(pts[i])

func render(canvas,pixels):
 if not indices.is_empty():
  RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(),indices,points,colors)
 for i in 3:
  if not lines[i].is_empty():canvas.draw_multiline(lines[i],TINT[i],(1.65 if i==2 else 1.)/pixels)