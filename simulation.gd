extends RefCounted

const N = 32
const HOME = Vector2i(4,4)
const MELTER = Vector2i(3,4)
const INVALID = Vector2i(-1,-1)
const EPS = 0.025
const MELTER_CAPACITY = 50.0
const STORAGE_CAPACITY = 24.0
const CORE_LIFE = 17280.0 # 12 in-game days for the full-map prototype goal.
const GOAL_TILES = N*N-36
const MOVE_SPEED = 3.8
const CLEAR_SPEED = 2.6
const CLEAR_UPGRADE = 1.2
const MELT_SPEED = 2.2
const MORNING = 480.0
const EVENING = 1080.0
const SAVE = "user://snowremover.json"
const BASE_QUEUE_LIMIT = 12
const QUEUE_INCREMENT = 8
const BUILD_SECONDS = 2.0
const BUILD_COSTS = {"shelter":35,"core":65,"melter":40,"storage":25}
var seed_value = 20261227
var tiles: Array = []
var rng = RandomNumberGenerator.new()
var agent: Dictionary
var jobs: Array[Dictionary] = []
var queue_level = 1
var target = INVALID
var selected = INVALID
var day = 1
var minutes = 480.0
var weather = "Clear"
var segment = -1
var snow_timer = 0.0
var money = 50
var food = 8
var water = 0.0
var melt_input = 0.0
var capacity = STORAGE_CAPACITY
var melter_limit = MELTER_CAPACITY
var active_melters = 1
var active_storages = 1
var won = false
var shovel = 1
var cart = 1
var coat = 1
var finds = 0
var cleared = 0
var dead = false
var hauling = false
var recovering = false
var logs: Array[String] = []

func _init():
	new_game()

func new_game(s: int = 20261227):
	seed_value = s
	rng.seed = s
	tiles.clear()
	jobs.clear()
	queue_level=1
	logs.clear()
	agent = {"pos":Vector2(HOME),"carry":0.0,"temp":100.0,"status":"Awaiting orders"}
	target=INVALID
	selected=INVALID
	day=1
	minutes=480.0
	weather="Clear"
	segment=-1
	snow_timer=0.0
	money=50
	food=8
	hauling=false
	recovering=false
	water=0.0
	melt_input=0.0
	capacity=STORAGE_CAPACITY
	melter_limit=MELTER_CAPACITY
	active_melters=1
	active_storages=1
	won=false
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
			var depth=0.0 if camp else float(rng.randi_range(1,3)+mini(3,maxi(0,x+y-10)/10))
			var find=""
			if not camp and rng.randf()<0.075: find="cache"
			if p==Vector2i(13,10): find="relic"
			var facility=""
			if p==HOME: facility="home"
			if p==MELTER: facility="melter"
			if p==Vector2i(4,3): facility="storage"
			tiles.append({"x":x,"y":y,"camp":camp,"depth":depth,"pile":0.0,"visible":x+y<=15 and x<=11 and y<=11,"owned":false,"ever_cleared":false,"find":find,"claimed":false,"facility":facility,"health":100.0,"life":0.0,"variant":rng.randi_range(0,9)})
	refresh_facilities()
	record("Goal: reclaim every one of the %d frontier tiles at the same time."%GOAL_TILES)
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

func queue_limit()->int:
	return BASE_QUEUE_LIMIT+(queue_level-1)*QUEUE_INCREMENT

func queue_upgrade_cost()->int:
	return 40*queue_level

func order_position(job:Dictionary)->Vector2i:
	return Vector2i(int(job.x),int(job.y))

func order_index(p:Vector2i,kind:String="")->int:
	for i in range(jobs.size()):
		if order_position(jobs[i])==p and (kind=="" or jobs[i].type==kind):
			return i
	return -1

func order_text(job:Dictionary)->String:
	var action="Clear snow" if job.type=="clear" else ("Repair" if job.type=="repair" else "Build "+str(job.kind))
	return "%s (%d,%d)"%[action,job.x,job.y]

func make_order(p:Vector2i,type:String,kind:String="",paid:int=0)->Dictionary:
	return {"x":p.x,"y":p.y,"type":type,"kind":kind,"paid":paid,"progress":0.0}

