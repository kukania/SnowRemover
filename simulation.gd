extends RefCounted

const N = 32
const HOME = Vector2i(4,4)
const MELTER = Vector2i(3,4)
const INVALID = Vector2i(-1,-1)
const EPS = 0.025
const SAVE = "user://snowremover.json"
var seed_value = 20261227
var tiles: Array = []
var rng = RandomNumberGenerator.new()
var agent: Dictionary
var jobs: Array[Vector2i] = []
var target = INVALID
var selected = INVALID
var day = 1
var minutes = 480.0
var weather = "Clear"
var segment = -1
var snow_timer = 0.0
var money = 20
var food = 5
var water = 0.0
var melt_input = 0.0
var capacity = 12.0
var shovel = 1
var cart = 1
var coat = 1
var finds = 0
var cleared = 0
var dead = false
var logs: Array[String] = []

func _init():
	new_game()

func new_game(s: int = 20261227):
	seed_value = s
	rng.seed = s
	tiles.clear()
	jobs.clear()
	logs.clear()
	agent = {"pos":Vector2(HOME),"carry":0.0,"temp":100.0,"status":"Awaiting orders"}
	target=INVALID
	selected=INVALID
	day=1
	minutes=480.0
	weather="Clear"
	segment=-1
	snow_timer=0.0
	money=20
	food=5
	water=0.0
	melt_input=0.0
	shovel=1
	cart=1
	coat=1
	finds=0
	cleared=0
	dead=false
	for y in range(N):
		for x in range(N):
			var p=Vector2i(x,y)
			var camp=x<=5 and y<=5
			var depth=0.0 if camp else float(rng.randi_range(2,4)+mini(4,maxi(0,x+y-10)/8))
			var find=""
			if not camp and rng.randf()<0.075: find="cache"
			if p==Vector2i(13,10): find="relic"
			var facility=""
			if p==HOME: facility="home"
			if p==MELTER: facility="melter"
			if p==Vector2i(4,3): facility="storage"
			tiles.append({"x":x,"y":y,"camp":camp,"depth":depth,"pile":0.0,"visible":x+y<=15 and x<=11 and y<=11,"owned":false,"find":find,"claimed":false,"facility":facility,"health":100.0,"life":0.0,"variant":rng.randi_range(0,9)})
	record("The king's proclamation opens the snowfields.")
	record("Clear a tile, carry snow to the melter, and sell water.")

func record(msg:String):
	logs.push_front(msg)
	if logs.size()>9: logs.pop_back()

func valid(p:Vector2i)->bool:
	return p.x>=0 and p.y>=0 and p.x<N and p.y<N

func tile(p:Vector2i)->Dictionary:
	return tiles[p.y*N+p.x] if valid(p) else {}

func reveal(p:Vector2i,r:int):
	for y in range(p.y-r,p.y+r+1):
		for x in range(p.x-r,p.x+r+1):
			var q=Vector2i(x,y)
			if valid(q) and abs(x-p.x)+abs(y-p.y)<=r: tile(q).visible=true

func order(a:Vector2i,b:Vector2i,append:bool=false)->int:
	if dead: return 0
	if not append:
		jobs.clear()
		target=INVALID
	var pending:Array[Vector2i]=[]
	for y in range(maxi(0,mini(a.y,b.y)),mini(N-1,maxi(a.y,b.y))+1):
		for x in range(maxi(0,mini(a.x,b.x)),mini(N-1,maxi(a.x,b.x))+1):
			var p=Vector2i(x,y)
			var t=tile(p)
			if t.visible and not t.camp and (t.depth>EPS or t.pile>EPS) and not jobs.has(p): pending.append(p)
	var here=Vector2i(Vector2(agent.pos).round())
	pending.sort_custom(func(p,q):return p.distance_squared_to(here)<q.distance_squared_to(here))
	for p in pending: jobs.append(p)
	if pending.size()>0: record("Assigned %d snow tiles." % pending.size())
	return pending.size()

func cancel():
	jobs.clear()
	target=INVALID
	record("Work orders cleared.")

func carry_limit()->float:
	return 4.0+3.0*(cart-1)

