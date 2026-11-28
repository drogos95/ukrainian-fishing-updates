# BETA 0.40.34 — release handoff

Status: tested candidate, not published. The live channel remains 0.40.33.

## Changes
- Four new HD fish illustrations: Синець, Чебачок амурський, Сомик американський, Бичок-гонець.
- 71 of 103 catalogue images in HD.
- Equipment resale at 50% of standard price, with confirmation and protections for active, starter and last equipment items.

## Test evidence
- [Successful candidate run 46161144617](https://github.com/drogos95/ukrainian-fishing-updates/actions/runs/46161144617).
- Source commit: 5d9677495497da5c0184d2f99720e85e88b92e88.
- Unsigned candidate artifact: 15270170809; SHA-256 of ZIP: d1a945e49738a1a3fa3470ca19e862ec7e926b2dae4a3db3ab0199e6b0fcd761.
- Mobile Chromium regression: 20 locations, 60 casts, 38 menu checks, 180 weight checks, 103 decoded images, nine resale categories, cancellation, active-item and duplicate-sale protection, save reload.
- Physical Android testing and direct migrations from distant older versions are not yet verified for this candidate.

## Release gates
1. Review candidate and changes.
2. Confirm release approval by repository owner through an authorized release process.
3. Approved signing and publication process must be available and must retain existing signature and checksum verification. No key changes.
4. Verify live update manifest and test in the Android app, with a progress backup.

No publication or signing is performed by this document. Owner approval alone does not publish the candidate. Continue development and read-only tests while publication is unavailable.