func order(a:Vector2i,b:Vector2i,_append:bool=true)->int:
	if dead:return 0
	var pending:Array[Vector2i]=[]
	var start=Vector2i(clampi(a.x,0,N-1),clampi(a.y,0,N-1))
	var finish=Vector2i(clampi(b.x,0,N-1),clampi(b.y,0,N-1))
	var dx=1 if finish.x>=start.x else -1
	var dy=1 if finish.y>=start.y else -1
	# A drag enqueues rows in the gesture direction; individual clicks append FIFO.
	for y in range(start.y,finish.y+dy,dy):
		for x in range(start.x,finish.x+dx,dx):
			var p=Vector2i(x,y)
			var t=tile(p)
			if t.visible and not t.camp and (t.depth>EPS or t.pile>EPS) and order_index(p,"clear")==-1:
				pending.append(p)
	var accepted=mini(pending.size(),maxi(0,queue_limit()-jobs.size()))
	for i in range(accepted):jobs.append(make_order(pending[i],"clear"))
	if accepted>0:record("Queued %d clear orders."%accepted)
	if accepted<pending.size():record("Queue full. Upgrade capacity or wait.")
	return accepted

func can_queue_build(p:Vector2i,kind:String)->bool:
	if dead or not valid(p) or not BUILD_COSTS.has(kind) or jobs.size()>=queue_limit():return false
	var t=tile(p)
	return t.visible and not t.camp and t.facility=="" and order_index(p,"build")==-1 and (t.owned or order_index(p,"clear")!=-1) and money>=int(BUILD_COSTS[kind])

func queue_build(p:Vector2i,kind:String)->bool:
	if not can_queue_build(p,kind):return false
	var cost=int(BUILD_COSTS[kind])
	money-=cost
	jobs.append(make_order(p,"build",kind,cost))
	record("Queued "+kind+" construction.")
	return true

func can_queue_repair(p:Vector2i)->bool:
	if dead or not valid(p) or jobs.size()>=queue_limit():return false
	var t=tile(p)
	return t.visible and not t.camp and t.facility!="" and order_index(p,"repair")==-1 and (t.depth<=EPS or order_index(p,"clear")!=-1) and money>=12

func queue_repair(p:Vector2i)->bool:
	if not can_queue_repair(p):return false
	money-=12
	jobs.append(make_order(p,"repair","",12))
	record("Queued facility repair.")
	return true

func cancel_order(index:int)->bool:
	if index<0 or index>=jobs.size():return false
	money+=int(jobs[index].paid)
	jobs.remove_at(index)
	if index==0:target=INVALID
	record("Order cancelled. Reserved coins refunded.")
	return true

func cancel():
	for job in jobs:money+=int(job.paid)
	jobs.clear()
	target=INVALID
	record("Work queue cleared. Reserved coins refunded.")

func recovered_relics()->Array[Vector2i]:
	var result:Array[Vector2i]=[]
	for t in tiles:
		if t.claimed and t.find=="relic":
			result.append(Vector2i(t.x,t.y))
	return result

func carry_limit()->float:
	return 8.0+4.0*(cart-1)

func move_to(p:Vector2i,dt:float)->bool:
	var pos:Vector2=agent.pos
	var goal=Vector2(p)
	var next=goal
	if absf(pos.x-goal.x)>0.03 and absf(pos.y-goal.y)>0.03: next=Vector2(goal.x,pos.y)
	agent.pos=pos.move_toward(next,MOVE_SPEED*dt)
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
	for y in range(maxi(0,p.y-1),mini(N,p.y+2)):
		for x in range(maxi(0,p.x-1),mini(N,p.x+2)):
			var t=tile(Vector2i(x,y))
			if t.facility=="core" and t.life>0 and t.health>0: return true
	return false

func operational(t:Dictionary)->bool:
	return t.get("facility","")!="" and (t.camp or (t.depth<=.1 and t.health>0))

