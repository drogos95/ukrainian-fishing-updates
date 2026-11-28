# 0.40.41 maintenance audit

- Keep all already published HTML files intact, including the Android shell baseline.
- Old fish packages 0.40.29–0.40.33 are still explicitly referenced by historical workflows; do not remove them until those workflows are retired.
- Integrated packages 0.40.34–0.40.35 and gameplay requests 0.40.36–0.40.40 are removed from the working tree, not from Git history.
- Test workflow now covers gameplay request files and all Python patch helpers.
- Candidate builder checks the signed baseline, avoids rewriting unchanged artwork, validates all embedded images and reports exact duplicates and static duplicate IDs.
- Existing mobile Chromium regression suite remains in place. Device FPS, Android WebView integration and long-term memory usage still require physical testing.
