extends SceneTree

func _init():
 var r=preload("res://RouteMap.gd").new()
 for pair in [[Vector2(35.07,36.89),Vector2(28.72,41.28)],[Vector2(179,35),Vector2(-179,39)],[Vector2(-73.78,40.64),Vector2(139.78,35.56)],[Vector2.ZERO,Vector2.ZERO]]:
  r.plan=r.arc(pair[0],pair[1])
  r.fit(pair[0])
  var line=r.path(r.plan)
  assert(line[0].distance_to(r.at(r.mercator(pair[0])))<1.)
  assert(line[-1].distance_to(r.at(r.mercator(pair[1])))<1.)
  for point in line:assert(Rect2(Vector2.ZERO,r.viewport).has_point(point))
  var old=r.width
  var cursor=Vector2(236,175)
  var anchor=r.center+(cursor-r.viewport*.5)*(old/r.viewport.x)
  r.zoom_at(cursor,1./1.5)
  assert(r.at(anchor).distance_to(cursor)<1.)
  r.pan(Vector2(32,23))
  assert(r.at(anchor).distance_to(cursor+Vector2(32,23))<1.)
  r.fit(pair[0])
  assert(is_equal_approx(old,r.width))
  assert(r.visible_tiles().size()<=15)
 print("Route fit, dateline, zoom and pan OK")
 quit()