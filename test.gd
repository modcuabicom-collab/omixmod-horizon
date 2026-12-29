extends SceneTree
func _init():
 mesh_test()
 for t in preload("res://Fleet.gd").TYPES:
  for mode in [0,1]:
   var d=preload("res://Dynamics.gd").new()
   var a=["","",0,0,3500,60,30,10]
   d.init(t,a,mode)
   for j in 12000:
    var u=1 if not mode and d.speed>d.vr and d.pitch<.138 else 0
    d.step(1./120,Vector3(u,0,0),1-mode,false,a,Vector2(d.pos.x,d.pos.z),10)
    if d.result!="" or d.agl>100 and not mode:break
   print(t[0]," ",mode," ",d.result," alt ",d.agl," spd ",d.speed," vs ",d.touchdown," time ",d.elapsed)
 quit()
func mesh_test():
 var b=PackedByteArray()
 b.resize(132)
 b.encode_float(24,100.)
 b.encode_float(28,300.)
 b.encode_u32(88,4)
 var p=92
 for n in [0,65534,0,65533,0,0,65534,0,0,65534,0,65533]:
  b.encode_u16(p,n)
  p+=2
 b.encode_u32(p,2)
 p+=4
 for n in [0,0,0,3,1,0]:
  b.encode_u16(p,n)
  p+=2
 var m=preload("res://Terrain.gd").new()
 var h=m.decode_mesh(b)
 assert(h.size()==9409 and absf(h[4704]-200.)<.01 and h[9408]==300.)
 print("Quantized mesh OK ",h.size())
 m.free()
