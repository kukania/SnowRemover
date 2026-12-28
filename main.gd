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
var skip_btn:Button
var status_banner:Label
var skipping=false
var goal_label:Label
var goal_bar:ProgressBar
var melter_btn:Button
var storage_btn:Button
var win_seen=false
var archive_btn:Button
var archive:AcceptDialog
var queue_btn:Button
var queue_upgrade_btn:Button
var queue_summary:Label
var queue_dialog:Control
var queue_list:ItemList
var queue_remove_btn:Button
var queue_dialog_open=false
var queue_previous_rate=0.0
var new_confirm:ConfirmationDialog
var save_status:Label
var autosave_elapsed=0.0
var autosave_enabled=true
var start_on_first_order=true
const AUTOSAVE_SECONDS=30.0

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
	skip_btn=btn("Skip to 08:00",func():skip_night())
	skip_btn.tooltip_text="Advance the actual night simulation to morning. Food, snow, and production still progress."
	top.add_child(skip_btn)
	var strip=section(root,"")
	resources=label("",15)
	resources.autowrap_mode=TextServer.AUTOWRAP_OFF
	strip.add_child(resources)
	var goal_line=HBoxContainer.new()
	strip.add_child(goal_line)
	goal_label=label("",14,Color("#a7d7b7"))
	goal_label.autowrap_mode=TextServer.AUTOWRAP_OFF
	goal_line.add_child(goal_label)
	goal_bar=ProgressBar.new()
	goal_bar.max_value=sim.GOAL_TILES
	goal_bar.show_percentage=false
	goal_bar.custom_minimum_size=Vector2(120,10)
	goal_bar.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	goal_bar.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	goal_bar.add_theme_stylebox_override("background",style(Color("#283d46"),Color("#40545e")))
	goal_bar.add_theme_stylebox_override("fill",style(Color("#7eb396"),Color("#7eb396")))
	goal_line.add_child(goal_bar)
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
	queue_btn=btn("Queue (0/12)",func():open_queue())
	tools.add_child(queue_btn)
	tools.add_child(btn("Center",func():view.pan=Vector2.ZERO;view.zoom=1.0))
	archive_btn=btn("Archive (0)",func():open_archive())
	archive_btn.tooltip_text="Recovered artifacts are permanently recorded here."
	tools.add_child(archive_btn)
	hint=label("Click or drag to append.",12,Color("#a9cccc"))
	hint.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	tools.add_child(hint)
	view=View.new()
	view.sim=sim
	view.size_flags_vertical=Control.SIZE_EXPAND_FILL
	view.custom_minimum_size=Vector2(450,350)
	view.selected.connect(on_selected)
	view.ordered.connect(on_order)
	wpanel.add_child(view)
	status_banner=label("",14,Color("#efd19b"))
	wpanel.add_child(status_banner)
	var queue_row=HBoxContainer.new()
	wpanel.add_child(queue_row)
	queue_summary=label("",12,Color("#a9cccc"))
	queue_summary.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	queue_row.add_child(queue_summary)
	queue_upgrade_btn=btn("",func():sim.upgrade("queue");refresh())
	queue_row.add_child(queue_upgrade_btn)
	save_status=label("Autosave: every 30s",12,Color("#a2b8ba"))
	wpanel.add_child(save_status)
	wpanel.add_child(label("Click/drag: queue  ·  Right click: inspect  ·  Middle drag: pan  ·  Wheel: zoom",12,Color("#a2b8ba")))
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
	shelter_btn=btn("Queue shelter · 35",func():request_build("shelter"))
	core_btn=btn("Queue heat core · 65",func():request_build("core"))
	melter_btn=btn("Queue melter · 40",func():request_build("melter"))
	storage_btn=btn("Queue storage · 25",func():request_build("storage"))
	melter_btn.tooltip_text="Adds 50 snow input capacity and 2.2 snow/sec processing. Workers deliver to the closest active melter."
	storage_btn.tooltip_text="Adds 24 shared water capacity. No stored water is lost if a facility becomes covered."
	repair_btn=btn("Queue repair · 12",func():after_order(sim.queue_repair(sim.selected)))
	shelter_btn.tooltip_text="Warm refuge. Restores body warmth on this tile and adjacent tiles. Automatically used when cold. Does not prevent snowfall."
	core_btn.tooltip_text="Prevents new snow on its own tile and the 8 surrounding tiles (3x3). Existing snow must be cleared. Finite lifetime; repair to renew."
	repair_btn.tooltip_text="Restore an uncovered facility and renew a heat core's lifetime."
	for b in [shelter_btn,core_btn,melter_btn,storage_btn,repair_btn]:build.add_child(b)
	var saves=HBoxContainer.new()
	side.add_child(saves)
	saves.add_child(btn("Save",func():save_now(false)))
	saves.add_child(btn("Load",func():load_now()))
	saves.add_child(btn("New",func():new_confirm.popup_centered()))
	var log_area=section(root,"FRONTIER JOURNAL")
	journal=label("",12,Color("#aebfbb"))
	journal.custom_minimum_size.y=48
	log_area.add_child(journal)
	archive=AcceptDialog.new()
	archive.title="Recovered artifacts"
	archive.min_size=Vector2i(430,180)
	add_child(archive)
	queue_dialog=Control.new()
	queue_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	queue_dialog.mouse_filter=Control.MOUSE_FILTER_STOP
	add_child(queue_dialog)
	queue_dialog.hide()
	queue_dialog.visibility_changed.connect(func():
		if queue_dialog_open and not queue_dialog.visible:
			queue_dialog_open=false
			rate=queue_previous_rate if not sim.dead else 0.0
			refresh()
	)
	var shade=ColorRect.new()
	shade.color=Color(0.02,0.05,0.08,0.73)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	queue_dialog.add_child(shade)
	var center=CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	queue_dialog.add_child(center)
	var qpanel=PanelContainer.new()
	qpanel.custom_minimum_size=Vector2(540,370)
	qpanel.add_theme_stylebox_override("panel",style(Color("#1b313c"),Color("#658a8c")))
	center.add_child(qpanel)
	var qbox=VBoxContainer.new()
	qbox.add_theme_constant_override("separation",8)
	qpanel.add_child(qbox)
	var qheader=HBoxContainer.new()
	qbox.add_child(qheader)
	var qtitle=label("ORDER QUEUE",20,Color("#e9dbbc"))
	qtitle.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	qheader.add_child(qtitle)
	qheader.add_child(btn("Close",func():queue_dialog.hide()))
	qbox.add_child(label("Orders execute top to bottom. Time is paused while editing.",13))
	queue_list=ItemList.new()
	queue_list.custom_minimum_size=Vector2(470,230)
	queue_list.size_flags_vertical=Control.SIZE_EXPAND_FILL
	qbox.add_child(queue_list)
	var qbuttons=HBoxContainer.new()
	qbox.add_child(qbuttons)
	queue_remove_btn=btn("Cancel selected",func():cancel_selected_order())
	qbuttons.add_child(queue_remove_btn)
	queue_list.item_selected.connect(func(_i):queue_remove_btn.disabled=false)
	qbuttons.add_child(btn("Cancel all",func():sim.cancel();refresh_queue_list();refresh()))
	new_confirm=ConfirmationDialog.new()
	new_confirm.title="Start new expedition?"
	new_confirm.dialog_text="This replaces the current autosave with a new expedition."
	new_confirm.confirmed.connect(start_new)
	add_child(new_confirm)
	overlay=PanelContainer.new()
	overlay.add_theme_stylebox_override("panel",style(Color("#253e49"),Color("#ebb59c")))
	overlay.custom_minimum_size=Vector2(370,160)
	var over=VBoxContainer.new()
	overlay.add_child(over)
	over.add_child(label("THE COLD TOOK YOU",24,Color("#edb298")))
	over.add_child(label("Load your last save or start a new expedition.",14))
	over.add_child(btn("Load",func():load_now()))
	over.add_child(btn("New expedition",func():new_confirm.popup_centered()))
	add_child(overlay)
	overlay.hide()
	if FileAccess.file_exists(sim.save_path()):
		load_now()
	refresh()

