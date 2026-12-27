extends SceneTree
const Sim=preload("res://simulation.gd")
var failures=0
func check(condition:bool,message:String):
	if condition:print("PASS: ",message)
	else:
		printerr("FAIL: ",message)
		failures+=1

func _initialize():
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
	for i in range(20):s.snow_tick()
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
	s2.weather="Blizzard"
	s2.snow_tick()
	check(t.depth==0.0,"Heat core prevents snowfall")
	t.life=0.0
	for i in range(20):s2.snow_tick()
	check(t.depth>.1 and t.health<100,"Expired device and facility wear")
	check(s2.save_game(),"Save created")
	var s3=Sim.new()
	check(s3.load_game(),"Save restored")
	check(s3.money==s2.money and is_equal_approx(s3.tile(q).depth,t.depth),"Tile and money persisted")
	s3.agent.pos=Vector2(20,20)
	s3.agent.temp=.01
	s3.tick(1.0)
	check(s3.dead,"Cold death")
	print("Failures: ",failures)
	quit(failures)
