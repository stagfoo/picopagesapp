# PicoPages

A personal arcade for self-contained HTML apps. Every page is a single
self-contained HTML file — a flashcard deck, a recipe tracker, a taiko
drum game, a little tool — and it lives on your phone. No account, no
server, no feed.

## What it is

- **Your pages, on a shelf.** Import an `.html` file or a `.zip` and it
  becomes an entry on the home grid. Tap it and it opens.
- **Offline-first.** Pages are stored on the device. Nothing is uploaded
  anywhere.
- **Private.** No account, no analytics, no server. What you put on the
  shelf stays on the phone.
- **Make your own.** Write HTML yourself, or copy a prompt out to an AI
  app, save the HTML it generates, and import it as a page.

## Installing with Obtainium

[Obtainium](https://github.com/ImranR98/Obtainium) tracks the GitHub releases
and installs updates, which beats downloading an APK by hand every time.

**Add it:** [obtainium://app/…](obtainium://app/%7B%22id%22%3A%22com.picopages.app%22%2C%22url%22%3A%22https%3A%2F%2Fgithub.com%2Fstagfoo%2Fpicopagesapp%22%2C%22author%22%3A%22stagfoo%22%2C%22name%22%3A%22PicoPages%22%7D) — or paste
`https://github.com/stagfoo/picopagesapp` into Obtainium's Add App screen. No extra settings
are needed, because releases are shaped to Obtainium's defaults:

- **The tag is exactly the version** — `1.0.1`, not `v1.0.0-4fdcb7e`. Obtainium
  compares the version a release advertises against the version Android reports
  for the installed app, and can only do that when the two are the same shape.
- **Every release bumps the version and the build number**, so there is always
  something to compare and Android always has a reason to treat the APK as an
  update.
- **One APK asset per release**, so no `apkFilterRegEx` is needed.

Releases are release builds, arm64-only, signed with the committed
`debug.keystore` so they install as updates over anything built before.

Releases before `1.0.1` used the old `v1.0.0-<sha>` tag format and will not
compare cleanly; the first Obtainium-tracked version is `1.0.1`.

## Developing

```sh
flutter run
flutter build apk --release
```

## Release signing

Release builds use the real upload key when one is configured, and the
committed `debug.keystore` otherwise (what the Obtainium releases above use).
The key itself never goes in the repo.

Locally, create `android/key.properties` (gitignored):

```properties
storeFile=/absolute/path/to/upload-keystore.jks
storePassword=...
keyAlias=upload
keyPassword=...
```

or set `PICOPAGES_KEYSTORE_PATH`, `PICOPAGES_KEYSTORE_PASSWORD`,
`PICOPAGES_KEY_ALIAS` and `PICOPAGES_KEY_PASSWORD`.

Switching an existing install from the debug key to the upload key is a
signature change: Android won't install it as an update, so Obtainium users
would need to uninstall first. Play builds are a separate install anyway
(Play App Signing re-signs them).

## CI

- **Build** (`build.yml`, manual): analyze, test, debug APK.
- **Release build** (`release-build.yml`, manual): analyze, test, then a
  release AAB and an arm64 release APK as workflow artifacts. Signed with the
  upload key when the `PICOPAGES_KEYSTORE_BASE64` / `PICOPAGES_KEYSTORE_PASSWORD`
  / `PICOPAGES_KEY_ALIAS` / `PICOPAGES_KEY_PASSWORD` secrets exist, else with
  the debug key. It publishes nothing.