func refresh_facilities():
	active_melters=0
	active_storages=0
	for t in tiles:
		if not operational(t):continue
		if t.facility=="melter":active_melters+=1
		elif t.facility=="storage":active_storages+=1
	melter_limit=MELTER_CAPACITY*active_melters
	capacity=STORAGE_CAPACITY*active_storages

func closest_melter()->Vector2i:
	var here=Vector2i(Vector2(agent.pos).round())
	var best=MELTER
	var distance=here.distance_squared_to(MELTER)
	for t in tiles:
		if t.facility!="melter" or not operational(t):continue
		var p=Vector2i(t.x,t.y)
		var d=here.distance_squared_to(p)
		if d<distance:
			best=p
			distance=d
	return best

func ever_cleared_count()->int:
	var count=0
	for t in tiles:
		if not t.camp and t.get("ever_cleared",false):count+=1
	return count

func check_goal()->bool:
	if not won and owned_count()>=GOAL_TILES:
		won=true
		record("VICTORY: All frontier tiles have been cleared and reclaimed!")
	return won

func is_night()->bool:
	return minutes<MORNING or minutes>=EVENING

func minutes_to_morning()->int:
	return ceili(MORNING-minutes if minutes<MORNING else 1440.0-minutes+MORNING) if is_night() else 0

func nearest_warmth()->Vector2i:
	var here=Vector2i(Vector2(agent.pos).round())
	var best=HOME
	var distance=here.distance_squared_to(HOME)
	for t in tiles:
		if t.facility=="shelter" and t.depth<=EPS and t.health>0:
			var p=Vector2i(t.x,t.y)
			var d=here.distance_squared_to(p)
			if d<distance:
				distance=d
				best=p
	return best

func skip_to_morning()->bool:
	if dead or not is_night():return false
	# Advance the actual night simulation: weather, storage, rations, and warmth still change.
	var safety=0
	while is_night() and not dead and safety<1500:
		var remaining=float(minutes_to_morning())
		tick(minf(1.0,maxf(.01,remaining/2.0)))
		safety+=1
	if not dead:
		record("Morning reached. Queued work resumes.")
	return not dead and not is_night()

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
		var amount=minf(melt_input,minf(dt*MELT_SPEED*active_melters,(capacity-water)*2))
		melt_input-=amount
		water+=amount/2
	var here=Vector2i(Vector2(agent.pos).round())
	if warm(here): agent.temp=minf(100,agent.temp+8*dt)
	else:
		var severity=.85+maxf(0,(here.x+here.y-10)*.08)
		if weather=="Blizzard":severity*=2.1
		elif weather=="Snow":severity*=1.3
		agent.temp=maxf(0,agent.temp-severity*dt/(1+.5*(coat-1)))
	if agent.temp<=0:
		dead=true
		agent.status="Lost to the cold"
		record("The pioneer died. Load or start a new game.")
		return
	if is_night():
		target=INVALID
		# Never strand the pioneer at a full melter overnight; undelivered cargo stays in the cart.
		if agent.carry>EPS and melt_input<melter_limit-EPS and not recovering:
			haul(dt)
		elif move_to(HOME,dt):
			agent.status="Resting (work resumes at 08:00)"
		else:agent.status="Returning to camp for the night"
		return
	# Safer prototype: retreat before freezing, then resume the pending assignment.
	if agent.temp<=28.0:recovering=true
	if recovering:
		target=INVALID
		if agent.temp>=85.0:
			recovering=false
			record("Warm again. Resuming queued work.")
		else:
			var refuge=nearest_warmth()
			var at_refuge=move_to(refuge,dt)
			agent.status="Warming at shelter/camp" if at_refuge else "Cold: returning to shelter/camp"
			return
	# The head is never reordered, including after delivery or recovery.
	target=order_position(jobs[0]) if not jobs.is_empty() else INVALID
	if agent.carry>=carry_limit()-EPS or (target==INVALID and agent.carry>EPS):hauling=true
	if hauling and agent.carry>EPS:
		haul(dt)
		return
	if target==INVALID:
		agent.status="No queued work: drag snow tiles"
		return
	if not move_to(target,dt):
		agent.status="Walking"
		return
	var t=tile(target)
	var job:Dictionary=jobs[0]
	# Snow may have returned since a construction/repair order was placed.
	if not work_snow(t,dt):return
	if job.type=="clear":
		jobs.pop_front()
		target=INVALID
		agent.status="Work complete"
		return
	agent.status="Building "+str(job.kind) if job.type=="build" else "Repairing facility"
	job.progress=float(job.progress)+dt
	if float(job.progress)<BUILD_SECONDS:return
	var completed=build(target,job.kind,true) if job.type=="build" else repair(target,true)
	if not completed:
		money+=int(job.paid)
		record("Construction impossible. Reserved coins refunded.")
	jobs.pop_front()
	target=INVALID