func move_to(p:Vector2i,dt:float)->bool:
	var pos:Vector2=agent.pos
	var goal=Vector2(p)
	var next=goal
	if absf(pos.x-goal.x)>0.03 and absf(pos.y-goal.y)>0.03: next=Vector2(goal.x,pos.y)
	agent.pos=pos.move_toward(next,2.0*dt)
	reveal(Vector2i(Vector2(agent.pos).round()),2)
	return agent.pos.distance_to(goal)<0.03

func warm(p:Vector2i)->bool:
	if valid(p) and tile(p).camp: return true
	for y in range(maxi(0,p.y-1),mini(N,p.y+2)):
		for x in range(maxi(0,p.x-1),mini(N,p.x+2)):
			var t=tile(Vector2i(x,y))
			if t.facility=="shelter" and t.depth<=EPS and t.health>0: return true
	return false

func protected_tile(p:Vector2i)->bool:
	for y in range(maxi(0,p.y-2),mini(N,p.y+3)):
		for x in range(maxi(0,p.x-2),mini(N,p.x+3)):
			var t=tile(Vector2i(x,y))
			if t.facility=="core" and t.life>0 and t.health>0 and Vector2i(x,y).distance_to(p)<=2.05: return true
	return false

func tick(dt:float):
	if dead:return
	minutes+=dt*2.0
	if minutes>=1440.0:
		day+=1
		minutes-=1440.0
		food=maxi(0,food-1)
		record("Day %d begins."%day)
		if food==0:record("Rations exhausted. Buy food.")
	var seg=day*4+int(minutes/360.0)
	if seg!=segment:
		segment=seg
		var next_weather=["Clear","Clear","Light snow","Snow","Blizzard"][(day+int(minutes/360.0))%5]
		if next_weather!=weather:
			weather=next_weather
			record("Weather: "+weather)
	snow_timer+=dt
	while snow_timer>=1:
		snow_timer-=1
		snow_tick()
	if melt_input>0 and water<capacity:
		var amount=minf(melt_input,minf(dt*0.65,(capacity-water)*2))
		melt_input-=amount
		water+=amount/2
	var here=Vector2i(Vector2(agent.pos).round())
	if warm(here): agent.temp=minf(100,agent.temp+8*dt)
	else:
		var severity=.48+maxf(0,(here.x+here.y-10)*.045)
		if weather=="Blizzard":severity*=2.1
		elif weather=="Snow":severity*=1.3
		agent.temp=maxf(0,agent.temp-severity*dt/(1+.75*(coat-1)))
	if agent.temp<=0:
		dead=true
		agent.status="Lost to the cold"
		record("The pioneer died. Load or start a new game.")
		return
	if minutes<480 or minutes>=1080:
		if agent.carry>EPS:haul(dt)
		elif move_to(HOME,dt):agent.status="Resting"
		else:agent.status="Returning to camp"
		return
	if target==INVALID:
		while not jobs.is_empty():
			var p=jobs[0]
			var t=tile(p)
			if t.depth>EPS or t.pile>EPS:
				target=p
				break
			jobs.pop_front()
	if agent.carry>=carry_limit()-EPS or (target==INVALID and agent.carry>EPS):
		haul(dt)
		return
	if target==INVALID:
		agent.status="Awaiting orders"
		return
	if not move_to(target,dt):
		agent.status="Walking"
		return
	var t=tile(target)
	if t.pile>EPS:
		var amount=minf(t.pile,carry_limit()-agent.carry)
		t.pile-=amount
		agent.carry+=amount
		if agent.carry>=carry_limit()-EPS:return
	if t.depth>EPS:
		agent.status="Clearing snow"
		var removed=minf(t.depth,dt*(.85+.6*(shovel-1)))
		t.depth-=removed
		t.pile+=removed
		if t.depth<=EPS:
			t.pile+=t.depth
			t.depth=0.0
			t.owned=true
			cleared+=1
			reveal(target,3)
			if not t.claimed and t.find!="":
				t.claimed=true
				finds+=1
				if t.find=="relic":record("Ancient archive fragment discovered beneath the ice.")
				else:
					money+=6
					record("Buried supply cache: +6 coins.")
		return
	if t.pile>EPS:return
	jobs.erase(target)
	target=INVALID
	agent.status="Work complete"

func haul(dt:float):
	agent.status="Carrying snow"
	if not move_to(MELTER,dt):return
	var amount=minf(agent.carry,30.0-melt_input)
	if amount>EPS:
		melt_input+=amount
		agent.carry-=amount
		if agent.carry<EPS:agent.carry=0.0
	else:agent.status="Melter full: sell water"

