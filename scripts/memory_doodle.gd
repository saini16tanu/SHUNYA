class_name MemoryDoodle
extends Control
## A tiny ink drawing of one of Ira's memories, drawn with plain 2D shapes (no image files).
## Set `doodle` to one of: dinner, smile, school, book, chai, kite, drawing, stars.

const INK: Color = Color(0.294, 0.247, 0.333)
const WARM: Color = Color(0.98, 0.78, 0.45)
const ROSE: Color = Color(0.92, 0.6, 0.58)
const SKY: Color = Color(0.55, 0.65, 0.88)
const LEAF: Color = Color(0.6, 0.78, 0.55)
const LINE: float = 3.0

@export var doodle: String = "stars":
	set(value):
		doodle = value
		queue_redraw()


func _draw() -> void:
	var c: Vector2 = size * 0.5
	match doodle:
		"dinner":
			_ellipse(c + Vector2(0, 25), Vector2(80, 22), WARM)  # plate
			_ellipse(c + Vector2(0, 14), Vector2(45, 18), ROSE)  # bowl of dal
			for x: float in [-20.0, 0.0, 20.0]:  # steam
				_wave(c + Vector2(x, -10), c + Vector2(x, -55))
			draw_line(c + Vector2(70, 10), c + Vector2(100, -30), INK, LINE)  # spoon
		"smile":
			draw_circle(c, 52, WARM)
			_ring(c, 52)
			draw_circle(c + Vector2(-18, -14), 5, INK)
			draw_circle(c + Vector2(18, -14), 5, INK)
			draw_arc(c + Vector2(0, 2), 30, 0.2, PI - 0.2, 16, INK, LINE)  # big laugh
			draw_line(c + Vector2(-22, -2), c + Vector2(22, -2), INK, LINE * 1.6)  # Papa's moustache
			_text(c + Vector2(62, -40), "ha ha!")
		"school":
			draw_rect(Rect2(c + Vector2(-70, -15), Vector2(140, 70)), SKY)
			draw_rect(Rect2(c + Vector2(-70, -15), Vector2(140, 70)), INK, false, LINE)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-80, -15), c + Vector2(0, -60), c + Vector2(80, -15)]), ROSE)
			draw_polyline(PackedVector2Array([c + Vector2(-80, -15), c + Vector2(0, -60), c + Vector2(80, -15)]), INK, LINE)
			draw_rect(Rect2(c + Vector2(-14, 20), Vector2(28, 35)), INK, false, LINE)  # door
			draw_line(c + Vector2(0, -60), c + Vector2(0, -80), INK, LINE)  # flag pole
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -80), c + Vector2(24, -73), c + Vector2(0, -66)]), WARM)
		"book":
			var left: PackedVector2Array = PackedVector2Array([c + Vector2(0, 0), c + Vector2(-80, -12), c + Vector2(-80, 40), c + Vector2(0, 50)])
			var right: PackedVector2Array = PackedVector2Array([c + Vector2(0, 0), c + Vector2(80, -12), c + Vector2(80, 40), c + Vector2(0, 50)])
			draw_colored_polygon(PackedVector2Array([c + Vector2(-30, -70), c + Vector2(30, -70), c + Vector2(60, 0), c + Vector2(-60, 0)]), Color(WARM, 0.45))  # torch light
			for page: PackedVector2Array in [left, right]:
				draw_colored_polygon(page, Color(1, 0.97, 0.9))
				page.append(page[0])
				draw_polyline(page, INK, LINE)
			for k: int in 3:
				draw_line(c + Vector2(-65, 4 + k * 12), c + Vector2(-15, 10 + k * 12), INK, 1.5)
				draw_line(c + Vector2(15, 10 + k * 12), c + Vector2(65, 4 + k * 12), INK, 1.5)
			draw_rect(Rect2(c + Vector2(-8, -78), Vector2(16, 12)), INK)  # the torch
		"chai":
			draw_rect(Rect2(c + Vector2(-35, -10), Vector2(60, 60)), ROSE)
			draw_rect(Rect2(c + Vector2(-35, -10), Vector2(60, 60)), INK, false, LINE)
			draw_arc(c + Vector2(28, 18), 16, -PI * 0.5, PI * 0.5, 12, INK, LINE)  # handle
			for x: float in [-20.0, -5.0, 10.0]:
				_wave(c + Vector2(x, -15), c + Vector2(x, -50))
			for k: int in 7:  # rain on the window
				var p: Vector2 = c + Vector2(-100 + k * 30, -60 + (k % 3) * 25)
				draw_line(p, p + Vector2(-6, 14), SKY, 2.5)
		"kite":
			var kite: PackedVector2Array = PackedVector2Array([c + Vector2(0, -60), c + Vector2(40, -15), c + Vector2(0, 30), c + Vector2(-40, -15)])
			draw_colored_polygon(kite, ROSE)
			kite.append(kite[0])
			draw_polyline(kite, INK, LINE)
			draw_line(c + Vector2(0, -60), c + Vector2(0, 30), INK, 1.5)
			draw_line(c + Vector2(-40, -15), c + Vector2(40, -15), INK, 1.5)
			_wave(c + Vector2(0, 30), c + Vector2(-30, 70))  # tail
			draw_line(c + Vector2(0, 30), c + Vector2(90, 70), INK, 1.5)  # string to the roof
		"drawing":
			draw_rect(Rect2(c + Vector2(-50, -70), Vector2(100, 140)), Color(0.9, 0.92, 0.95))  # fridge
			draw_rect(Rect2(c + Vector2(-50, -70), Vector2(100, 140)), INK, false, LINE)
			draw_line(c + Vector2(-50, -20), c + Vector2(50, -20), INK, 2.0)
			draw_rect(Rect2(c + Vector2(-30, -5), Vector2(60, 50)), Color(1, 0.98, 0.9))  # her drawing
			draw_rect(Rect2(c + Vector2(-30, -5), Vector2(60, 50)), INK, false, 2.0)
			draw_circle(c + Vector2(-10, 12), 9, WARM)  # a sun...
			draw_line(c + Vector2(-25, 38), c + Vector2(25, 30), LEAF, 3.0)  # ...and grass
			draw_circle(c + Vector2(0, -8), 5, ROSE)  # magnet
		"laugh":  # a friend laughing out loud
			draw_circle(c + Vector2(-20, 0), 46, WARM)
			_ring(c + Vector2(-20, 0), 46)
			draw_arc(c + Vector2(-38, -10), 8, PI, TAU, 8, INK, LINE)  # happy closed eyes
			draw_arc(c + Vector2(-2, -10), 8, PI, TAU, 8, INK, LINE)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-44, 12), c + Vector2(4, 12), c + Vector2(-20, 34)]), ROSE)
			_text(c + Vector2(34, -30), "HA HA")
			_text(c + Vector2(44, 0), "ha!")
		"snack":  # golgappe on a leaf plate
			_ellipse(c + Vector2(0, 30), Vector2(85, 22), LEAF)
			for k: int in 4:
				var p: Vector2 = c + Vector2(-48 + k * 32, 12)
				draw_circle(p, 16, WARM)
				_ring(p, 16)
				draw_circle(p + Vector2(0, -4), 5, Color(0.6, 0.4, 0.25))  # the hole for the pani
			_text(c + Vector2(-30, -40), "Rs 2")
		"home":  # a tiny house next to the railway line
			draw_rect(Rect2(c + Vector2(-70, -20), Vector2(70, 55)), ROSE)
			draw_rect(Rect2(c + Vector2(-70, -20), Vector2(70, 55)), INK, false, LINE)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-78, -20), c + Vector2(-35, -55), c + Vector2(8, -20)]), WARM)
			draw_polyline(PackedVector2Array([c + Vector2(-78, -20), c + Vector2(-35, -55), c + Vector2(8, -20)]), INK, LINE)
			draw_rect(Rect2(c + Vector2(-45, 5), Vector2(20, 30)), INK, false, 2.0)
			draw_line(c + Vector2(-100, 50), c + Vector2(110, 50), INK, LINE)  # rails
			draw_line(c + Vector2(-100, 62), c + Vector2(110, 62), INK, LINE)
			for k: int in 8:
				draw_line(c + Vector2(-95 + k * 28, 46), c + Vector2(-95 + k * 28, 66), INK, 2.0)
		"lost_game":  # a game screen saying GAME OVER, and a tear
			draw_rect(Rect2(c + Vector2(-80, -50), Vector2(130, 85)), Color(0.25, 0.22, 0.3))
			draw_rect(Rect2(c + Vector2(-80, -50), Vector2(130, 85)), INK, false, LINE)
			_text(c + Vector2(-66, -5), "GAME OVER")
			draw_rect(Rect2(c + Vector2(-30, 35), Vector2(30, 15)), INK)  # stand
			draw_colored_polygon(PackedVector2Array([c + Vector2(85, -20), c + Vector2(76, 5), c + Vector2(94, 5)]), SKY)  # a tear
			draw_circle(c + Vector2(85, 8), 9, SKY)
		"phone":  # a phone ringing: "Maa calling"
			draw_rect(Rect2(c + Vector2(-35, -60), Vector2(70, 120)), Color(0.25, 0.22, 0.3))
			draw_rect(Rect2(c + Vector2(-35, -60), Vector2(70, 120)), INK, false, LINE)
			draw_rect(Rect2(c + Vector2(-27, -48), Vector2(54, 85)), SKY)
			_text(c + Vector2(-24, -20), "Maa")
			draw_circle(c + Vector2(-12, 22), 9, LEAF)
			draw_circle(c + Vector2(12, 22), 9, ROSE)
			for k: int in 3:  # ring ring
				draw_arc(c + Vector2(40, -40), 10 + k * 10, -1.2, 0.2, 8, INK, 2.0)
		_:  # "stars"
			draw_circle(c + Vector2(70, -40), 22, WARM)
			draw_circle(c + Vector2(80, -48), 19, Color(0.98, 0.95, 0.88))  # crescent moon
			for p: Vector2 in [Vector2(-80, -45), Vector2(-30, -60), Vector2(10, -25), Vector2(-60, 5), Vector2(30, 20), Vector2(-15, 40)]:
				_star(c + p, 9.0)
			draw_line(c + Vector2(-100, 65), c + Vector2(100, 65), INK, LINE)  # the roof