func work_snow(t:Dictionary,dt:float)->bool:
	if t.pile>EPS:
		var amount=minf(t.pile,carry_limit()-agent.carry)
		t.pile-=amount
		agent.carry+=amount
		if agent.carry>=carry_limit()-EPS:
			return false
	if t.depth>EPS:
		agent.status="Clearing snow"
		var removed=minf(t.depth,dt*(CLEAR_SPEED+CLEAR_UPGRADE*(shovel-1)))
		t.depth-=removed
		t.pile+=removed
		if t.depth<=EPS:
			t.pile+=t.depth
			t.depth=0.0
			t.owned=true
			t.ever_cleared=true
			cleared+=1
			refresh_facilities()
			check_goal()
			reveal(target,3)
			if not t.claimed and t.find!="":
				t.claimed=true
				finds+=1
				if t.find=="relic":record("Ancient archive fragment recovered. Open Archive to read it.")
				else:
					money+=6
					record("Buried supply cache: +6 coins.")
		return false
	return t.pile<=EPS

func haul(dt:float):
	target=INVALID
	hauling=true
	agent.status="Carrying snow to melter"
	if not move_to(closest_melter(),dt):return
	var amount=minf(agent.carry,melter_limit-melt_input)
	if amount>EPS:
		melt_input+=amount
		agent.carry-=amount
	if agent.carry<EPS:
		agent.carry=0.0
		hauling=false
		agent.status="Snow delivered"
	elif water>=capacity-EPS:
		agent.status="Storage full: sell water to resume"
	else:
		agent.status="Waiting for melter input space"

func snow_tick():
	var base=0.0
	match weather:
		"Light snow":base=.00030
		"Snow":base=.00070
		"Blizzard":base=.00200
	# Build the active protection mask once per tick rather than scanning neighbors for every tile.
	var protected={}
	for t in tiles:
		if t.facility!="core":continue
		t.life=maxf(0,t.life-2)
		if t.life<=0 or t.health<=0:continue
		var center=Vector2i(t.x,t.y)
		for y in range(maxi(0,center.y-1),mini(N,center.y+2)):
			for x in range(maxi(0,center.x-1),mini(N,center.x+2)):
				var p=Vector2i(x,y)
				protected[p]=true
	for t in tiles:
		if t.camp:continue
		if base>0 and not protected.has(Vector2i(t.x,t.y)):
			t.depth=minf(8,t.depth+base*(1+maxf(0,(t.x+t.y-10)*.035)))
			if t.depth>.1:t.owned=false
		if t.facility!="" and t.depth>.1:t.health=maxf(0,t.health-.15)
	refresh_facilities()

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
		"queue":price=queue_upgrade_cost()
		_:return false
	if money<price:return false
	money-=price
	match kind:
		"shovel":shovel+=1
		"cart":cart+=1
		"coat":coat+=1
		"food":food+=3
		"queue":queue_level+=1
	record("Purchased "+kind+".")
	return true

func build(p:Vector2i,kind:String,prepaid:bool=false)->bool:
	if dead or not valid(p):return false
	var t=tile(p)
	if not BUILD_COSTS.has(kind):return false
	var cost=int(BUILD_COSTS[kind])
	if not t.owned or t.depth>EPS or t.facility!="" or (not prepaid and money<cost):return false
	if not prepaid:money-=cost
	t.facility=kind
	t.health=100.0
	t.life=CORE_LIFE if kind=="core" else 0.0
	refresh_facilities()
	record("Built "+kind+".")
	return true

