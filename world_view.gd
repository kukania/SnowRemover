extends Control
signal selected(p:Vector2i)
signal ordered(a:Vector2i,b:Vector2i,append:bool)
var sim
var zoom=1.0
var pan=Vector2.ZERO
var hover=Vector2i(-1,-1)
var start=Vector2i(-1,-1)
var dragging=false
var panning=false
var inspect=false
var snow_time=0.0
const W=34.0
const H=17.0

func _ready():
	clip_contents=true
	mouse_filter=Control.MOUSE_FILTER_STOP

func _process(dt):
	snow_time+=dt
	queue_redraw()

func origin()->Vector2:
	return Vector2(size.x*.5,size.y*.16)+pan

func project(p:Vector2)->Vector2:
	return origin()+Vector2((p.x-p.y)*W,(p.x+p.y)*H)*zoom

func unproject(p:Vector2)->Vector2i:
	var q=(p-origin())/zoom
	var base=Vector2i(roundi((q.x/W+q.y/H)/2),roundi((q.y/H-q.x/W)/2))
	if sim==null:return base
	var best=base
	var rank=-1000
	for y in range(base.y-1,base.y+3):
		for x in range(base.x-1,base.x+3):
			var t=sim.tile(Vector2i(x,y))
			if t.is_empty():continue
			var z=minf(t.depth,8.0)*2.3 if t.visible else 0.0
			var delta=(p-project(Vector2(x,y))+Vector2(0,z*zoom))/zoom
			if absf(delta.x)/W+absf(delta.y)/H<=1.0 and x+y>rank:
				best=Vector2i(x,y)
				rank=x+y
	return best

func _gui_input(e):
	if sim==null:return
	if e is InputEventMouseMotion:
		hover=unproject(e.position)
		if panning:pan+=e.relative
	elif e is InputEventMouseButton:
		if e.button_index==MOUSE_BUTTON_WHEEL_UP and e.pressed:
			var q=(e.position-origin())/zoom
			zoom=minf(1.8,zoom*1.12)
			pan+=e.position-(origin()+q*zoom)
		elif e.button_index==MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			var q=(e.position-origin())/zoom
			zoom=maxf(.48,zoom/1.12)
			pan+=e.position-(origin()+q*zoom)
		elif e.button_index==MOUSE_BUTTON_MIDDLE:panning=e.pressed
		elif e.button_index==MOUSE_BUTTON_RIGHT and e.pressed:selected.emit(unproject(e.position))
		elif e.button_index==MOUSE_BUTTON_LEFT:
			if e.pressed:
				start=unproject(e.position)
				hover=start
				dragging=true
			elif dragging:
				dragging=false
				var finish=unproject(e.position)
				selected.emit(finish)
				if not inspect:ordered.emit(start,finish,e.shift_pressed)
	accept_event()

func poly(points:Array,color:Color):
	draw_colored_polygon(PackedVector2Array(points),color)

func rhombus(c:Vector2,z:float=0)->PackedVector2Array:
	var p=c-Vector2(0,z*zoom)
	return PackedVector2Array([p+Vector2(0,-H*zoom),p+Vector2(W*zoom,0),p+Vector2(0,H*zoom),p+Vector2(-W*zoom,0)])

func local_rect(p:Vector2,r:Rect2,color:Color):
	draw_rect(Rect2(p+r.position*zoom,r.size*zoom),color)

func outline(points:PackedVector2Array,color:Color,width:float=1.0):
	draw_polyline(PackedVector2Array([points[0],points[1],points[2],points[3],points[0]]),color,width)