func _ring(center: Vector2, radius: float) -> void:
	draw_arc(center, radius, 0.0, TAU, 40, INK, LINE)


func _ellipse(center: Vector2, radii: Vector2, fill: Color) -> void:
	var points: PackedVector2Array = PackedVector2Array()
	for k: int in 33:
		var a: float = TAU * k / 32.0
		points.append(center + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	draw_colored_polygon(points.slice(0, 32), fill)
	draw_polyline(points, INK, LINE)


func _wave(from: Vector2, to: Vector2) -> void:
	var points: PackedVector2Array = PackedVector2Array()
	var side: Vector2 = (to - from).orthogonal().normalized() * 6.0
	for k: int in 13:
		var t: float = k / 12.0
		points.append(from.lerp(to, t) + side * sin(t * TAU * 1.5))
	draw_polyline(points, INK, 2.0)


func _star(center: Vector2, radius: float) -> void:
	var points: PackedVector2Array = PackedVector2Array()
	for k: int in 11:
		var a: float = -PI / 2.0 + k * PI / 5.0
		var r: float = radius if k % 2 == 0 else radius * 0.45
		points.append(center + Vector2(cos(a), sin(a)) * r)
	draw_colored_polygon(points.slice(0, 10), WARM)
	draw_polyline(points, INK, 2.0)


func _text(at: Vector2, text: String) -> void:
	draw_string(ThemeDB.fallback_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, INK)
