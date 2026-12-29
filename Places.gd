extends RefCounted

const CITIES={
 "LTFM":"İstanbul","LTFJ":"İstanbul","LTBA":"İstanbul","LTBX":"İstanbul",
 "LTDB":"Mersin","LTAF":"Adana","LTAG":"Adana","LTBJ":"İzmir","LTFA":"İzmir",
 "LTBL":"İzmir","LTBK":"İzmir","LTBR":"Bursa","LTBS":"Muğla","LTFE":"Bodrum",
 "LTBZ":"Kütahya","LTBQ":"Kocaeli","LTFD":"Balıkesir","LTDA":"Hatay","LTFG":"Alanya",
 "LTBU":"Tekirdağ","LTFC":"Isparta","LTAP":"Amasya","LTBO":"Uşak"}
const ALIASES={"LTFJ":"kadikoy uskudar kartal tuzla pendik","LTFM":"besiktas sisli taksim arnavutkoy fatih beyoglu","LTDB":"tarsus adana cukurova","LTFE":"mugla milas","LTBS":"fethiye marmaris",
 "LTCB":"giresun","LTFO":"artvin","LTBZ":"afyon afyonkarahisar","LTBQ":"izmit",
 "LTFG":"antalya gazipasa","LTAZ":"kapadokya goreme","LTBJ":"gaziemir"}
const INTERNATIONAL={"londra":"london","atina":"athens","roma":"rome","viyana":"vienna",
 "munih":"munich","moskova":"moscow","kahire":"cairo","bruksel":"brussels","kopenhag":"copenhagen"}
var ports=[]
var terms=PackedStringArray()
var cities=PackedStringArray()
var codes={}
var primary={}
var places={}
var cells={}

func fold(text):
 var s=str(text).replace("İ","i").to_lower().replace("ı","i")
 return s.replace("ş","s").replace("ğ","g").replace("ü","u").replace("ö","o").replace("ç","c").replace("â","a").replace("é","e").replace("ã","a").replace("–"," ").replace("-"," ").strip_edges()

func city(a):
 var name=CITIES.get(a[0],a[10])
 return name if name!="" else a[1]

func display(a):
 var place=city(a)
 var name=a[1].replace("Istanbul","İstanbul").replace(" International Airport"," Havalimanı").replace(" Airport"," Havalimanı").replace(" Air Base"," Hava Üssü")
 name=name.replace(" Army Hava Üssü"," Askerî Hava Üssü").replace(" Airfield"," Havaalanı")
 if name.begins_with(place+" ") or a[10]=="" or name.contains(" "+place+" "):return name
 return place+" · "+name

func setup(data,towns):
 ports=data
 for i in ports.size():
  var a=ports[i]
  var c=fold(city(a))
  cities.append(c)
  terms.append(c+" "+fold(a[1]+" "+a[10]+" "+ALIASES.get(a[0],"")))
  primary[fold(a[0])]=i
  for code in [a[11],a[13],a[0]]:
   if code!="":codes[fold(code)]=i
  var cell=Vector2i(floori(a[3]),floori(a[2]))
  if not cells.has(cell):cells[cell]=[]
  cells[cell].append(i)
 for group in towns.values():
  for t in group:
   var key=fold(t[0])
   if not places.has(key) or (t[4]=="TR" and places[key][4]!="TR") or (t[4]==places[key][4] and t[3]>places[key][3]):
    places[key]=t

func nearest(t):
 var found=[]
 var p=Vector2(t[1],t[2])
 var scale_x=cos(deg_to_rad(p.y))
 var span=ceili(1.2/maxf(scale_x,.09))
 for x in range(-span,span+1):
  for y in range(-2,3):
   for i in cells.get(Vector2i(wrapi(floori(p.x)+x,-180,180),floori(p.y)+y),[]):
    var a=ports[i]
    var km=Vector2(wrapf(a[3]-p.x,-180,180)*scale_x,a[2]-p.y).length()*111.195
    if km<=125:found.append([km+(0 if a[11]!="" else 35),i,roundi(km)])
 found.sort_custom(func(a,b):return a[0]<b[0])
 return found

func find_airports(text):
 var query=fold(text)
 if query=="":return []
 query=query.replace("·"," ").replace("havalimani","").replace("havaalani","").strip_edges()
 if query=="":return []
 var key=INTERNATIONAL.get(query,query)
 var words=key.split(" ",false)
 var ranked=[[],[],[],[],[],[]]
 var exact=primary.get(query,codes.get(query,-1))
 if exact>=0:ranked[0].append(exact)
 for i in ports.size():
  if i==exact:continue
  var s=terms[i]
  if not s.contains(words[0]):continue
  var ok=true
  for j in range(1,words.size()):
   if not s.contains(words[j]):
    ok=false
    break
  if not ok:continue
  var priority=1 if cities[i]==key else (2 if cities[i].begins_with(key) else 3)
  if ports[i][11]=="":priority+=2
  if s.contains("air base") or s.contains("airbase") or s.contains("military"):priority=5
  if ranked[priority].size()<40:ranked[priority].append(i)
 var result=[]
 for group in ranked:
  for idx in group:
   result.append([idx,""])
   if result.size()==40:return result
 if result.is_empty() and places.has(query):
  var t=places[query]
  for hit in nearest(t).slice(0,10):
   result.append([hit[1],"%s • %d km"%[t[0],hit[2]]])
 return result