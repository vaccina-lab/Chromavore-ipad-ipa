# CHROMAVORE v72 — iOS wrapper

Native `WKWebView` shell around the single-file CHROMAVORE v72 dither studio.

- Camera / microphone / Photos usage descriptions set.
- Screen never sleeps while open (`isIdleTimerDisabled`).
- Loads the bundled app from `http://127.0.0.1` (secure context) so `getUserMedia` works.
- CI (`.github/workflows/build-ipa.yml`) builds an **unsigned** IPA on a macOS runner and attaches it to the `v72` release.

## Install
Download `Chromavore-unsigned.ipa` from Releases, then sign/install with Sideloadly, AltStore, or TrollStore.
