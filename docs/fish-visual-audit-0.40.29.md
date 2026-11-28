# Visual catalogue audit — 0.40.29 (pre-0.41.0)

Baseline: 6c8c18b5188a6c9b00efd6fc7bd71d493fff93cd. [Successful regression and contact sheets](https://github.com/drogos95/ukrainian-fishing-updates/actions/runs/46155904521).

## Verified
- 103 distinct raster entries, 52 full-size HD (1280×960), 103 transparent thumbnails (240×180), none missing.
- Remaining: 48 biological entries (640×400), 3 debris entries (540×420).
- 20 locations; 20 float, 20 spinning and 20 feeder casts; 38 menu checks; 180 weight checks; save reload and no uncaught browser errors. Chromium mobile emulation, not a physical Android device.
- Signed manifest and HTML SHA-256 verified.

## Artwork queue
Visual triage of all ten contact sheets; anatomy flags are preliminary, not a taxonomic validation. Compare against identified species references before creating each asset.

1. Priority anatomy/quality: f90 глось (flatfish body and both eyes on ocular side); f66 мерланг (three dorsal and two anal fins, body shape); f102 севрюга and f101 осетер російський (distinct rostrum, scute rows, silhouette); f9 сом (already HD, review European wels body, long anal fin and tail); f65 луфар, f41 клепець, f49 бичок-бабка, f50 бичок-головач, f55 тюлька, f68 піленгас, f69 оселедець чорноморський, f74 кефаль гостроніс (visible pixelation or uncertain diagnostic details).
2. Framing / undersized subjects: f77–f81, f83–f89, f95, f96, f99, f100. Preserve shape of rays and pipefish; avoid stretching.
3. Remaining legacy fish: f31, f37, f38, f39, f40, f47, f48, f51, f53, f54, f58, f60, f61, f63, f70, f71, f72, f73, f75, f76. Review species-specific morphology and upgrade.
4. Debris: f21, f22, f23; not biological entries. Upgrade separately.

## Acceptance
Keep existing IDs and all gameplay/save data. Transparent WebP RGBA at 1280×960 with 240×180 thumbnail; no clipping, no opaque backgrounds, unique image per entry. Do not simply upscale pixelated assets. Review contact sheets against species references, then run full regression and verify signed publication through existing release process. Never modify previous release HTML or Shell 6 bootstrap. Do not publish until the candidate is ready.

This report does not modify game data, artwork, manifest or APK.