func draw_tile(t:Dictionary):
	var c=project(Vector2(t.x,t.y))
	if c.x< -100 or c.x>size.x+100 or c.y< -100 or c.y>size.y+100:return
	var d=rhombus(c)
	if not t.visible:
		draw_colored_polygon(d,Color("#172b36") if (int(t.x)+int(t.y))%2==0 else Color("#1a303c"))
		outline(d,Color("#233d48"),1)
		return
	var z=minf(t.depth,8.0)*2.3
	var top=rhombus(c,z)
	var tint=float(t.variant)*.006
	if t.depth>.06:
		poly([top[3],top[2],d[2],d[3]],Color("#809fb8"))
		poly([top[1],top[2],d[2],d[1]],Color("#536f8b"))
		draw_colored_polygon(top,Color(.75+tint,.83+tint,.87+tint))
		local_rect(c,Rect2(-15,-z-4,6,2),Color("#ebf6f8"))
		local_rect(c,Rect2(10,-z+3,5,2),Color("#a9c2d4"))
		if z>5:draw_line(top[3].lerp(d[3],.5),top[2].lerp(d[2],.5),Color("#afc9d8"),1)
	else:
		var ground=Color("#71817a") if t.camp else Color("#7f897e")
		if t.owned:ground=Color("#87a08a")
		draw_colored_polygon(top,ground.lightened(tint))
		local_rect(c,Rect2(-13,-4,7,2),Color("#566b5f"))
		local_rect(c,Rect2(9,4,5,2),Color("#b0b69b"))
	outline(top,Color(.22,.32,.36,.3),.7)
	if t.owned:draw_polyline(PackedVector2Array([top[3],top[2],top[1]]),Color("#97d0a2"),1.4)
	if t.pile>.08:
		poly([c+Vector2(6,5-z)*zoom,c+Vector2(11,-5-z)*zoom,c+Vector2(18,-4-z)*zoom,c+Vector2(23,5-z)*zoom],Color("#e1f1fa"))
	var q=Vector2i(t.x,t.y)
	var selected_tile=sim.tile(sim.selected)
	if not selected_tile.is_empty() and selected_tile.facility=="core" and selected_tile.life>0 and selected_tile.health>0 and absi(q.x-sim.selected.x)<=1 and absi(q.y-sim.selected.y)<=1:
		draw_colored_polygon(top,Color(.28,.9,.78,.19))
		outline(top,Color("#79ddc9"),2.0)
	var index=sim.order_index(q)
	if index>=0:
		var queued_color=Color("#7fdbba") if sim.jobs[index].type=="clear" else Color("#f0c082")
		draw_colored_polygon(top,Color(queued_color,.25))
		outline(top,queued_color,1.8)
		if zoom>=.65:
			var number=str(index+1)
			var point=c+Vector2(-7,-z-4)*zoom
			draw_string_outline(ThemeDB.fallback_font,point,number,HORIZONTAL_ALIGNMENT_LEFT,-1,13,3,Color("#203039"))
			draw_string(ThemeDB.fallback_font,point,number,HORIZONTAL_ALIGNMENT_LEFT,-1,13,queued_color)
	if q==sim.target:
		outline(top,Color("#ffdb88"),3.0)
	if dragging and q.x>=mini(start.x,hover.x) and q.x<=maxi(start.x,hover.x) and q.y>=mini(start.y,hover.y) and q.y<=maxi(start.y,hover.y):
		draw_colored_polygon(top,Color(.4,.8,.9,.35))
	if q==hover or q==sim.selected:outline(top,Color("#f0cb85"),2)
	if t.facility!="":draw_building(c,t)
	elif t.claimed and t.find=="relic":
		local_rect(c,Rect2(-7,-13,14,17),Color("#a79265"))
		local_rect(c,Rect2(-4,-10,8,3),Color("#efd59a"))
	elif t.camp and t.variant==2:
		local_rect(c,Rect2(-2,-16,4,16),Color("#395051"))
		local_rect(c,Rect2(-4,-18,8,7),Color("#e5b673"))
	elif t.depth>1 and t.variant==1:
		var p=c+Vector2(-11,-z)*zoom
		poly([p+Vector2(-5,0)*zoom,p+Vector2(0,-11)*zoom,p+Vector2(5,0)*zoom],Color("#839fab"))

