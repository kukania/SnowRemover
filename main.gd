extends Control
const Sim=preload("res://simulation.gd")
const View=preload("res://world_view.gd")
var sim=Sim.new()
var view
var rate=0.0
var accumulator=0.0
var mode="work"
var clock:Label
var resources:Label
var worker:Label
var tile_info:Label
var journal:Label
var hint:Label
var trade:Button
var food_btn:Button
var shovel_btn:Button
var cart_btn:Button
var coat_btn:Button
var shelter_btn:Button
var core_btn:Button
var repair_btn:Button
var speed_buttons:Array[Button]=[]
var overlay:PanelContainer

func style(bg:Color,border:Color)->StyleBoxFlat:
	var s=StyleBoxFlat.new()
	s.bg_color=bg
	s.border_color=border
	s.set_border_width_all(1)
	s.set_corner_radius_all(7)
	s.content_margin_left=10
	s.content_margin_right=10
	s.content_margin_top=7
	s.content_margin_bottom=7
	return s

func label(txt:String,font_size:int=15,color:Color=Color("#d9e6e7"))->Label:
	var l=Label.new()
	l.text=txt
	l.add_theme_font_size_override("font_size",font_size)
	l.add_theme_color_override("font_color",color)
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	return l

func btn(txt:String,callback:Callable)->Button:
	var b=Button.new()
	b.text=txt
	b.custom_minimum_size.y=33
	b.add_theme_stylebox_override("normal",style(Color("#263e49"),Color("#3e5963")))
	b.add_theme_stylebox_override("hover",style(Color("#365965"),Color("#83b7b4")))
	b.add_theme_stylebox_override("pressed",style(Color("#46766f"),Color("#a0cbbc")))
	b.add_theme_stylebox_override("disabled",style(Color("#20313b"),Color("#2b414a")))
	b.add_theme_color_override("font_color",Color("#ebefec"))
	b.add_theme_color_override("font_disabled_color",Color("#77929b"))
	b.pressed.connect(callback)
	return b

func section(parent:Node,title_value:String)->VBoxContainer:
	var p=PanelContainer.new()
	p.add_theme_stylebox_override("panel",style(Color("#1b313c"),Color("#35505a")))
	parent.add_child(p)
	var v=VBoxContainer.new()
	v.add_theme_constant_override("separation",5)
	p.add_child(v)
	if title_value!="":v.add_child(label(title_value,13,Color("#90c1b7")))
	return v

func _ready():
	var th=Theme.new()
	th.default_font_size=14
	theme=th
	var background=ColorRect.new()
	background.color=Color("#101f29")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var m=MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]:m.add_theme_constant_override("margin_"+side,10)
	add_child(m)
	var root=VBoxContainer.new()
	root.add_theme_constant_override("separation",7)
	m.add_child(root)
	var top=HBoxContainer.new()
	root.add_child(top)
	var title_box=VBoxContainer.new()
	title_box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	top.add_child(title_box)
	title_box.add_child(label("SNOWREMOVER",26,Color("#f3dfbd")))
	title_box.add_child(label("A frontier under the ice",12,Color("#99b7bd")))
	clock=label("",16,Color("#eed19a"))
	clock.autowrap_mode=TextServer.AUTOWRAP_OFF
	clock.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	top.add_child(clock)
	for speed in [0,1,2,4]:
		var b=btn("Pause" if speed==0 else str(speed)+"x",func():set_rate(speed))
		speed_buttons.append(b)
		top.add_child(b)
	var strip=section(root,"")
	resources=label("",15)
	resources.autowrap_mode=TextServer.AUTOWRAP_OFF
	strip.add_child(resources)
	var body=HBoxContainer.new()
	body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",8)
	root.add_child(body)
	var wpanel=section(body,"")
	wpanel.get_parent().size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var tools=HBoxContainer.new()
	wpanel.add_child(tools)
	tools.add_child(btn("Work",func():set_mode("work")))
	tools.add_child(btn("Inspect",func():set_mode("inspect")))
	tools.add_child(btn("Cancel",func():sim.cancel();refresh()))
	tools.add_child(btn("Center",func():view.pan=Vector2.ZERO;view.zoom=1.0))
	hint=label("Drag snow tiles to assign work.",12,Color("#a9cccc"))
	hint.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	tools.add_child(hint)
	view=View.new()
	view.sim=sim
	view.size_flags_vertical=Control.SIZE_EXPAND_FILL
	view.custom_minimum_size=Vector2(450,350)
	view.selected.connect(on_selected)
	view.ordered.connect(on_order)
	wpanel.add_child(view)
	wpanel.add_child(label("Drag: work  ·  Shift: append  ·  Right click: inspect  ·  Middle drag: pan  ·  Wheel: zoom",12,Color("#a2b8ba")))
	var scroll=ScrollContainer.new()
	scroll.custom_minimum_size.x=302
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var side=VBoxContainer.new()
	side.custom_minimum_size.x=282
	side.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(side)
	var char_section=section(side,"THE PIONEER")
	worker=label("",15)
	char_section.add_child(worker)
	var market=section(side,"DESERT TRADE")
	trade=btn("Sell water",func():sim.sell();refresh())
	food_btn=btn("Buy rations",func():sim.upgrade("food");refresh())
	market.add_child(trade)
	market.add_child(food_btn)
	var eq=section(side,"EQUIPMENT")
	shovel_btn=btn("",func():sim.upgrade("shovel");refresh())
	cart_btn=btn("",func():sim.upgrade("cart");refresh())
	coat_btn=btn("",func():sim.upgrade("coat");refresh())
	for b in [shovel_btn,cart_btn,coat_btn]:eq.add_child(b)
	var build=section(side,"SELECTED TILE")
	tile_info=label("",13)
	build.add_child(tile_info)
	shelter_btn=btn("Build shelter · 35",func():sim.build(sim.selected,"shelter");refresh())
	core_btn=btn("Build heat core · 65",func():sim.build(sim.selected,"core");refresh())
	repair_btn=btn("Repair · 12",func():sim.repair(sim.selected);refresh())
	for b in [shelter_btn,core_btn,repair_btn]:build.add_child(b)
	var saves=HBoxContainer.new()
	side.add_child(saves)
	saves.add_child(btn("Save",func():sim.save_game();refresh()))
	saves.add_child(btn("Load",func():sim.load_game();set_rate(0)))
	saves.add_child(btn("New",func():sim.new_game(randi_range(1000,999999));set_rate(0)))
	var log_area=section(root,"FRONTIER JOURNAL")
	journal=label("",12,Color("#aebfbb"))
	journal.custom_minimum_size.y=48
	log_area.add_child(journal)
	overlay=PanelContainer.new()
	overlay.add_theme_stylebox_override("panel",style(Color("#253e49"),Color("#ebb59c")))
	overlay.custom_minimum_size=Vector2(370,160)
	var over=VBoxContainer.new()
	overlay.add_child(over)
	over.add_child(label("THE COLD TOOK YOU",24,Color("#edb298")))
	over.add_child(label("Load your last save or start a new expedition.",14))
	over.add_child(btn("Load",func():sim.load_game();set_rate(0)))
	over.add_child(btn("New expedition",func():sim.new_game(randi_range(1000,999999));set_rate(0)))
	add_child(overlay)
	overlay.hide()
	refresh()

