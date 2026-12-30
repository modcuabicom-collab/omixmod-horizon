extends Node

var alt_player=AudioStreamPlayer.new()
var pull_player=AudioStreamPlayer.new()
var stall_player=AudioStreamPlayer.new()

const THRESHOLDS=[500,400,300,200,100,50,30,10]
var prev_agl_ft=9999.0
var pull_cd=0.0
var stall_cd=0.0
var banner_text=""
var banner_timer=0.0

func _ready():
	add_child(alt_player)
	alt_player.stream=load("res://gpws_alt.wav")
	alt_player.volume_db=-3.0
	add_child(pull_player)
	pull_player.stream=load("res://gpws_pullup.wav")
	pull_player.volume_db=-1.0
	add_child(stall_player)
	stall_player.stream=load("res://gpws_stall.wav")
	stall_player.volume_db=-2.0

func reset():
	prev_agl_ft=9999.0
	pull_cd=0.0
	stall_cd=0.0
	banner_text=""
	banner_timer=0.0
	alt_player.stop()
	pull_player.stop()
	stall_player.stop()

func step(d,dt):
	if banner_timer>0.0:banner_timer=maxf(0.0,banner_timer-dt)
	if pull_cd>0.0:pull_cd=maxf(0.0,pull_cd-dt)
	if stall_cd>0.0:stall_cd=maxf(0.0,stall_cd-dt)
	if not d or d.ground or d.crashed or d.result!="":
		prev_agl_ft=0.0 if (d and d.ground) else 9999.0
		return

	var agl_ft=d.agl*3.28084
	# Stall warning
	if d.stall and stall_cd<=0.0:
		stall_cd=1.4
		stall_player.play()
		banner_text="STALL  ·  BURNUNU İNDİR"
		banner_timer=1.6

	# Terrain / Pull up warning: fast descent near ground without landing gear or excessive sink rate
	var sink_rate=-d.vel.y
	var danger=(agl_ft<350.0 and sink_rate>9.5) or (agl_ft<220.0 and d.gear<0.5 and sink_rate>3.5)
	if danger and pull_cd<=0.0:
		pull_cd=2.0
		pull_player.play()
		banner_text="TERRAIN  ·  PULL UP!"
		banner_timer=2.2

	# Descending altitude callouts
	if d.vel.y<-0.4:
		for i in THRESHOLDS.size():
			var th=float(THRESHOLDS[i])
			if prev_agl_ft>th and agl_ft<=th:
				alt_player.pitch_scale=0.88+0.04*i
				alt_player.play()
				if banner_timer<=0.2:
					banner_text="%d FT"%THRESHOLDS[i]
					banner_timer=1.4
				break
	prev_agl_ft=agl_ft