func set_mode(new_mode:String):
	mode=new_mode
	view.inspect=mode=="inspect"
	hint.text="Select land to queue construction." if view.inspect else "Click or drag to append."

func open_queue():
	queue_previous_rate=rate
	queue_dialog_open=true
	rate=0.0
	refresh()
	refresh_queue_list()
	queue_dialog.show()

func refresh_queue_list():
	queue_list.clear()
	for i in range(sim.jobs.size()):
		queue_list.add_item("%d. %s%s"%[i+1,sim.order_text(sim.jobs[i]),"  (next)" if i==0 else ""])
	queue_remove_btn.disabled=true

func cancel_selected_order():
	var chosen=queue_list.get_selected_items()
	if not chosen.is_empty():sim.cancel_order(chosen[0])
	refresh_queue_list()
	refresh()

func request_build(kind:String):
	after_order(sim.queue_build(sim.selected,kind))

func after_order(accepted:bool):
	if accepted and start_on_first_order:
		start_on_first_order=false
		rate=1.0
	refresh()

func save_now(automatic:bool):
	if automatic and (not autosave_enabled or sim.dead):return
	if sim.save_game(automatic):
		autosave_enabled=true
		autosave_elapsed=0.0
		save_status.text=("Autosaved" if automatic else "Saved")+" · every 30s"
	else:save_status.text="Save failed · previous save retained"
	refresh()

