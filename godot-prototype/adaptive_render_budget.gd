extends RefCounted
# Visual-only frame budget. No dependency on physics, gameplay or save data.
const HEIGHTS: Array[int] = [720, 648, 576, 540]
const WINDOW_SECONDS: float = 2.0
const LOWER_FPS: float = 52.0
const RECOVER_FPS: float = 58.0
const RECOVERY_WINDOWS: int = 4
# The original four presets retain their pixel budgets. Ultra can
# spend additional headroom only after selecting it explicitly.
const DETAIL_HEIGHTS := [720,864,960,1080,1200]
const EXTRA_WINDOWS := 6
var boost_limit := 2
var retry_windows := 0
var ultra := false
var boost := 0
var tier: int = 0
var elapsed: float = 0.0
var frames: int = 0
var good_windows: int = 0
var last_fps: float = 0.0
var target := 60.0
var late := 0

func select(index: int, adaptive: bool, floor_tier: int, display_height := 0) -> void:
	boost_limit = 4 if display_height>=1200 else 3 if display_height>=1080 else 2
	retry_windows = 0
	ultra = index==4
	tier = clampi(floor_tier,0,3) if adaptive else [0,3,1,0,0][index]
	boost = 1 if ultra and tier==0 else 0
	reset_samples()

func apply_thermal(floor_tier: int) -> bool:
	if floor_tier<=tier:
		return false
	boost = 0
	tier = clampi(floor_tier,0,3)
	reset_samples()
	return true

func reset_samples() -> void:
	elapsed = 0.0
	frames = 0
	good_windows = 0
	last_fps = 0.0
	late = 0

func render_size(aspect: float) -> Vector2i:
	var h: int = DETAIL_HEIGHTS[boost] if tier==0 and ultra else HEIGHTS[tier]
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
	var clean := late==0
	retry_windows = maxi(0,retry_windows-1)
	late = 0
	elapsed = 0.0
	frames = 0
	var previous: int = tier
	var previous_boost := boost
	if stalling or last_fps < LOWER_FPS*target/60.0:
		if boost>0:
			# Shed supersampling before culling near foliage or shadows.
			if boost>2:
				retry_windows = 15
			boost = 0 if stalling else boost-1
		else:
			tier = mini(tier + 1, HEIGHTS.size() - 1)
		good_windows = 0
	elif last_fps >= RECOVER_FPS*target/60.0:
		# Top two steps need twelve seconds without a late frame. If a
		# device cannot sustain one, delay retrying to avoid oscillation.
		var extra := ultra and boost>=2
		if extra and (not clean or retry_windows>0 or boost>=boost_limit):
			good_windows = 0
			return false
		good_windows += 1
		if good_windows >= (EXTRA_WINDOWS if extra else RECOVERY_WINDOWS):
			if tier>0:
				tier -= 1
			elif ultra:
				boost = mini(boost+1,boost_limit)
			good_windows = 0
	else:
		good_windows = 0
	return tier != previous or boost != previous_boost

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
