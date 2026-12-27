class_name Curtain extends Control
## What is shown while a world is made or read: where you are going, and something worth knowing. It draws back when the country is there.
const KNOW := [
	"Lose the land and you lose what it taught you. Gold-rimmed abilities on your bar depend on land your side holds.",
	"Hosts march by day and camp from 20:00 to 06:00. Before dawn, many of them never reach the line.",
	"You do not command the army. Win battles and do deeds, then petition the council from the map.",
	"Follow the road to keep your pace over rough ground. Rain and storms slow everyone.",
	"A captain you release stands aside next time. One you ransom comes back with a grudge.",
	"In a siege, fight for the marked position. It is won by holding ground, not by one great spell.",
	"Archer towers lengthen a shot, ley circles strengthen a spell, and barricades stop a charge.",
	"Walk up to a sleeping camp and you may get near enough to burn its stores.",
	"Shops open around seven or eight and shut by seven in the evening. Taverns never close.",
	"Spears are deadly to riders, and a heavy blow throws you from the saddle.",
	"Fog helps to hide an ambush on the road.",
	"The journal [J] keeps what you have noticed about stories bigger than the war.",
]
var title := ""
var _tip := ""
var _t := 0.0

## Draws the curtain, does the work behind it, and opens again. Without a screen the work is simply done.
static func over(ui: Node, words: String, work: Callable) -> void:
	if DisplayServer.get_name() == "headless":
		work.call()
		return
	var c := Curtain.new()
	c.title = words
	c._tip = KNOW[randi() % KNOW.size()]
	c.process_mode = Node.PROCESS_MODE_ALWAYS
	c.z_index = 50
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(c)
	for i in 2: await c.get_tree().process_frame # it has to be seen before the work begins
	await RenderingServer.frame_post_draw
	work.call()
	await c.get_tree().create_timer(0.55).timeout # the nearest country comes in
	var fade := c.create_tween()
	fade.tween_property(c, "modulate:a", 0.0, 0.6)
	fade.tween_callback(c.queue_free)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(dt: float) -> void:
	_t += dt
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.070, 0.058, 0.050))
	var c := size * 0.5
	for i in 6: draw_circle(c, size.y * (0.62 - i * 0.09), Color(0.55, 0.40, 0.20, 0.022))
	Ornament.frame(self, Rect2(Vector2.ZERO, size).grow(-18))
	Ornament.rose(self, c + Vector2(0, -size.y * 0.13), size.y * 0.105)
	var serif := Ornament.serif()
	var big := int(size.y * 0.052)
	draw_string(serif, Vector2(0, c.y + size.y * 0.085), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, big, Color(0.94, 0.82, 0.54))
	Ornament.rule(self, Vector2(c.x - size.x * 0.17, c.y + size.y * 0.125), Vector2(c.x + size.x * 0.17, c.y + size.y * 0.125))
	var wide := minf(size.x * 0.56, 900.0)
	draw_multiline_string(get_theme_default_font(), Vector2(c.x - wide * 0.5, c.y + size.y * 0.185), _tip, HORIZONTAL_ALIGNMENT_CENTER, wide, int(size.y * 0.0215), 3, Color(0.84, 0.79, 0.70))
