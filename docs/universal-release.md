# Universal release pipeline

The new workflow is opt-in, uses the existing OTA format and signing key, and does not change the currently published 0.40.34.

## One-time setup
1. Review the workflow and helper, merge the setup PR, and check the self-test.
2. In Actions, run **Universal fish update release** from main with publish unchecked. Without a release request it verifies the current live signature and HTML only; no secret is used.
3. Only after reviewing the setup and its test result, the repository owner can opt into automatic publication: Settings → Secrets and variables → Actions → Variables → New repository variable, name FISH_AUTO_PUBLISH, value true. Set it to false or remove it to stop automatic publication. This authorizes future valid release requests on main; keep main write access restricted to trusted contributors. It does not authorize publication of arbitrary commits.
4. Manual owner-approved publication remains available with the publish checkbox.

## Each future release
- Build and test the candidate in the existing Test fish update candidate workflow on main. The current builder supports fish packages; other game changes need to be integrated into that tested candidate pipeline and covered by regression tests.
- After the owner requests the specific release and reviews its changes, write release/next.json on main (do not create it for routine edits). The fields are base, target, run_id, artifact_id, source_commit, archive_sha256 and notes. The IDs and hash must refer to the exact successful test run and original ZIP.
- The push to release/next.json triggers verification and, only if the one-time opt-in is active, publication. A missing or stale request, failed test, mismatched source, wrong archive, invalid signature or checksum stops publication. Ordinary game edits do not publish automatically.
- The signing job rechecks the request, baseline, archive and current main, signs with FISH_SIGNING_KEY and verifies using the existing public key, then pushes the HTML and signed manifest together. Do not expose, change or copy the secret.
- Confirm the manifest and test the updated Android app with a save backup. Physical Android testing is not provided by this pipeline.

The automated path is not considered operational until its first real candidate release succeeds. The synthetic test uses a disposable key and no repository secrets.
