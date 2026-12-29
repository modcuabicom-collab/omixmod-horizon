extends SceneTree

func _init():
 var field=["TEST","Test",0.,0.,4000.,60.,0.,10.]
 for profile in preload("res://Fleet.gd").TYPES:
  for scenario in [[0.,1.,false],[0.,6.,false],[0.,28.,true],[100.,2.,true]]:
   var flight=preload("res://Dynamics.gd").new()
   flight.init(profile,field,false)
   flight.ground=false
   flight.pos=Vector3(scenario[0],10.+profile[7]+.001,0.)
   flight.vel=flight.forward()*80.-Vector3.UP*scenario[1]
   flight.step(1./120.,Vector3.ZERO,0.,false,field,Vector2(scenario[0],0.),10.)
   assert(flight.crashed==scenario[2])
   if scenario[1]==1.:assert(flight.landed)
   if flight.crashed:
    assert(flight.impact_velocity.length()>75. and flight.vel==Vector3.ZERO)
    var hit=flight.pos
    flight.step(.016,Vector3.ZERO,0.,false,field,Vector2.ZERO,10.)
    assert(flight.pos==hit)
 print("Impact checks passed")
 quit()
