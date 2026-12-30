extends RefCounted

const PATH="user://pilot_log.json"

var total_sec=0.0
var total_km=0.0
var landings=0
var best_grade=""
var last_summary=""

func load_log():
	if not FileAccess.file_exists(PATH):return
	var data=JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not data is Dictionary:return
	total_sec=float(data.get("total_sec",0.0))
	total_km=float(data.get("total_km",0.0))
	landings=int(data.get("landings",0))
	best_grade=str(data.get("best_grade",""))

func save_log():
	var f=FileAccess.open(PATH,FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({
			"total_sec":total_sec,
			"total_km":total_km,
			"landings":landings,
			"best_grade":best_grade
		}))

func grade_landing(touchdown_ms,bank_rad,center_err_m):
	var score=100.0
	score-=maxf(0.0,touchdown_ms-0.8)*16.0
	score-=rad_to_deg(absf(bank_rad))*2.2
	score-=maxf(0.0,absf(center_err_m)-2.0)*0.9
	var grade="C · Sert İniş"
	var rank=1
	if score>=88.0:
		grade="A+ · Kusursuz İniş"
		rank=4
	elif score>=74.0:
		grade="A · Yumuşak İniş"
		rank=3
	elif score>=56.0:
		grade="B · İyi İniş"
		rank=2
	landings+=1
	var rank_map={"":0,"C · Sert İniş":1,"B · İyi İniş":2,"A · Yumuşak İniş":3,"A+ · Kusursuz İniş":4}
	if rank>int(rank_map.get(best_grade,0)):
		best_grade=grade
	last_summary="İniş Puanı: %s   (%.2f m/s · Merkez %.1f m)"%[grade,touchdown_ms,absf(center_err_m)]
	save_log()
	return last_summary

func summary_text():
	var mins=int(total_sec)/60
	var b=best_grade if not best_grade.is_empty() else "-"
	return "Uçuş: %d dk  ·  %.0f km  ·  %d iniş  ·  En iyi: %s"%[mins,total_km,landings,b]
