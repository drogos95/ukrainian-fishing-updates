extends RefCounted
# Visual-only frame budget. No dependency on physics, gameplay or save data.
const HEIGHTS: Array[int] = [720, 648, 576, 540]
const WINDOW_SECONDS: float = 2.0
const LOWER_FPS: float = 52.0
const RECOVER_FPS: float = 58.0
const RECOVERY_WINDOWS: int = 4
var tier: int = 0
var elapsed: float = 0.0
var frames: int = 0
var good_windows: int = 0
var last_fps: float = 0.0
var target := 60.0
var late := 0

func reset_samples() -> void:
	elapsed = 0.0
	frames = 0
	good_windows = 0
	last_fps = 0.0
	late = 0

func render_size(aspect: float) -> Vector2i:
	var h: int = HEIGHTS[tier]
	return Vector2i(maxi(1, roundi(float(h) * aspect)), h)

# Use actual rendered-frame deltas, not the fixed physics timestep.
# Discard pauses/stalls rather than interpreting app resume as sustained load.
func sample(delta: float, frame_cap := 60) -> bool:
	# An intentional 30 or 45 Hz limit is a healthy frame rate. Higher
	# caps retain the previous 60 Hz visual target for battery life.
	var goal := float(frame_cap) if frame_cap>0 and frame_cap<60 else 60.0
	if target!=goal:
		reset_samples()
		target = goal
	if not is_finite(delta) or delta <= 0.0 or delta > 0.25:
		reset_samples()
		return false
	elapsed += delta
	frames += 1
	if delta>1.52/target:
		late += 1
	if elapsed < WINDOW_SECONDS:
		return false
	last_fps = float(frames) / elapsed
	var stalling := late*10>=frames
	late = 0
	elapsed = 0.0
	frames = 0
	var previous: int = tier
	if stalling or last_fps < LOWER_FPS*target/60.0:
		tier = mini(tier + 1, HEIGHTS.size() - 1)
		good_windows = 0
	elif last_fps >= RECOVER_FPS*target/60.0:
		good_windows += 1
		if good_windows >= RECOVERY_WINDOWS:
			tier = maxi(tier - 1, 0)
			good_windows = 0
	else:
		good_windows = 0
	return tier != previous

static func verify_policy() -> bool:
	var p = new()
	if p.render_size(0.5625) != Vector2i(405,720):
		return false
	for i in range(90):
		p.sample(1.0 / 40.0)
	if p.tier != 1 or p.render_size(0.5625) != Vector2i(365,648):
		return false
	for i in range(800):
		p.sample(1.0 / 40.0)
	if p.tier != HEIGHTS.size() - 1 or p.render_size(0.5625).y != 540:
		return false
	for i in range(350):
		p.sample(1.0 / 55.0)
	if p.tier != 3:
		return false
	for i in range(240):
		p.sample(1.0 / 60.0)
	p.sample(1.5)
	for i in range(240):
		p.sample(1.0 / 60.0)
	if p.tier != 3:
		return false
	for i in range(600):
		p.sample(1.0 / 60.0)
	if p.tier != 2:
		return false
	for i in range(1800):
		p.sample(1.0 / 60.0)
	return p.tier == 0
