extends SceneTree
const Sim=preload("res://simulation.gd")
var failures=0
func check(condition:bool,message:String):
	if condition:print("PASS: ",message)
	else:
		printerr("FAIL: ",message)
		failures+=1

func _initialize():
	if not OS.has_environment("SNOWREMOVER_TEST_SAVE"):
		OS.set_environment("SNOWREMOVER_TEST_SAVE","user://snowremover-smoke-test.json")
	var s=Sim.new()
	check(s.tiles.size()==1024,"Map 32x32")
	check(s.tile(Vector2i(13,10)).find=="relic","Fixed landmark")
	var p=Vector2i(6,4)
	s.segment=5
	check(s.order(p,p)==1,"Order one tile")
	for i in range(1000):s.tick(.05)
	check(s.cleared>0,"Snow cleared")
	check(s.water>=1,"Snow carried and melted")
	var money=s.money
	check(s.sell() and s.money>money,"Water sold")
	check(s.agent.temp>0,"Survival during initial work")
	s.weather="Blizzard"
	for i in range(650):s.snow_tick()
	check(s.tile(p).depth>.1 and not s.tile(p).owned,"Re-snow removes ownership")
	s.money=100
	check(s.upgrade("shovel") and s.shovel==2,"Equipment upgraded")
	var s2=Sim.new()
	var q=Vector2i(7,4)
	var t=s2.tile(q)
	t.depth=0.0
	t.owned=true
	s2.money=200
	check(s2.build(q,"core"),"Heat core installed")
	check(t.life==s2.CORE_LIFE and t.life/1440.0==12,"Heat core lasts 12 game days")
	s2.weather="Blizzard"
	s2.snow_tick()
	check(t.depth==0.0,"Heat core prevents snowfall")
	var surrounding_ok=true
	for y in range(q.y-1,q.y+2):
		for x in range(q.x-1,q.x+2):
			if not s2.protected_tile(Vector2i(x,y)):surrounding_ok=false
	check(surrounding_ok,"Heat core covers center and all eight surrounding tiles")
	check(not s2.protected_tile(q+Vector2i(2,0)),"Tile two steps away is unprotected")
	var adjacent=s2.tile(q+Vector2i(1,1))
	var existing_depth=adjacent.depth
	s2.snow_tick()
	check(adjacent.depth==existing_depth,"Core stops new snow without removing existing snow")
	t.life=0.0
	for i in range(650):s2.snow_tick()
	check(t.depth>.1 and t.health<100,"Expired device and facility wear")
	check(s2.save_game(),"Save created")
	var s3=Sim.new()
	check(s3.load_game(),"Save restored")
	check(s3.money==s2.money and is_equal_approx(s3.tile(q).depth,t.depth),"Tile and money persisted")
	check(s3.tile(q).life==0.0,"Expired cores stay expired on load")
	var legacy=JSON.parse_string(FileAccess.get_file_as_string(s2.save_path()))
	legacy.erase("core_life_limit")
	legacy.tiles[q.y*s2.N+q.x].life=1080.0
	var legacy_file=FileAccess.open(s2.save_path(),FileAccess.WRITE)
	legacy_file.store_string(JSON.stringify(legacy))
	legacy_file.close()
	var migrated=Sim.new()
	check(migrated.load_game() and migrated.tile(q).life==8640.0,"Existing core retains its remaining lifetime fraction")
	check(migrated.save_game() and migrated.load_game() and migrated.tile(q).life==8640.0,"Core migration does not repeat")
	s3.agent.pos=Vector2(20,20)
	s3.agent.temp=.01
	s3.tick(1.0)
	check(s3.dead,"Cold death")
	var easy=Sim.new()
	easy.segment=5
	easy.weather="Blizzard"
	var land=Vector2i(6,4)
	easy.tile(land).depth=0.0
	easy.tile(land).owned=true
	for i in range(20):easy.snow_tick()
	check(easy.tile(land).owned,"Brief blizzard does not immediately erase territory")
	for i in range(100):easy.snow_tick()
	check(not easy.tile(land).owned,"Prolonged blizzard adds meaningful snow")
	easy.minutes=1100.0
	easy.agent.pos=Vector2(easy.HOME)
	var food_before=easy.food
	var day_before=easy.day
	check(easy.skip_to_morning(),"Skip night to 08:00")
	check(easy.day==day_before+1 and easy.food==food_before-1 and easy.minutes>=480 and easy.minutes<482,"Skip preserves day and ration accounting")
	easy.money=100
	var refuge=Vector2i(10,10)
	easy.tile(refuge).depth=0.0
	easy.tile(refuge).owned=true
	check(easy.build(refuge,"shelter"),"Build shelter")
	easy.agent.pos=Vector2(refuge)
	easy.agent.temp=35.0
	easy.tick(1.0)
	check(easy.agent.temp>35,"Shelter restores warmth")
	var congested=Sim.new()
	congested.melt_input=congested.MELTER_CAPACITY
	congested.water=congested.capacity
	congested.agent.pos=Vector2(congested.MELTER)
	congested.agent.carry=congested.carry_limit()
	congested.order(Vector2i(6,4),Vector2i(6,4))
	congested.tick(.1)
	check(congested.agent.status.contains("Storage full") and congested.agent.pos==Vector2(congested.MELTER),"Full storage reports blockage without wandering")
	congested.sell()
	for i in range(120):congested.tick(.05)
	check(congested.agent.carry<congested.carry_limit(),"Selling water unblocks delivery")
	var expanded=Sim.new()
	expanded.money=300
	var melt_tile=Vector2i(12,10)
	var storage_tile=Vector2i(12,11)
	for pos in [melt_tile,storage_tile]:
		expanded.tile(pos).depth=0.0
		expanded.tile(pos).owned=true
	check(expanded.build(melt_tile,"melter"),"Build additional melter")
	check(expanded.active_melters==2 and expanded.melter_limit==100.0,"Additional melter doubles input capacity and throughput")
	check(expanded.build(storage_tile,"storage"),"Build additional storage")
	check(expanded.active_storages==2 and expanded.capacity==48.0,"Additional storage doubles capacity")
	expanded.agent.pos=Vector2(12,9)
	check(expanded.closest_melter()==melt_tile,"Nearest active melter selected")
	expanded.water=40.0
	expanded.tile(storage_tile).depth=0.4
	expanded.refresh_facilities()
	check(expanded.capacity==24.0 and expanded.water==40.0,"Snowed-in storage reduces capacity without destroying water")
	expanded.tile(storage_tile).depth=0.0
	expanded.refresh_facilities()
	check(expanded.capacity==48.0,"Cleared storage restored")
	var victory=Sim.new()
	for tile in victory.tiles:
		if not tile.camp:
			tile.depth=0.0
			tile.owned=true
			tile.ever_cleared=true
	check(victory.ever_cleared_count()==victory.GOAL_TILES,"Goal counts only frontier tiles")
	check(victory.check_goal() and victory.won,"All 988 tiles reclaimed triggers victory")
	var cold=Sim.new()
	cold.agent.pos=Vector2(15,15)
	cold.agent.temp=70
	cold.tick(10.0)
	check(cold.agent.temp<50,"Distant unheated work drains warmth noticeably")
	var routing=Sim.new()
	var far=Vector2i(12,8)
	var near=Vector2i(8,6)
	routing.tile(far).visible=true
	routing.tile(near).visible=true
	check(routing.order(far,far)==1 and routing.order(near,near)==1 and routing.jobs.size()==2,"Clicks append without replacing existing orders")
	routing.agent.pos=Vector2(8,5)
	routing.tick(.05)
	check(routing.target==far,"FIFO respects click order even if another tile is nearer")
	routing.agent.pos=Vector2(routing.MELTER)
	routing.agent.carry=1.0
	routing.haul(.05)
	check(routing.target==routing.INVALID and not routing.hauling,"Delivery temporarily interrupts active work")
	routing.tick(.05)
	check(routing.target==far,"Resume the original first work order after delivery")
	var full=Sim.new()
	check(full.order(Vector2i(10,5),Vector2i(6,12))==12 and full.jobs.size()==12,"Drag respects initial queue capacity")
	check(full.order_position(full.jobs[0])==Vector2i(10,5),"Drag begins in gesture direction")
	check(full.order(Vector2i(6,4),Vector2i(6,4))==0,"Full queue rejects new orders")
	check(full.upgrade("queue") and full.queue_limit()==20,"Queue upgrade adds eight slots")
	check(full.order(Vector2i(6,4),Vector2i(6,4))==1,"New slots accept more orders")
	var construction=Sim.new()
	var site=Vector2i(6,4)
	var next_site=Vector2i(7,4)
	construction.money=100
	construction.segment=5
	construction.tile(site).depth=.2
	check(construction.order(site,site)==1 and construction.queue_build(site,"storage"),"Construction may follow a queued clear order")
	check(construction.money==75 and construction.tile(site).facility=="","Construction reserves cost but doesn't build immediately")
	construction.order(next_site,next_site)
	check(construction.jobs[1].type=="build" and construction.order_position(construction.jobs[2])==next_site,"Clear, build and clear share one FIFO")
	for i in range(160):
		construction.tick(.05)
		if construction.tile(site).facility=="storage":break
	check(construction.tile(site).facility=="storage" and construction.money==75,"Worker reaches site and completes prepaid construction once")
	check(construction.order_position(construction.jobs[0])==next_site,"Next order is retained after construction")
	check(construction.queue_repair(site) and construction.money==63,"Repair shares queue and reserves cost")
	check(construction.cancel_order(1) and construction.money==75,"Cancel queued repair refunds reservation")
	construction.cancel()
	check(construction.jobs.is_empty(),"Cancel all clears orders")
	var persistence=Sim.new()
	persistence.money=100
	persistence.tile(site).depth=0.0
	persistence.tile(site).owned=true
	check(persistence.queue_build(site,"core"),"Queue core for persistence")
	persistence.jobs[0].progress=1.0
	check(persistence.save_game(true),"Autosave writes queued state")
	var restored=Sim.new()
	check(restored.load_game() and restored.jobs.size()==1 and restored.jobs[0].type=="build" and restored.jobs[0].kind=="core" and restored.jobs[0].progress==1.0 and restored.money==35,"Autosave restores order, progress and reserved coins")
	check(restored.cancel_order(0) and restored.money==100,"Restored cancellation refunds exactly once")
	restored.dead=true
	check(not restored.save_game(true),"Death does not overwrite the living autosave")
	check(restored.load_game() and not restored.dead and restored.jobs.size()==1,"Living autosave survives death")
	var old_save=JSON.parse_string(FileAccess.get_file_as_string(restored.save_path()))
	old_save.version=1
	old_save.erase("queue_level")
	old_save.jobs=[[6,4],[7,4]]
	old_save.target=[7,4]
	var old_file=FileAccess.open(restored.save_path(),FileAccess.WRITE)
	old_file.store_string(JSON.stringify(old_save))
	old_file.close()
	check(restored.load_game() and restored.jobs.size()==2 and restored.jobs[0].type=="clear" and restored.order_position(restored.jobs[0])==Vector2i(7,4) and restored.queue_level==1,"Legacy clear queue migrates with previous active tile first")
	var archaeology=Sim.new()
	var relic_pos=Vector2i(13,10)
	archaeology.tile(relic_pos).visible=true
	archaeology.tile(relic_pos).depth=.03
	archaeology.agent.pos=Vector2(relic_pos)
	archaeology.order(relic_pos,relic_pos)
	archaeology.tick(.05)
	check(archaeology.recovered_relics().has(relic_pos),"Relic recovered automatically on clearing")
	check(archaeology.build(relic_pos,"storage") and archaeology.recovered_relics().has(relic_pos),"Construction preserves recovered relic")
	check(archaeology.save_game() and archaeology.load_game() and archaeology.recovered_relics().has(relic_pos),"Archive reconstructed from saved tiles")
	print("Failures: ",failures)
	quit(failures)
