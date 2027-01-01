class_name TuringPathApp
extends Control

const Player := preload("res://journey/player.gd")
const ShellScene := preload("res://ui/app_shell.tscn")
var shell: AppShell
const AccountService := preload("res://services/account_service.gd")
var player: Player
var account: AccountService

func _ready() -> void:
	if "--workbench" in OS.get_cmdline_user_args():
		var workbench_script: Script = load("res://game/workbench.gd")
		var studio: Control = workbench_script.new()
		add_child(studio)
		studio.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		return
	get_tree().quit_on_go_back=false
	if not player:
		player=Player.new()
	if not account:
		account=AccountService.new()
	add_child(account)
	player.connected=account
	shell = ShellScene.instantiate()
	add_child(shell)
	var initial := player.screen
	player.screen_router = shell.router
	shell.router.mount_canvas(player, initial)
	account.cloud_merged.connect(func(_res: Dictionary) -> void: player.apply_cloud_refresh())
	account.state_changed.connect(player.queue_redraw)
	account.account_deleted.connect(func(_ok: bool, msg: String) -> void:
		player.say(msg)
		player.queue_redraw()
	)
	account.initialize_on_launch(player.book,player.profile,player.complete)
	player.exit_requested.connect(get_tree().quit)
	player.layout_requested.connect(fit_screen)
	resized.connect(fit_screen)
	fit_screen()

func fit_screen() -> void:
	if not player or size.x<1 or size.y<1:
		return
	var bridge: Node = get_node_or_null("/root/PlatformBridge") if is_inside_tree() else null
	if bridge != null:
		var info: Dictionary = bridge.call("display_safe_frame", size)
		apply_layout(info.frame, info.cutouts)
		return
	var frame := Rect2(Vector2.ZERO,size)
	var cutouts := []
	if OS.has_feature("mobile"):
		var offset := Vector2(DisplayServer.window_get_position())
		var safe := Rect2(DisplayServer.get_display_safe_area())
		safe.position-=offset
		var clipped := frame.intersection(safe)
		if clipped.has_area():
			frame=clipped
		for hole: Rect2 in DisplayServer.get_display_cutouts():
			hole.position-=offset
			cutouts.append(hole)
	apply_layout(frame,cutouts)

func apply_layout(frame: Rect2, cutouts: Array) -> void:
	shell.apply_safe_layout(frame, cutouts, player.tabletop)
	var main := shell.split.primary_pane.get_rect()
	# Short screens put navigation and content in separate panes. Shrinking
	# a full portrait menu into half a phone made the labels hard to read.
	# On portrait tablets, expand the virtual height so controls stay around
	# ~1.24x scale instead of blowing up phone buttons across an iPad.
	var minimum := 418.0 if shell.split.is_spread else 700.0
	var h := clampf(432*main.size.y/maxf(1,main.size.x),minimum,1024)
	if not shell.split.is_spread and main.size.x>=680 and main.size.y>=900:
		h = clampf(maxf(h,826.0),minimum,1024)
	var factor := minf(main.size.x/432.0,main.size.y/h)
	player.size=Vector2(432,h)
	player.scale=Vector2.ONE*factor
	player.position=(main.get_center()-player.size*factor*0.5).round()
	player.world_rect=Rect2(-player.position/factor,size/factor)
	player.safe_page=Rect2((main.position-player.position)/factor,main.size/factor)
	player.extra_pane=Rect2()
	if shell.split.is_spread:
		player.extra_pane=Rect2((shell.split.secondary_pane.position-player.position)/factor,shell.split.secondary_pane.size/factor)
	player.refresh_layout()

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_GO_BACK_REQUEST and player:
		player.system_back()
	elif what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT] and player and player.screen=="quit":
		player.goto("title")
	elif what==NOTIFICATION_APPLICATION_RESUMED and player:
		fit_screen.call_deferred()
		if account:
			account.on_app_resumed(player.book,player.profile,player.complete)