func draw_building(c:Vector2,t:Dictionary):
	var kind=t.facility
	var ht=36.0 if kind=="home" else (20.0 if kind=="melter" or kind=="storage" else 30.0)
	var roof=Color("#35616a")
	var wall=Color("#83948c")
	if kind=="melter":roof=Color("#af8354")
	if kind=="storage":roof=Color("#92654e")
	if kind=="shelter":roof=Color("#896448")
	if kind=="core":roof=Color("#568c91") if t.life>0 else Color("#46595c")
	var a=c-Vector2(0,ht*zoom)
	var u=PackedVector2Array([a+Vector2(0,-10)*zoom,a+Vector2(22,0)*zoom,a+Vector2(0,10)*zoom,a+Vector2(-22,0)*zoom])
	var b=PackedVector2Array([c+Vector2(0,-10)*zoom,c+Vector2(22,0)*zoom,c+Vector2(0,10)*zoom,c+Vector2(-22,0)*zoom])
	poly([u[3],u[2],b[2],b[3]],wall.darkened(.12))
	poly([u[1],u[2],b[2],b[1]],wall.darkened(.36))
	draw_colored_polygon(u,roof)
	if kind=="home" or kind=="shelter":
		poly([u[3],u[0],u[1],a+Vector2(0,-18)*zoom],roof.lightened(.14))
		poly([u[1],u[2],u[3],a+Vector2(0,-18)*zoom],roof)
		local_rect(c,Rect2(-12,-23,6,9),Color("#f2c27b"))
		local_rect(c,Rect2(7,-19,6,7),Color("#d7b079"))
		local_rect(c,Rect2(-3,-12,7,16),Color("#233c45"))
	elif kind=="core":
		local_rect(a,Rect2(-6,-14,12,17),Color("#a7dfd0") if t.life>0 else Color("#526067"))
		local_rect(a,Rect2(-3,-10,6,10),Color("#e3ffc9") if t.life>0 else Color("#343d43"))
	elif kind=="melter":
		local_rect(a,Rect2(-8,-7,16,10),Color("#d8ac70"))
		local_rect(a,Rect2(3,-25,6,22),Color("#34464e"))
		for i in range(3):local_rect(a,Rect2(2+i*2,-31-i*6,4+i*2,3),Color(.8,.9,.95,.5-i*.13))
	else:
		local_rect(c,Rect2(-12,-11,8,10),Color("#d4a469"))
		local_rect(c,Rect2(5,-10,8,8),Color("#3e5056"))
	if t.depth>.1:draw_colored_polygon(u,Color(.8,.88,.96,.65))

func draw_agent():
	var p=project(sim.agent.pos)
	var t=sim.tile(Vector2i(Vector2(sim.agent.pos).round()))
	if not t.is_empty():p.y-=minf(t.depth,8)*2.3*zoom
	draw_rect(Rect2(p+Vector2(-9,0)*zoom,Vector2(18,4)*zoom),Color(.1,.2,.24,.5))
	local_rect(p,Rect2(-6,-19,12,13),Color("#a96f42"))
	local_rect(p,Rect2(-5,-18,9,10),Color("#dbad68"))
	local_rect(p,Rect2(-5,-30,10,11),Color("#755943"))
	local_rect(p,Rect2(-3,-27,6,6),Color("#d9b191"))
	local_rect(p,Rect2(-6,-31,12,4),Color("#486875"))
	local_rect(p,Rect2(-5,-7,4,8),Color("#253c49"))
	local_rect(p,Rect2(2,-7,4,8),Color("#253c49"))
	if sim.agent.carry>.1:local_rect(p,Rect2(-10,-19,6,12),Color("#b4c9d6"))
	else:
		draw_line(p+Vector2(6,-11)*zoom,p+Vector2(16,2)*zoom,Color("#b9915e"),2*zoom)
		local_rect(p,Rect2(13,-1,7,5),Color("#d6e1e8"))
	local_rect(p,Rect2(-14,8,28,3),Color("#2d4049"))
	local_rect(p,Rect2(-14,8,28*sim.agent.temp/100,3),Color("#8fd6b8"))

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color("#152831"))
	if sim==null:return
	for diag in range(sim.N*2-1):
		for x in range(maxi(0,diag-sim.N+1),mini(sim.N-1,diag)+1):
			draw_tile(sim.tile(Vector2i(x,diag-x)))
	draw_agent()
	if sim.weather!="Clear":
		var count=65 if sim.weather=="Blizzard" else 26
		for i in range(count):
			var x=fposmod(i*137.1+snow_time*18,size.x)
			var y=fposmod(i*67.9+snow_time*28,size.y)
			draw_rect(Rect2(x,y,2,2),Color(.8,.92,1,.4))
