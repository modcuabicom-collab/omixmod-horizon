extends Node3D
const M=111195.0
const N=96
const STEP=180.0/512
var center=Vector2.ZERO # lon,lat
var airfields=[]
var tiles={}
var wanted=[]
var pending={}
var failed={}
var ion={}
var source="DEM"
var online=true
var cache=preload("res://TileCache.gd").new()
var terrain_mat=ShaderMaterial.new()
var last=Vector2i(-1,-1)
var active=true
var credits=""
var online_count=0
var forest=preload("res://Foliage.gd").new()
var origin_offset=Vector2.ZERO
var city_lights=PackedVector4Array()
var last_city_ll=Vector2.INF
var horizon=preload("res://DistantLand.gd").new()

func _init():
	add_child(horizon)

func xy(ll):
	return Vector2(wrapf(ll.x-center.x,-180,180)*M*cos(deg_to_rad(center.y)),(center.y-ll.y)*M)

func update_city_lights(ll,towns):
	if not towns is Dictionary:return
	if last_city_ll!=Vector2.INF and ll.distance_to(last_city_ll)<0.15:return
	last_city_ll=ll
	var near=[]
	for dx in range(-2,3):
		for dy in range(-2,3):
			for town in towns.get("%d,%d"%[floori(ll.x)+dx,floori(ll.y)+dy],[]):
				var p=xy(Vector2(town[1],town[2]))
				if p.length()<95000.0:
					near.append([town[3],p+origin_offset])
	near.sort_custom(func(a,b):return a[0]>b[0])
	city_lights.resize(24)
	for i in 24:
		if i<near.size():
			var pop=float(near[i][0])
			var pos=near[i][1]
			var r=clampf(700.0+sqrt(maxf(0.0,pop))*3.5,850.0,4500.0)
			var w=clampf(0.45+log(1.0+pop)*0.07,0.5,1.25)
			city_lights[i]=Vector4(pos.x,pos.y,r,w)
		else:
			city_lights[i]=Vector4.ZERO
	terrain_mat.set_shader_parameter("city_lights",city_lights)
	horizon.set_city_lights(city_lights)

func setup(ll,fields,token,net):
	center=ll
	airfields=fields
	online=net
	city_lights.resize(24)
	terrain_mat.shader=load("res://Ground.gdshader")
	if token!="" and net:
		source="ion…"
		var ep=await fetch("https://api.cesium.com/v1/assets/1/endpoint",["Authorization: Bearer "+token])
		if not active:return
		var info=JSON.parse_string(ep.get_string_from_utf8()) if ep.size() else null
		if info is Dictionary and info.has("accessToken") and str(info.url).begins_with("https://"):
			var raw=await fetch(info.url+"layer.json",["Authorization: Bearer "+info.accessToken])
			var layer=JSON.parse_string(raw.get_string_from_utf8()) if raw.size() else null
			if layer is Dictionary and layer.has("tiles") and str(layer.format).begins_with("quantized-mesh"):
				ion={"url":info.url+layer.tiles[0].replace("{version}",str(layer.get("version","1.0.0"))),"auth":info.accessToken}
				for a in info.get("attributions",[]):
					var re=RegEx.new()
					re.compile("<[^>]+>")
					credits+=re.sub(a.html,"",true)+" "
				source="Cesium ion"
		if ion.is_empty():source="ion hata → DEM"
	update_area(ll)

func fetch(url,headers):
	var req=HTTPRequest.new()
	req.timeout=12
	add_child(req)
	var bytes=PackedByteArray()
	if req.request(url,PackedStringArray(headers))==OK:
		var ans=await req.request_completed
		if ans[1]==200:bytes=ans[3]
	req.queue_free()
	return bytes

func tile_coord(ll):
	if ion.size():return Vector2((ll.x+180)/STEP,(ll.y+90)/STEP)
	return Vector2((ll.x+180)/STEP,512*(1-asinh(tan(deg_to_rad(clampf(ll.y,-85.05,85.05))))/PI))
func geo(q):
	return Vector2(q.x*STEP-180,q.y*STEP-90 if ion.size() else rad_to_deg(atan(sinh(PI*(1-q.y/512)))))
