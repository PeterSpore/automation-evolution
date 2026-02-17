extends Node
## Day/night cycle with CanvasModulate.
## Autoload name: DayNight

const DAY_LENGTH := 240.0
const DAWN_START := 0.0
const DAY_START := 0.15
const DUSK_START := 0.60
const NIGHT_START := 0.75

const COLOR_DAWN := Color(1.0, 0.85, 0.6, 1.0)
const COLOR_DAY := Color(1.0, 1.0, 1.0, 1.0)
const COLOR_DUSK := Color(0.9, 0.55, 0.3, 1.0)
const COLOR_NIGHT := Color(0.35, 0.35, 0.65, 1.0)

var day_time := 0.05
var day_speed := 1.0
var canvas_modulate: CanvasModulate = null

func get_color(t: float) -> Color:
	if t < DAY_START:
		var f := (t - DAWN_START) / (DAY_START - DAWN_START)
		return COLOR_DAWN.lerp(COLOR_DAY, f)
	elif t < DUSK_START:
		return COLOR_DAY
	elif t < NIGHT_START:
		var f := (t - DUSK_START) / (NIGHT_START - DUSK_START)
		return COLOR_DUSK.lerp(COLOR_NIGHT, f)
	else:
		var f := (t - NIGHT_START) / (1.0 - NIGHT_START)
		return COLOR_NIGHT.lerp(COLOR_DAWN, f)

func get_phase() -> String:
	if day_time < DAY_START: return "Dawn"
	elif day_time < DUSK_START: return "Day"
	elif day_time < NIGHT_START: return "Dusk"
	else: return "Night"

func tick(delta: float) -> void:
	day_time += (delta / DAY_LENGTH) * day_speed
	if day_time >= 1.0:
		day_time -= 1.0
	if canvas_modulate:
		canvas_modulate.color = get_color(day_time)
