# PicoPages design principles

Adapted from [dumbui](https://dumbui.wtf)'s principles, applied to PicoPages specifically. Each one below is marked with its current status so this doc doesn't drift from what's actually built.

## Internet as a tap — **built**

Every imported app's internet is **off by default**, enforced by the WebView itself: the app's local server sends a Content-Security-Policy that only lets the page reach its own origin (`lib/services/network_policy.dart`). A wifi icon in the app's title bar is both the toggle and the always-visible indicator; the overflow menu holds a per-app "Allowed sites" list for apps that need one API but not the whole internet. The sandbox prompt's "Fetch from the internet" capability tells an AI to build fetch-then-cache apps: render from a localStorage cache (`<app>-cache-v1` + `<app>-cache-synced-at`), fetch only on an explicit user action, and show "Last updated …" instead of pretending to be live. Background: BRAINSTORM_INTERNET_TAP.md.

## No login, no accounts — **already true, worth stating as a hard rule**

PicoPages is single-user and every app is sandboxed to its own local folder — there's no server to log into in the first place. This should stay a hard constraint as features get added: no auth flows, no accounts, no "sign in to sync."

## Non-internet sharing — **partly built**

There's no cloud sync in PicoPages by design (see above), which makes offline transfer between devices genuinely useful rather than a novelty. Proposal: a "generate QR code encoding this app's exported data" pattern (or a local-network transfer, similar in spirit to the existing Tailscale-based APK sharing used during development) so state can move device-to-device with zero internet involved.

Built: pages (not their saved data) can go to a friend on the same Wi-Fi with "Share nearby" — a QR code pointing at a one-session, token-guarded LAN server. Moving an app's saved data, and live multiplayer, are still open (BRAINSTORM_LOCAL_SHARING.md).

## Old-ugly-is-new-cute / early-internet aesthetic — **already the default direction**

Overlaps with the dither/checkerboard/bloom-glow look already used for the home grid (pink checkerboard background, soft blurred bloom blobs, glossy rounded icons, DSi/3DS-style organize mode). Worth stating explicitly: this is PicoPages' default visual direction unless a specific app calls for something else.

## "Unable to sunset" — **already true, worth naming explicitly**

No dependency on any service that can shut down and take the app with it — no external APIs, no accounts, no cloud backend. Every imported app runs off its own local HTML/JS/CSS plus the sandbox's localStorage-via-Hive and `/uploads` endpoints, both served entirely on-device. Worth calling out explicitly so it stays true as things get added — e.g. resist the temptation to add a "cloud sync" feature that quietly reintroduces a dependency on someone else's server.

## Draggable "toy" feel — **taste note, not a hard rule**

Good general UX instinct for interactive apps (drag-to-arrange, physical-feeling manipulation) — already present in the home grid's organize mode (long-press, wiggle, drag-to-reorder, resize via the edit banner). Less of a rule to enforce on every imported app and more a taste note: when an app has draggable/arrangeable content, lean into that physicality rather than flattening it into plain buttons and forms.