func update_area(ll):
	if source=="ion…":return
	horizon.follow(ll)
	var k=Vector2i(tile_coord(ll).floor())
	if last==k:return
	last=k
	wanted.clear()
	for r in [0,1]:
		for x in range(-r,r+1):
			for y in range(-r,r+1):
				var t=Vector2i(posmod(k.x+x,1024),k.y+y)
				if t.y>=0 and t.y<(512 if ion.size() else 1024) and not t in wanted:wanted.append(t)
	for t in tiles.keys():
		if not t in wanted:
			tiles[t][1].queue_free()
			tiles.erase(t)
	failed.clear()
	horizon.dirty=true

func _process(_dt):
	if not active:return
	var camera=get_viewport().get_camera_3d()
	if camera:forest.tick(tiles,camera.global_position,N)
	for t in wanted:
		if pending.size()>=3:return
		if failed.has(t) and online and Time.get_ticks_msec()>=failed[t]:failed.erase(t)
		if not tiles.has(t) and not pending.has(t) and not failed.has(t):
			pending[t]=true
			load_tile(t)
			return

func load_tile(t):
	var heights=PackedFloat32Array()
	if ion.size():
		var url=ion.url.replace("{z}","9").replace("{x}",str(t.x)).replace("{y}",str(t.y))
		var raw=await fetch(url,["Authorization: Bearer "+ion.auth,"Accept: application/vnd.quantized-mesh,application/octet-stream;q=0.9"])
		heights=decode_mesh(raw)
	else:
		var namepath="res://dem/%d_%d.bin"%[t.x,t.y]
		var data=FileAccess.get_file_as_bytes(namepath) if FileAccess.file_exists(namepath) else PackedByteArray()
		var im=Image.new()
		var cache_key="dem_10_%d_%d"%[t.x,t.y]
		if data.size()!=131072 and (online or FileAccess.file_exists(cache.archive_path(cache_key))):
			var raw=cache.read(cache_key)
			if raw.is_empty() and online:
				raw=await fetch("https://s3.amazonaws.com/elevation-tiles-prod/terrarium/10/%d/%d.png"%[t.x,t.y],[])
				if raw.is_empty():raw=cache.read(cache_key,true)
				elif im.load_png_from_buffer(raw)==OK and im.get_size()==Vector2i(256,256):cache.save(cache_key,raw)
			if raw.size() and im.is_empty():im.load_png_from_buffer(raw)
		if data.size()==131072 or im.get_size()==Vector2i(256,256):
			for j in N+1:
				for i in N+1:
					var u=roundi(255.0*i/N)
					var v=roundi(255.0*j/N)
					if data.size()==131072:heights.append(data.decode_s16(2*(256*v+u)))
					else:
						var c=im.get_pixel(u,v)
						heights.append(c.r8*256+c.g8-32768)
	pending.erase(t)
	if not active or not t in wanted:return
	if heights.is_empty():
		failed[t]=Time.get_ticks_msec()+30000
		return
	build(t,heights)