func snow_tick():
	var base=0.0
	match weather:
		"Light snow":base=.003
		"Snow":base=.009
		"Blizzard":base=.03
	for t in tiles:
		if t.camp:continue
		if t.facility=="core":t.life=maxf(0,t.life-2)
		if base>0 and not protected_tile(Vector2i(t.x,t.y)):
			t.depth=minf(8,t.depth+base*(1+maxf(0,(t.x+t.y-10)*.035)))
			if t.depth>.1:t.owned=false
		if t.facility!="" and t.depth>.1:t.health=maxf(0,t.health-.15)

func sell()->bool:
	var amount=floori(water)
	if amount<1 or dead:return false
	water-=amount
	money+=amount*5
	record("Exported %d water: +%d coins."%[amount,amount*5])
	return true

func upgrade(kind:String)->bool:
	if dead:return false
	var price=0
	match kind:
		"shovel":price=30*shovel
		"cart":price=24*cart
		"coat":price=28*coat
		"food":price=8
		_:return false
	if money<price:return false
	money-=price
	match kind:
		"shovel":shovel+=1
		"cart":cart+=1
		"coat":coat+=1
		"food":food+=3
	record("Purchased "+kind+".")
	return true

func build(p:Vector2i,kind:String)->bool:
	if dead or not valid(p):return false
	var t=tile(p)
	var cost=35 if kind=="shelter" else 65
	if not t.owned or t.depth>EPS or t.facility!="" or money<cost:return false
	money-=cost
	t.facility=kind
	t.health=100.0
	t.life=2160.0 if kind=="core" else 0.0
	record("Built "+kind+".")
	return true

func repair(p:Vector2i)->bool:
	if dead or not valid(p):return false
	var t=tile(p)
	if t.camp or t.facility=="" or t.depth>EPS or money<12:return false
	money-=12
	t.health=100.0
	if t.facility=="core":t.life=2160.0
	record("Facility repaired.")
	return true

func owned_count()->int:
	var count=0
	for t in tiles:
		if t.owned:count+=1
	return count

func save_path()->String:
	return OS.get_environment("SNOWREMOVER_TEST_SAVE") if OS.has_environment("SNOWREMOVER_TEST_SAVE") else SAVE

func save_game()->bool:
	var q=[]
	for p in jobs:q.append([p.x,p.y])
	var data={"version":1,"seed":seed_value,"tiles":tiles,"day":day,"minutes":minutes,"weather":weather,"segment":segment,"money":money,"food":food,"water":water,"melt_input":melt_input,"shovel":shovel,"cart":cart,"coat":coat,"finds":finds,"cleared":cleared,"dead":dead,"pos":[agent.pos.x,agent.pos.y],"carry":agent.carry,"temp":agent.temp,"status":agent.status,"jobs":q,"target":[target.x,target.y]}
	var f=FileAccess.open(save_path(),FileAccess.WRITE)
	if f==null:return false
	f.store_string(JSON.stringify(data))
	f.close()
	record("Game saved.")
	return true

func load_game()->bool:
	if not FileAccess.file_exists(save_path()):
		record("No save found.")
		return false
	var d=JSON.parse_string(FileAccess.get_file_as_string(save_path()))
	if not d is Dictionary or d.get("version")!=1 or d.get("tiles",[]).size()!=N*N:
		record("Invalid save.")
		return false
	new_game(int(d.seed))
	tiles=d.tiles
	day=int(d.day)
	minutes=float(d.minutes)
	weather=d.weather
	segment=int(d.segment)
	money=int(d.money)
	food=int(d.food)
	water=float(d.water)
	melt_input=float(d.melt_input)
	shovel=int(d.shovel)
	cart=int(d.cart)
	coat=int(d.coat)
	finds=int(d.finds)
	cleared=int(d.cleared)
	dead=bool(d.dead)
	agent={"pos":Vector2(d.pos[0],d.pos[1]),"carry":float(d.carry),"temp":float(d.temp),"status":d.status}
	for p in d.jobs:jobs.append(Vector2i(p[0],p[1]))
	target=Vector2i(d.target[0],d.target[1])
	record("Save restored.")
	return true
