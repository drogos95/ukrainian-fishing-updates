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

## GitHub Actions

After the workflow has been reviewed and merged, the repository owner can run **Publish fish update 0.40.34** from `main` in the Actions tab.

1. Leave `publish` unchecked to verify the original candidate ZIP, the tested HTML checksum, and the signature and HTML checksum of the current 0.40.33 update. This run uses read-only access.
2. After reviewing the candidate and the verification result, run the workflow again with `publish` checked to approve release. The workflow repeats the checks, signs the new manifest with the existing `FISH_SIGNING_KEY`, verifies the signature with the existing public key, and pushes `game-0.40.34.html` and `update.json` together in one commit.
3. Check the [live update manifest](https://raw.githubusercontent.com/drogos95/ukrainian-fishing-updates/main/update.json), then test the Android update with a progress backup. Confirm the app reports 0.40.34 and reloads the existing save.

The candidate artifact expires on 2027-02-26. If it becomes unavailable, test a new candidate and record its run, artifact ID, source commit, and ZIP checksum for review.

No publication or signing is performed by this document. Owner approval alone does not publish the candidate. Continue development and read-only tests while publication is unavailable.