func decode_mesh(b):
	if b.size()>2 and b[0]==31 and b[1]==139:b=b.decompress_dynamic(16777216,FileAccess.COMPRESSION_GZIP)
	if b.size()<96:return PackedFloat32Array()
	var count=b.decode_u32(88)
	var lo=b.decode_float(24)
	var hi=b.decode_float(28)
	if count<3 or count>250000 or b.size()<96+6*count:return PackedFloat32Array()
	var p=92
	var vec=[]
	for k in 3:
		var a=PackedFloat32Array()
		var s=0
		for i in count:
			var w=b.decode_u16(p)
			p+=2
			s+=(w>>1)^(-(w&1))
			a.append(lerpf(lo,hi,s/32767.0) if k==2 else s*N/32767.0)
		vec.append(a)
	var stride=4 if count>65536 else 2
	if stride==4 and p%4:p+=2
	var num=b.decode_u32(p)
	p+=4
	if p+num*stride*3>b.size():return PackedFloat32Array()
	var h=PackedFloat32Array()
	h.resize((N+1)*(N+1))
	var top=0
	for f in num:
		var ids=[]
		for j in 3:
			var code=b.decode_u16(p) if stride==2 else b.decode_u32(p)
			p+=stride
			if top-code<0 or top-code>=count:return PackedFloat32Array()
			ids.append(top-code)
			if code==0:top+=1
		var a=Vector2(vec[0][ids[0]],vec[1][ids[0]])
		var d=Vector2(vec[0][ids[1]],vec[1][ids[1]])
		var c=Vector2(vec[0][ids[2]],vec[1][ids[2]])
		var det=(d-a).cross(c-a)
		if absf(det)<0.000001:continue
		for y in range(ceili(min(a.y,d.y,c.y)),floori(max(a.y,d.y,c.y))+1):
			for x in range(ceili(min(a.x,d.x,c.x)),floori(max(a.x,d.x,c.x))+1):
				var q=Vector2(x,y)-a
				var u=q.cross(c-a)/det
				var v=(d-a).cross(q)/det
				if u>=-0.0001 and v>=-0.0001 and u+v<=1.0001:h[y*(N+1)+x]=vec[2][ids[0]]*(1-u-v)+vec[2][ids[1]]*u+vec[2][ids[2]]*v
	return h

func build(t,h):
	var v=PackedVector3Array()
	var cover=PackedVector2Array()
	var ix=PackedInt32Array()
	for j in N+1:
		for i in N+1:
			var k=j*(N+1)+i
			var pos=xy(geo(Vector2(t)+Vector2(i,j)/N))
			var z=maxf(-1,h[k])
			var clearance=1.0
			for a in airfields:
				var loc=(pos-xy(Vector2(a[3],a[2]))).rotated(-deg_to_rad(a[6]))
				var dist=Vector2(loc.x,maxf(0,absf(loc.y)-a[4]*.5)).length()
				z=lerpf(a[7]-.45,z,smoothstep(680,1650,dist))
				clearance=minf(clearance,smoothstep(1000,1600,dist))
			cover.append(Vector2(clearance,forest.density(t.x*N+i,t.y*N+j)))
			h[k]=z
			v.append(Vector3(pos.x,z,pos.y))
			if i<N and j<N:ix.append_array(PackedInt32Array([k,k+1,k+N+1,k+1,k+N+2,k+N+1]))
	var normals=PackedVector3Array()
	for j in N+1:
		for i in N+1:
			var k=j*(N+1)+i
			var dx=v[k+int(i<N)]-v[k-int(i>0)]
			var dz=v[k+(N+1)*int(j<N)]-v[k-(N+1)*int(j>0)]
			var normal=dz.cross(dx).normalized()
			normals.append(normal if normal.y>0 else -normal)
	for edge in range(4):
		var start=v.size()
		for idx in N+1:
			var s=[idx,N*(N+1)+idx,idx*(N+1),idx*(N+1)+N][edge]
			v.append(v[s]-Vector3.UP*800)
			cover.append(cover[s])
			normals.append(normals[s])
			if idx<N:
				var end=s+(1 if edge<2 else N+1)
				var k=start+idx
				ix.append_array(PackedInt32Array([s,k,end,end,k,k+1]))
	var ar=[]
	ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX]=v
	ar[Mesh.ARRAY_TEX_UV]=cover
	ar[Mesh.ARRAY_NORMAL]=normals
	ar[Mesh.ARRAY_INDEX]=ix
	var node=MeshInstance3D.new()
	node.mesh=ArrayMesh.new()
	node.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,ar)
	node.material_override=terrain_mat
	node.cast_shadow=0
	add_child(node)
	tiles[t]=[h,node,v,cover]
	horizon.dirty=true
	forest.dirty=true

func height(ll):
	var q=tile_coord(ll)
	var t=Vector2i(q.floor())
	if not tiles.has(t):return 0.0
	var v=(q-q.floor())*N
	var k=int(v.y)*(N+1)+int(v.x)
	var h=tiles[t][0]
	var f=v-v.floor()
	return maxf(0.,lerpf(lerpf(h[k],h[k+1],f.x),lerpf(h[k+N+1],h[k+N+2],f.x),f.y))
