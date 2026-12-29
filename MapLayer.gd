extends Node2D
var batch
var pixels=0.

func place(offset,span):
 position=offset
 if pixels==0. or absf(span/pixels-1.)>.05:
  pixels=span
  queue_redraw()
 scale=Vector2.ONE*span
 show()

func _draw():
 if pixels>0.:batch.render(self,pixels)