func set_mode(new_mode:String):
	mode=new_mode
	view.inspect=mode=="inspect"
	hint.text="Select cleared land to build." if view.inspect else "Drag snow tiles to assign work."

func set_rate(value:float):
	rate=value
	refresh()

func on_selected(p:Vector2i):
	if sim.valid(p):sim.selected=p
	refresh()

func on_order(a:Vector2i,b:Vector2i,append:bool):
	if mode=="work" and sim.order(a,b,append)>0 and rate==0:set_rate(1)
	refresh()

func _unhandled_key_input(event):
	if event.is_action_pressed("ui_accept"):set_rate(0 if rate>0 else 1)

func _process(dt):
	if clock==null:return
	if not sim.dead and rate>0:
		accumulator+=minf(dt,.2)*rate
		while accumulator>=.05:
			sim.tick(.05)
			accumulator-=.05
	refresh()

func refresh():
	if clock==null:return
	clock.text="DAY %d   %02d:%02d   ·   %s   "%[sim.day,int(sim.minutes/60),int(sim.minutes)%60,sim.weather]
	resources.text="COINS  %d     RATIONS  %d     WATER  %.1f / %.0f     MELTER  %.1f / 30     LAND  %d     FINDS  %d"%[sim.money,sim.food,sim.water,sim.capacity,sim.melt_input,sim.owned_count(),sim.finds]
	worker.text="%s\nWarmth %d%%  ·  Carry %.1f / %.0f\n%d work tiles queued"%[sim.agent.status,sim.agent.temp,sim.agent.carry,sim.carry_limit(),sim.jobs.size()]
	worker.add_theme_color_override("font_color",Color("#f0b09c") if sim.agent.temp<30 else Color("#e3eee8"))
	trade.text="Sell %d water · +%d coins"%[floori(sim.water),floori(sim.water)*5]
	trade.disabled=sim.water<1 or sim.dead
	food_btn.text="Buy 3 rations · 8 coins"
	food_btn.disabled=sim.money<8
	shovel_btn.text="Shovel Lv.%d → %d · %d coins"%[sim.shovel,sim.shovel+1,sim.shovel*30]
	cart_btn.text="Cart Lv.%d → %d · %d coins"%[sim.cart,sim.cart+1,sim.cart*24]
	coat_btn.text="Coat Lv.%d → %d · %d coins"%[sim.coat,sim.coat+1,sim.coat*28]
	shovel_btn.disabled=sim.money<sim.shovel*30
	cart_btn.disabled=sim.money<sim.cart*24
	coat_btn.disabled=sim.money<sim.coat*28
	var t=sim.tile(sim.selected)
	var buildable=false
	var repairable=false
	if not t.is_empty() and t.visible:
		tile_info.text="(%d,%d)  %s\nSnow %.2f  ·  Pile %.1f\n%s"%[t.x,t.y,"Kingdom" if t.camp else ("Claimed" if t.owned else "Unclaimed"),t.depth,t.pile,t.facility+"  "+str(int(t.health))+"%" if t.facility!="" else "Empty ground"]
		if t.facility=="core":tile_info.text+="\nCore life %.1f days"%(t.life/1440)
		buildable=t.owned and t.depth<=sim.EPS and t.facility==""
		repairable=t.facility!="" and not t.camp and t.depth<=sim.EPS
	else:tile_info.text="Select visible terrain."
	shelter_btn.disabled=not buildable or sim.money<35
	core_btn.disabled=not buildable or sim.money<65
	repair_btn.disabled=not repairable or sim.money<12
	var lines:Array[String]=[]
	for i in range(mini(3,sim.logs.size())):lines.append(sim.logs[i])
	journal.text="\n".join(lines)
	for i in range(speed_buttons.size()):
		speed_buttons[i].modulate=Color("#a6d9c4") if rate==[0,1,2,4][i] else Color.WHITE
	if sim.dead:
		rate=0
		overlay.show()
		overlay.position=(size-overlay.size)*.5
	else:overlay.hide()