func load_now():
	if sim.load_game():
		autosave_enabled=true
		autosave_elapsed=0.0
		save_status.text="Save loaded · autosave enabled"
	else:
		if FileAccess.file_exists(sim.save_path()):autosave_enabled=false
		save_status.text="Could not load save" if not autosave_enabled else "No save available"
	set_rate(0)

func start_new():
	sim.new_game(randi_range(1000,999999))
	set_rate(0)
	start_on_first_order=true
	autosave_enabled=true
	save_now(true)

func open_archive():
	var relics=sim.recovered_relics()
	if relics.is_empty():
		archive.dialog_text="No artifacts yet. Keep exploring beneath the ice."
	else:
		var entries:Array[String]=[]
		for p in relics:
			entries.append("Ancient archive fragment\nRecovered at (%d, %d). Contents not yet deciphered."%[p.x,p.y])
		archive.dialog_text="\n\n".join(entries)
	archive.popup_centered()

func set_rate(value:float):
	start_on_first_order=false
	rate=value
	refresh()

func skip_night():
	if not sim.is_night() or sim.dead or skipping:return
	rate=0
	skipping=true
	refresh()
	await get_tree().process_frame
	sim.skip_to_morning()
	skipping=false
	accumulator=0
	rate=1 if not sim.dead else 0
	refresh()

func on_selected(p:Vector2i):
	if sim.valid(p):sim.selected=p
	refresh()

func on_order(a:Vector2i,b:Vector2i,append:bool):
	if mode=="work":after_order(sim.order(a,b,append)>0)
	refresh()

func _unhandled_key_input(event):
	if queue_dialog_open:
		if event.is_action_pressed("ui_cancel"):queue_dialog.hide()
		return
	if event.is_action_pressed("ui_accept"):set_rate(0 if rate>0 else 1)

func _process(dt):
	if clock==null:return
	if not sim.dead and rate>0:
		accumulator+=minf(dt,.2)*rate
		while accumulator>=.05:
			sim.tick(.05)
			accumulator-=.05
	autosave_elapsed+=dt
	if autosave_elapsed>=AUTOSAVE_SECONDS:
		autosave_elapsed=0.0
		save_now(true)
	refresh()

func _notification(what:int):
	if what==NOTIFICATION_WM_CLOSE_REQUEST and is_instance_valid(save_status):
		save_now(true)

