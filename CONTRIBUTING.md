# Contributing to SticKey

Thanks for helping. SticKey is a small native AppKit menu bar app with no dependencies beyond macOS, and it should stay that way.

## Build and run

```bash
./scripts/build.sh                     # build/SticKey.app (ad-hoc signed)
cp -R build/SticKey.app /Applications/  # install
open /Applications/SticKey.app
```

Ad-hoc builds lose the keyboard permission on every rebuild. Sign with a stable identity to keep it:
`SIGN_IDENTITY="My Cert" ./scripts/build.sh` (a self-signed code-signing certificate is enough).

For how it all works, releases, the website and open items, see [docs/MAINTAINING.md](docs/MAINTAINING.md).

## Where things are

| File | What it does |
|---|---|
| `Sources/SticKey/LatchKey.swift` | The keys SticKey can hold, with their key codes and modifier flags |
| `Sources/SticKey/KeyLatch.swift` | Posting key down/up system-wide, latch state, and the tap-to-latch keyboard tap |
| `Sources/SticKey/RemoteServer.swift` | The token-protected HTTP remote for buttons and automations |
| `Sources/SticKey/AppDelegate.swift` | Menu bar item, menu, `stickey://` links, permission and login item |
| `Sources/SticKey/Settings.swift` | Stored preferences and the remote token |
| `docs/buttons.md` | Button and automation guide (also published at stickey.dev/buttons) |
| `site/` | The website, deployed to GitHub Pages |

## Privacy check

Nothing personal or secret goes into this repository. Turn on the hooks once after cloning:

```bash
git config core.hooksPath .githooks
brew install gitleaks
```

Every commit and push then runs `scripts/privacy_check.py` (email addresses, phone numbers, screenshots,
database files, and gitleaks for secrets); CI runs the same check. Never skip it with `--no-verify`.
Use example.com addresses and made-up names in docs and examples.

## Pull requests

Keep them small and focused, describe how you tested on a real Mac, and mention the macOS version.
