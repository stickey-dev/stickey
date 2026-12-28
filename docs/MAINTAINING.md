# Maintaining SticKey

Notes for whoever picks up the project next, human or agent: how it fits together, why it is built
this way, how to ship it, and what is still open. Read [CONTRIBUTING.md](../CONTRIBUTING.md) first
for building and the privacy check.

## What SticKey is

A native AppKit menu bar app (no dependencies) that turns hold-to-talk keys into tap-to-toggle.
Claude's desktop voice mode listens only while Right ⌘ is held; SticKey holds it for you.

- **Tap Right ⌘** (under 0.3 s, no other key) → SticKey holds the key down. Tap again → release.
  A normal long hold still works as usual.
- **Remote buttons**: a token-protected HTTP server (port 8765 by default) and `stickey://` links,
  so a smart-home button, Stream Deck, Shortcut or script can latch and release. See [buttons.md](buttons.md).
- **Keys**: Right ⌘ (default), Right ⌥, Right ⌃, Right ⇧, fn / Globe, or Right ⌘ + ⌥ together
  (one tap holds both, the next releases both; used by some apps for a second voice mode).
- **Latched state is visible and safe**:
  - menu bar icon fills and drops while latched; a "Listening" badge pill shows at the top of the screen;
  - typing or clicking while latched releases first, then lets the keystroke or click through;
  - Enter while latched releases, waits (default 1 s, menu "Enter Sends After"), then sends a fresh Return;
  - optional release after N seconds of silence (microphone level only, nothing recorded);
  - safety release after 2 minutes by default (menu: 30 s to 10 min, or Never).
- **First launch**: a welcome window with an animated walkthrough of the permission steps and a
  one-click link straight to System Settings → Privacy & Security → System & App Protection Override.

## How it works (the non-obvious parts)

- Key presses are synthetic `CGEvent` `.flagsChanged` events posted at `.cghidEventTap`, with flags
  `flagMask | deviceMask | 0x100` and the real keyboard type (`LMGetKbdType()`). Without the device
  mask and keyboard type, Claude ignores them. Every event SticKey posts is marked with
  `eventSourceUserData = 0x5354_4B59` so SticKey's own taps can let them through.
- Event taps: an active `flagsChanged` tap for tap-to-latch, a listen-only `keyDown` tap (must stay
  listen-only: an active tap on every keystroke made typing lag), and a "guard" tap on key and mouse
  down that exists only while latched.
- To read modifier state in tests use `CGEventSource.flagsState(.combinedSessionState)`;
  `.hidSystemState` does not show synthetic events.
- Remote endpoints: `GET /status`, `POST /toggle`, `/latch` (`/down`), `/release` (`/up`), header `X-Token`.
- Code map: see the table in CONTRIBUTING.md, plus `ListeningBadge.swift` (badge pill),
  `SilenceWatcher.swift` (AVAudioEngine level watcher, -45 dBFS threshold), `WelcomeWindow.swift`
  and `SetupDemoView.swift` (first launch and the animated walkthrough).

## The permission (why it is scary, and why it can't be avoided)

Posting system-wide keystrokes needs **System & App Protection Override → Override System Protections**
on current macOS. The per-app option ("Choose Apps") was tested and the key press does not reach the
voice app. A virtual HID driver (the Karabiner approach) would need its own system extension approval,
which is heavier. Apple Developer ID signing does **not** remove this step; it only makes the download
open without the "unidentified developer" block and keeps the permission across updates for everyone.

## Signing and releases

- Local builds: sign with any stable identity so the permission survives rebuilds:
  `SIGN_IDENTITY=<cert name or SHA-1> SIGN_KEYCHAIN=<keychain> ./scripts/build.sh`, then copy
  `build/SticKey.app` to `/Applications`. The maintainer keeps a self-signed certificate in a
  separate keychain on their Mac; it is not in the repo and must never be.
- Releases: bump `VERSION`, commit, then `git tag -a vX.Y.Z -m "SticKey X.Y.Z" && git push origin vX.Y.Z`.
  The Build workflow builds on macOS, zips the app and creates the GitHub release with `SticKey.zip`.
  The site's Download button points at `releases/latest/download/SticKey.zip`.
- Release builds are ad-hoc signed today, so first launch needs right-click → Open.

## Website and domain

- `site/` is deployed by `.github/workflows/pages.yml` to GitHub Pages; the workflow also copies
  `docs/buttons.md` to `site/buttons/buttons.md`, which `/buttons` renders.
- The domain `stickey.dev` is registered at Cloudflare. Its records for the site (four GitHub Pages
  A records and `www` → `stickey-dev.github.io`) are **Proxied**, so Cloudflare serves HTTPS.
  GitHub never issued its own certificate for the domain, which is why the proxy is on. Mail records
  stay DNS-only: `hello@stickey.dev` forwards through Cloudflare Email Routing.
- The org avatar and the repo social preview live in GitHub settings, not in the repo; the social
  preview image is the same as `site/assets/og.png`. `scripts/make_icon.swift` draws the app icon.

## Privacy rules (non-negotiable)

- Commits are authored as `SticKey <hello@stickey.dev>`; set `git config user.name SticKey` and
  `git config user.email hello@stickey.dev` in a fresh clone.
- `git config core.hooksPath .githooks` and install gitleaks. Never use `--no-verify`.
- The private names list lives only on the maintainer's Mac (see `privacy_check.py`); real names go
  there, never into `privacy-allow.txt`. Use example.com addresses, made-up names, `192.168.1.20` and
  `YOUR_TOKEN` in docs.
- No personal tokens, home IP addresses, smart-home device ids or signing material in the repo.

## Open items

- Verify **Enter sends** in real use: does Return always arrive after the dictated text? If not,
  raise the default wait or detect when text has landed.
- Verify **release after silence** with microphone permission granted; tune the -45 dBFS threshold.
- **Apple Developer ID** signing and notarization in the release workflow (needs a paid Apple
  Developer Program membership and secrets in GitHub).
- Combo key: right now Right ⌘ triggers both plain and combo mode; consider a separate trigger
  (for example tap Right ⌥ for ⌘ + ⌥) so both are usable at once.
- Menu bar icon can hide behind the notch on crowded menu bars; consider a hint in the welcome window.
- Ideas: Homebrew cask, auto-update (Sparkle), per-app key profiles, localization.
