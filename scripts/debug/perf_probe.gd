extends Node
## Developer automation: prints how much each layer of the scene costs to draw.
## Never active in normal play.
##
##   --perfprobe

var main: Node = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run()


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await get_tree().physics_frame


func _report(label: String) -> void:
	await RenderingServer.frame_post_draw
	print("PERF %-22s calls=%5d prims=%6d objects=%5d fps=%d" % [label,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		Engine.get_frames_per_second()])


func _probe(prefix: String) -> void:
	var w: Node2D = main.world
	await _report(prefix + " all")
	var parts: Array = [["backdrop", w.backdrop], ["arena", w.arena], ["foreground", w.foreground], ["entities", w.entities],
		["fx", w.fx], ["fx_add", w.fx_add], ["post", main.post], ["hud", main.hud], ["menus", main._menus]]
	for part in parts:
		var node: Node = part[1]
		node.visible = false
		await _wait(0.2)
		await _report(prefix + " -" + part[0])
		node.visible = true


func _run() -> void:
	await _wait(1.2)
	await _probe("title")
	main.start_game()
	main.world.player.hp = 1.0e9
	await _wait(2.0)
	var w: Node2D = main.world
	var kinds: Array = ["rogue", "slinger", "crusher", "wraith", "bulwark", "bomber"]
	for i in kinds.size():
		w.spawn_enemy(kinds[i], w.player.global_position.x - 400.0 + i * 150.0)
	await _wait(1.5)
	await _probe("combat")
	get_tree().quit()
