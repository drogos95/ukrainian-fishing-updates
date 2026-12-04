# Ukrainian Fishing — Godot LAB handoff
Updated 2026-12-04. Repository drogos95/ukrainian-fishing-updates. Work exclusively on lab-godot-prototype. Never modify main, lab-beta, production update channels, production signing keys or player saves as part of LAB work.

## Workflow
Small coherent packages; one commit per package, verify GitHub Actions before proceeding. User says "Зелене" to proceed, red means diagnose and repair first. Actions: https://github.com/drogos95/ukrainian-fishing-updates/actions?query=branch%3Alab-godot-prototype
Last verified green before this checkpoint: 38697679827105865c29cf3354eaba27b9011a47 (run 47291072437), original GLB tackle and visual flex. The split HUD commit bb05d553babdeb25ae3e280d4b87f4be78e2dd8a failed on setup_keepnet expecting HBoxContainer while receiving VBoxContainer. This checkpoint widens that argument to Container; CI and actual mobile appearance remain to be verified.

## Source and architecture
Godot 4.5.1, compatibility renderer, GDScript, Android ARM64. Original r247 HTML from lab-beta is pinned by SHA256 in .github/workflows/godot-lab.yml; extractor and Playwright exporter rebuild exact catalog/assets. 20 locations, 103 catalog entries (100 fish + 3 trash). Original UI reference screenshots, CSS/controls and rendering functions are produced as CI artifact original-fishing-ui-reference. Use those references rather than inventing an unrelated design.
Main gameplay: godot-prototype/main.gd. Catalog: game_catalog.gd. Native save: native_save.gd. Legacy import and immutable archive: legacy_save.gd, migration_state.gd, save_bridge.gd. Native rig: native_rig_3d.gd. CI ui_reference.cjs exports 16 original procedural rod meshes and 6 reel sets to GLB with metadata; native view includes rotor/handle/spool motion, shader-based screen-space flex, line projected through guides. 2D rig remains fallback. Test results are headless, not evidence of correct actual GPU appearance or FPS on phone.

## Implemented foundations
Float, spinning, feeder; original catalog and inventory, wear, repair, resale, bait/feed stock, keepnet, fish records, orders, permits, travel, XP and discounts, many achievements, artifact exploration, research rewards, sonar inventory and school populations. Native save integrity and backup, legacy conversion with original JSON retained. Some rules are approximations; legacy fields not fully mapped remain in archive. The actual production Android migration has not been verified.
Original-style home navigation, initial compact fishing HUD, original rods/reels. Full original internal menus, images/icons, music/audio, haptics, weather/time-of-day, tutorial, worm digging, manual groundbait zones, actual sonar scanning/bottom profile and exact fishing balance remain incomplete. Do not claim full parity.

## Android LAB
Separate package ua.penguingames.fishing.godotlab, independent local progress, artifact fishing-godot-lab-android-arm64. APK export and signature verification work. Current signing is disposable unless the three GODOT_LAB_KEYSTORE_B64 / GODOT_LAB_KEY_ALIAS / GODOT_LAB_KEY_PASSWORD Actions secrets are configured. Never commit or disclose private signing material; persistent key setup requires authorized owner access, backup, and verification. Automatic in-game update channel not implemented. Different signing keys require reinstall; uninstall may erase LAB progress. Keep production untouched.

## Next steps
1. Verify this HUD repair, then mobile screenshot of original layout and native rig. Restore original interior menus and working controls, do not spend time polishing temporary photo effects.
2. Set up persistent LAB signing and an isolated update channel before relying on long-term test progress.
3. Start one real 3D location, Ros at Bila Tserkva. Preserve location IDs and normalized gameplay coordinates. Build shared water/current, shore, terrain, vegetation/wind, lighting and weather modules, separate simulation from scene geometry. Reuse existing original tackle meshes.
4. Benchmark on Android, profile draw calls, memory, frame pacing, GPU performance, loading and saves. Do not promise FPS without measurements.
5. Only after first location is accepted, extend shared systems to remaining 19 locations in a new chat if necessary.
