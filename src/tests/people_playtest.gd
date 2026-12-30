extends RefCounted
## People: faces that act, scenes you may walk out of, and those who are made by hand.
var pt: Node
func _init(p: Node) -> void: pt = p

func _lens(from: Vector3, to: Vector3, fov := 34.0) -> Camera3D:
	var c := Camera3D.new()
	G.field.add_child(c)
	c.fov = fov
	c.look_at_from_position(from, to)
	c.make_current()
	return c

func faces() -> void:
	G.new_game(4242, 0, 1, "ranger", "Rowan")
	var f: Node3D = G.field
	await pt.wait(0.5)
	G.pass_time(fposmod(16.8 - fmod(G.world.s.hour, 24.0), 24.0))
	var t: Dictionary = G.world.nearest_sett(f.flat(f.player.position))
	f.place_player(t.pos + Vector2.from_angle(1.0) * (World.radius(t) + 60.0))
	await pt.wait(0.8)
	G.ui.hud.visible = false
	var row := [{"skin": 0, "hair": 1, "cut": "braid", "coat": "#46505e", "trim": "#a5803f", "outfit": "wool", "hat": "kettle", "age": 27, "iris": "#4d6b52"},
		{"skin": 0, "hair": 0, "cut": "short", "coat": "#6f7378", "trim": "#30343a", "age": 38, "iris": "#5d6f80"}, {"skin": 1, "hair": 2, "cut": "long", "coat": "#7a3b34", "age": 33},
		{"skin": 2, "hair": 2, "cut": "beard", "coat": "#3f5a4c", "age": 45}, {"skin": 3, "hair": 0, "cut": "scarf", "coat": "#7d6a4a", "trim": "#a04b3a", "age": 66, "grey": 0.8}, {"skin": 0, "hair": 3, "cut": "short", "coat": "#8a7a55", "age": 9, "tall": 0.68, "iris": "#5a4a2c"},
		{"skin": 0, "hair": 0, "cut": "bald", "coat": "#4f4437", "age": 58, "grey": 0.9}]
	var mid: Vector3 = f.player.position + Vector3(6, 0, 0)
	var who := []
	for i in row.size():
		var a: Actor = f.spawn("militia", -1, f.at(f.flat(mid + Vector3((i - 3) * 1.0, 0, 0))))
		a.calm = true
		Cast.dress(a, row[i])
		a.post = a.position
		a.rotation.y = PI
		a.near_by = true
		a.hands = ["rub", "tuck", "wring", "hips", "mend", "hide", "lean"][i]
		who.append(a)
	var c := _lens(mid + Vector3(0, 1.55, 5.4), mid + Vector3(0, 1.0, 0), 62.0)
	await pt.wait(1.2)
	await pt.shot("faces-row")
	for k in ["", "glad", "sad", "cross", "afraid", "wry", "tired", "shut"]:
		for a in who:
			a.mien = k
			a._blink = 9.0
			a.gaze = c.global_position
			a.gazing = false
		c.look_at_from_position(who[0].position + Vector3(0.12, 1.66, 1.05), who[0].position + Vector3(0, 1.62, 0))
		await pt.wait(0.7)
		await pt.shot("face-" + (k if k != "" else "plain"))
	for i in range(1, who.size()):
		for a in who: a.mien = ["glad", "wry", "", "tired", "glad", "sad", "glad"][who.find(a)]
		var y: float = 1.63 * who[i].model.scale.y
		c.look_at_from_position(who[i].position + Vector3(-0.12, y + 0.02, 1.05), who[i].position + Vector3(0, y, 0))
		await pt.wait(0.5)
		await pt.shot("face-%d" % i)
	print("faces ok")
