# Bank locomotion — first playable sector

- Original Ros photo-to-world coordinate system remains immutable.
- A separate walk mode is available only when idle in the Ros 3D scene.
- Left touch drag supplies movement, right touch drag rotates view; tap
  "Стати тут" to keep the standing location and return to fishing.
- 1.6 m/s, actual bank triangle height + 1.65 m eye height, 12 m radius
  from original origin, dry-land polygon and 0.32 m shoreline clearance.
- Cast selection uses current camera ray and maps back to the original
  gameplay polygon. The render-only river extension remains non-fishable.
- No walking while a cast is active; no changes to cable physics or saves.
- First iteration: no gait animation, tree/building collision, or saved
  player pose; touch control needs device verification. No other locations.