func repair(p:Vector2i,prepaid:bool=false)->bool:
	if dead or not valid(p):return false
	var t=tile(p)
	if t.camp or t.facility=="" or t.depth>EPS or (not prepaid and money<12):return false
	if not prepaid:money-=12
	t.health=100.0
	if t.facility=="core":t.life=CORE_LIFE
	refresh_facilities()
	record("Facility repaired.")
	return true

func owned_count()->int:
	var count=0
	for t in tiles:
		if t.owned:count+=1
	return count

func save_path()->String:
	return OS.get_environment("SNOWREMOVER_TEST_SAVE") if OS.has_environment("SNOWREMOVER_TEST_SAVE") else SAVE

func save_game(automatic:bool=false)->bool:
	if automatic and dead:return false
	var data={"version":2,"core_life_limit":CORE_LIFE,"seed":seed_value,"tiles":tiles,"day":day,"minutes":minutes,"weather":weather,"segment":segment,"snow_timer":snow_timer,"money":money,"food":food,"water":water,"melt_input":melt_input,"shovel":shovel,"cart":cart,"coat":coat,"queue_level":queue_level,"finds":finds,"cleared":cleared,"won":won,"dead":dead,"pos":[agent.pos.x,agent.pos.y],"carry":agent.carry,"temp":agent.temp,"status":agent.status,"hauling":hauling,"recovering":recovering,"jobs":jobs,"target":[target.x,target.y]}
	# Write a temporary file first. A failed write never truncates the existing save.
	var temp_path=save_path()+".tmp"
	var f=FileAccess.open(temp_path,FileAccess.WRITE)
	if f==null:return false
	f.store_string(JSON.stringify(data))
	f.flush()
	var write_error=f.get_error()
	f.close()
	if write_error!=OK:return false
	if DirAccess.rename_absolute(temp_path,save_path())!=OK:return false
	if not automatic:record("Game saved.")
	return true

func load_game()->bool:
	if not FileAccess.file_exists(save_path()):
		record("No save found.")
		return false
	var d=JSON.parse_string(FileAccess.get_file_as_string(save_path()))
	if not d is Dictionary or not (int(d.get("version",0)) in [1,2]) or d.get("tiles",[]).size()!=N*N:
		record("Invalid save.")
		return false
	new_game(int(d.seed))
	tiles=d.tiles
	for t in tiles:
		if not t.has("ever_cleared"):t.ever_cleared=bool(t.get("owned",false))
		if t.facility=="core":
			var previous_limit=maxf(1.0,float(d.get("core_life_limit",2160.0)))
			t.life=clampf(float(t.life)*CORE_LIFE/previous_limit,0.0,CORE_LIFE)
	refresh_facilities()
	won=bool(d.get("won",false))
	day=int(d.day)
	minutes=float(d.minutes)
	weather=d.weather
	segment=int(d.segment)
	snow_timer=float(d.get("snow_timer",0.0))
	money=int(d.money)
	food=int(d.food)
	water=float(d.water)
	melt_input=float(d.melt_input)
	shovel=int(d.shovel)
	cart=int(d.cart)
	coat=int(d.coat)
	queue_level=maxi(1,int(d.get("queue_level",1)))
	finds=int(d.finds)
	cleared=int(d.cleared)
	dead=bool(d.dead)
	hauling=bool(d.get("hauling",false))
	recovering=bool(d.get("recovering",false))
	agent={"pos":Vector2(d.pos[0],d.pos[1]),"carry":float(d.carry),"temp":float(d.temp),"status":d.status}
	if int(d.version)==1:
		var old_target=Vector2i(d.target[0],d.target[1])
		for p in d.jobs:
			var pos=Vector2i(p[0],p[1])
			if not valid(pos):continue
			var job=make_order(pos,"clear")
			if pos==old_target:jobs.push_front(job)
			else:jobs.append(job)
	else:
		for job in d.jobs:
			if job is Dictionary and valid(order_position(job)) and job.type in ["clear","build","repair"]:
				jobs.append(job)
	target=INVALID
	record("Save restored.")
	return true
