# PicoPages launch recommendations

Where PicoPages stands against a Google Play launch, and what's left. Built
from the "[PicoPages]" cards on the Stagfoo Studio board (master task list,
2026-12-04). The original Muse draft of this file wasn't found in any repo or
local folder, so this version was rebuilt from those issues and the code on `main`.

## Done on main

| Area | Issue | What shipped |
|---|---|---|
| Security | #8 | Zip-slip fixed for page imports and backup restore (names, `..`, absolute paths, symlinks). |
| Network posture | #9, #19 | Per-app internet toggle (CSP, off by default), allowed-sites list, fetch-then-cache prompt convention. |
| Catalogue | #14 | Search + favourites on the home grid. |
| First run | #17 | One-screen onboarding: offline, private, your files, no account. |
| Sharing | #5, #7, #13 | Share out (.html/.zip), receive shares/opens, "Share nearby" QR over LAN. |
| AI loop | #15 | Create a page from pasted HTML. |
| Release | #10, #16 (CI part) | Upload-key signing config (no key committed); manual release-build workflow producing AAB + APK artifacts. |
| Play target | #12 | Verified targetSdk 36 / compileSdk 36 under Flutter 3.47.0. |

## Decisions still needed from Al

1. **Starter-pack contents (#2).** Play's minimum-functionality review will
   ask what the app does with no user content. The mechanism is built (#4);
   pick 3–5 pages and drop them in `assets/starter_pack/`.
2. **Network posture (#3).** The code ships "off by default, toggle per app".
   Alternatives: launch open-network and disclose it (simplest, weakest
   privacy claim), or keep off-by-default but migrate pages imported before
   the update to "on" (no breakage for existing installs).
3. **Paid packs via IAP (#18).** Post-launch. Needs a Play merchant account,
   a pack catalogue and owned-marking; keep the app free.

## Before submitting to Play

1. Create the upload keystore and enrol in Play App Signing (#10).
2. Store paperwork (#11): PRIVACY.md ("no data collected, everything
   on-device"), a LICENSE, listing screenshots of real pages, feature graphic,
   description leading with offline/privacy.
3. Data-safety form: no data collected or shared. Mention that pages can
   reach the internet only when the user turns it on for that page.
4. Internal track, then a closed test of 12 testers for 14 days (#16) before
   production.
5. Test on a real phone: share in/out, Share nearby on the same Wi-Fi, the
   internet toggle, onboarding on a clean install.

## Risks worth naming

- Changing the release signing key means existing Obtainium installs can't
  update in place. Keep Obtainium on the debug key, or tell those users to
  reinstall once.
- With the toggle off by default, pages that need the internet (CDN scripts,
  APIs) break silently until it's turned on. Onboarding and the title-bar
  icon explain it, but expect "it stopped working" reports.
