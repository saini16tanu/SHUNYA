class_name ScreenEffects
extends CanvasLayer
## Autoload "ScreenFX": full-screen effects, drawn as cheap 2D lines (SHUNYA's ink-and-thread look).
##
## stitch(flat): the Aayam Chakra switch. Fold (3D -> 2D): glowing purple ink threads sew across
## the screen, then pull together into one line, dragging the world flat. Unfold (2D -> 3D): the
## threads spring apart from that line and unstitch into broken dashes. Under 0.6 s.
## paper_fade(): the screen turns to plain paper and fades back (respawn after a fall).

const STITCH_SECONDS: float = 0.55
const THREADS: int = 7
const GLOW: Color = Color(0.62, 0.36, 1.0, 0.28)
const CORE: Color = Color(0.86, 0.74, 1.0, 0.95)
const PAPER: Color = Color(0.96, 0.93, 0.86)

var _canvas: Control
var _paper: ColorRect
var _t: float = -1.0  ## time into the current stitch; < 0 = none
var _folding: bool = true
var _offsets: Array[float] = []
var _paper_tween: Tween


func _ready() -> void:
	layer = 12
	process_mode = Node.PROCESS_MODE_ALWAYS
	_paper = ColorRect.new()
	_paper.color = PAPER
	_paper.modulate.a = 0.0
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_paper)
	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_draw_threads)
	add_child(_canvas)
	DimensionManager.dimension_changed.connect(_on_dimension_changed)
	set_process(false)


func stitch(flat: bool) -> void:
	_folding = flat
	_t = 0.0
	_offsets.clear()
	for i: int in THREADS:
		_offsets.append(randf_range(-0.04, 0.04))
	set_process(true)


func is_stitching() -> bool:
	return _t >= 0.0


## The screen becomes paper at once, then fades back in `seconds`.
func paper_fade(seconds: float = 0.4) -> void:
	if _paper_tween != null and _paper_tween.is_valid():
		_paper_tween.kill()
	_paper.modulate.a = 1.0
	_paper_tween = create_tween()
	_paper_tween.tween_interval(0.06)
	_paper_tween.tween_property(_paper, "modulate:a", 0.0, seconds).set_trans(Tween.TRANS_SINE)


func paper_amount() -> float:
	return _paper.modulate.a


func _process(delta: float) -> void:
	_t += delta
	if _t >= STITCH_SECONDS:
		_t = -1.0
		set_process(false)
	_canvas.queue_redraw()


func _on_dimension_changed(_old_dim: DimensionSystem.Dim, new_dim: DimensionSystem.Dim) -> void:
	stitch(new_dim == DimensionSystem.Dim.D2)


func _draw_threads() -> void:
	if _t < 0.0:
		return
	var size: Vector2 = _canvas.size
	var p: float = clampf(_t / STITCH_SECONDS, 0.0, 1.0)
	var mid: float = size.y * 0.5
	for i: int in THREADS:
		var home: float = size.y * (float(i) + 1.0) / float(THREADS + 1) + _offsets[i] * size.y
		var sew: float  ## how much of the width the thread covers
		var pull: float  ## 0 = at its own height, 1 = pulled into the middle line
		var zig: float  ## stitch zig-zag size
		var alpha: float
		var broken: float = 0.0  ## unstitching: gaps opening in the thread
		if _folding:
			sew = ease(clampf(p / 0.4, 0.0, 1.0), 0.4)
			pull = ease(clampf((p - 0.35) / 0.5, 0.0, 1.0), 2.4)
			zig = 9.0 * (1.0 - pull)
			alpha = 1.0 - clampf((p - 0.8) / 0.2, 0.0, 1.0)
		else:
			sew = 1.0
			pull = 1.0 - ease(clampf(p / 0.45, 0.0, 1.0), 0.35)
			zig = 9.0 * (1.0 - pull)
			broken = clampf((p - 0.4) / 0.6, 0.0, 1.0)
			alpha = 1.0 - broken * broken
		var y: float = lerpf(home, mid, pull)
		var from_right: bool = i % 2 == 1
		var points: PackedVector2Array = PackedVector2Array()
		var step: float = 34.0
		var count: int = ceili(size.x * sew / step) + 1
		for k: int in count:
			var x: float = minf(k * step, size.x * sew)
			if from_right:
				x = size.x - x
			points.append(Vector2(x, y + (zig if k % 2 == 0 else -zig)))
		if points.size() < 2:
			continue
		var glow: Color = Color(GLOW, GLOW.a * alpha)
		var core: Color = Color(CORE, CORE.a * alpha)
		if broken <= 0.0:
			_canvas.draw_polyline(points, glow, 7.0)
			_canvas.draw_polyline(points, core, 2.0)
		else:
			for k: int in points.size() - 1:  # unstitch: each stitch shrinks toward its middle
				var a: Vector2 = points[k]
				var b: Vector2 = points[k + 1]
				var c: Vector2 = (a + b) * 0.5
				var keep: float = 1.0 - broken
				_canvas.draw_line(c.lerp(a, keep), c.lerp(b, keep), glow, 7.0)
				_canvas.draw_line(c.lerp(a, keep), c.lerp(b, keep), core, 2.0)