func refresh():
	if clock==null:return
	clock.text="DAY %d   %02d:%02d   ·   %s   "%[sim.day,int(sim.minutes/60),int(sim.minutes)%60,sim.weather]
	resources.text="COINS  %d     RATIONS  %d     WATER  %.1f / %.0f     MELTER  %.1f / %.0f     LAND  %d     FINDS  %d"%[sim.money,sim.food,sim.water,sim.capacity,sim.melt_input,sim.melter_limit,sim.owned_count(),sim.finds]
	var land=sim.owned_count()
	var relic_count=sim.recovered_relics().size()
	archive_btn.text="Archive (%d)"%relic_count
	archive_btn.modulate=Color("#f0d29b") if relic_count>0 else Color.WHITE
	goal_label.text="GOAL: RECLAIM ALL %d TILES  ·  %d / %d   |   Discovered by clearing: %d / %d"%[sim.GOAL_TILES,land,sim.GOAL_TILES,sim.ever_cleared_count(),sim.GOAL_TILES]
	goal_bar.value=land
	if not sim.won:win_seen=false
	elif not win_seen:
		win_seen=true
		rate=0.0
	if sim.won:goal_label.text="VICTORY RECORDED  ·  Current land: %d / %d"%[land,sim.GOAL_TILES]
	worker.text="%s\nWarmth %d%%  ·  Carry %.1f / %.0f\nOrders %d / %d"%[sim.agent.status,sim.agent.temp,sim.agent.carry,sim.carry_limit(),sim.jobs.size(),sim.queue_limit()]
	queue_btn.text="Queue (%d/%d)"%[sim.jobs.size(),sim.queue_limit()]
	queue_upgrade_btn.text="Queue Lv.%d  +8 · %d coins"%[sim.queue_level,sim.queue_upgrade_cost()]
	queue_upgrade_btn.disabled=sim.dead or sim.money<sim.queue_upgrade_cost()
	var upcoming:Array[String]=[]
	for i in range(mini(3,sim.jobs.size())):
		upcoming.append("%d. %s"%[i+1,sim.order_text(sim.jobs[i])])
	queue_summary.text="NEXT  "+("  →  ".join(upcoming) if not upcoming.is_empty() else "No orders")
	if sim.jobs.size()>3:queue_summary.text+="  +%d more"%(sim.jobs.size()-3)
	var state_text=sim.agent.status
	if sim.is_night():state_text+=" · Next shift at 08:00 (%s remaining)" % ("%dh %02dm" % [int(sim.minutes_to_morning()/60),sim.minutes_to_morning()%60])
	elif rate==0:state_text="PAUSED · "+state_text
	if sim.water>=sim.capacity-sim.EPS and sim.melt_input>=sim.melter_limit-sim.EPS:state_text+=" · Sell water to free storage"
	status_banner.text="WORK STATUS   "+("Skipping night…" if skipping else state_text)
	skip_btn.disabled=not sim.is_night() or sim.dead or skipping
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
	if not t.is_empty() and t.visible:
		tile_info.text="(%d,%d)  %s\nSnow %.2f  ·  Pile %.1f\n%s"%[t.x,t.y,"Kingdom" if t.camp else ("Claimed" if t.owned else "Unclaimed"),t.depth,t.pile,t.facility+"  "+str(int(t.health))+"%" if t.facility!="" else "Empty ground"]
		if t.facility=="core":tile_info.text+="\nCore life %.1f days · blocks new snow in 3x3"%(t.life/1440)
		elif t.facility=="shelter":tile_info.text+="\nWarmth refuge · adjacent tiles"
		elif t.facility=="melter":tile_info.text+="\n+50 snow buffer · +2.2 snow/sec"
		elif t.facility=="storage":tile_info.text+="\n+24 shared water capacity"
		if t.claimed and t.find=="relic":tile_info.text+="\nArtifact recovered. See Archive."
		var queued_index=sim.order_index(sim.selected)
		if queued_index>=0:tile_info.text+="\nQueued: #"+str(queued_index+1)
	else:tile_info.text="Select visible terrain."
	shelter_btn.disabled=not sim.can_queue_build(sim.selected,"shelter")
	core_btn.disabled=not sim.can_queue_build(sim.selected,"core")
	melter_btn.disabled=not sim.can_queue_build(sim.selected,"melter")
	storage_btn.disabled=not sim.can_queue_build(sim.selected,"storage")
	repair_btn.disabled=not sim.can_queue_repair(sim.selected)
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
