extends Node

const HUD_PANEL_SCENE := preload("res://scenes/HUD/HUDPanel.tscn")

var hud_layer: CanvasLayer = null
var _hud_by_device: Dictionary = {}

func setup(layer: CanvasLayer) -> void:
	hud_layer = layer

func refresh_huds(players: Dictionary) -> void:
	print("[HUDManager] refresh_huds: players=", players.size())

	if hud_layer == null:
		return

	for node in hud_layer.get_children():
		node.queue_free()

	_hud_by_device.clear()

	var dev_ids := players.keys()
	dev_ids.sort()

	var count: int = min(dev_ids.size(), 4)

	for i in range(count):
		var dev_id: int = dev_ids[i]
		var p: Node = players.get(dev_id, null)

		if p == null or p.is_queued_for_deletion():
			continue

		var panel := HUD_PANEL_SCENE.instantiate()
		hud_layer.add_child(panel)
		panel.set_slot(i)
		panel.call_deferred("attach_player", p)

		_hud_by_device[dev_id] = panel
