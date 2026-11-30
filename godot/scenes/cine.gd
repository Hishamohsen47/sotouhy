extends Control
## Cinematic touches, a port of drawCine(), drawIris() and drawSpeedLines() in game/index.html:
## - letterbox bars that slide in for the district intro, the delivery and the death beat
## - the iris: a black circle that opens on Nour when a district starts and closes on her after a delivery
## - speed lines behind Nour while she rolls
## Lives in the HUD (960×540 screen units). The iris is a separate node on top of the HUD (see hud.gd).

var main: Node
var nour: Node2D
var cam: Camera2D
var bars := 0.0
var iris_v := 1.0
var iris_t := 1.0
var iris_node: ColorRect
var intro_t := 0.0      # seconds left of the district intro (bars stay down)
var _lines: Array = []

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func make_iris() -> ColorRect:
	iris_node = ColorRect.new()
	iris_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	# black everywhere except a circle of radius r (screen units) around c
	sh.code = "shader_type canvas_item;\nuniform vec2 c = vec2(480.0, 270.0);\nuniform float r = 2000.0;\nvoid fragment(){ vec2 p = SCREEN_UV * vec2(960.0, 540.0);\n COLOR = vec4(0.0, 0.0, 0.0, step(r, length(p - c))); }"
	var m := ShaderMaterial.new()
	m.shader = sh
	iris_node.material = m
	return iris_node

## Nour's screen position (scr() on the web)
func nour_screen() -> Vector2:
	if nour == null or cam == null:
		return Vector2(480, 270)
	var z := cam.zoom.x * 2.0
	return (Vector2(nour.x + 10, nour.y + 12) - cam.get_screen_center_position()) * z + Vector2(480, 270)

## a district starts: the iris opens on Nour and the bars come down for the title card
func district_start() -> void:
	iris_v = 0.0
	iris_t = 1.0
	intro_t = 2.4

func _process(dt: float) -> void:
	var st: String = main.state if main else "play"
	intro_t = maxf(0.0, intro_t - dt)
	if st in ["title", "over", "kiosk"]:
		iris_t = 1.0; iris_v = 1.0
	elif st == "deliver" and main.delivering < 0.75:
		iris_t = 0.0
	var target := 1.0 if (st in ["deliver", "dying"] or (intro_t > 0 and st == "play")) else 0.0
	bars = lerpf(bars, target, minf(1.0, dt * 3))
	iris_v = minf(iris_t, iris_v + dt * 1.4) if iris_t > iris_v else maxf(iris_t, iris_v - dt * 1.6)
	if iris_node:
		var m: ShaderMaterial = iris_node.material
		iris_node.visible = iris_v < 0.999
		m.set_shader_parameter("c", nour_screen())
		m.set_shader_parameter("r", maxf(0.01, iris_v * iris_v * 1150))
	_lines.clear()
	if nour and nour.dash_t > 0 and st == "play":
		var p := nour_screen()
		for k in 10:   # cosmetic, so randf is fine (R() on the web here is Math.random)
			var y := p.y - 12 + randf_range(-50, 70)
			var x: float = p.x - 10 - nour.face * randf_range(20, 120)
			_lines.append([Vector2(x, y), Vector2(x - nour.face * randf_range(40, 140), y)])
	queue_redraw()

func _draw() -> void:
	for l in _lines:
		draw_line(l[0], l[1], Color(1, 1, 1, 0.35), 1.5)
	var bh := bars * 62
	if bh > 0.5:
		draw_rect(Rect2(0, 0, 960, bh), Color.BLACK)
		draw_rect(Rect2(0, 540 - bh, 960, bh), Color.BLACK)
