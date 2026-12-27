<p align="center"><img src="site/assets/icon.png" width="128" alt="SticKey icon"></p>

<h1 align="center">SticKey</h1>

<p align="center"><b>Tap instead of hold.</b><br>
SticKey makes any hold-to-talk key on your Mac sticky: tap once to start talking, tap again to stop.</p>

<p align="center"><a href="https://stickey.dev">stickey.dev</a> · <a href="docs/buttons.md">Button guide</a> · <a href="../../releases">Download</a></p>

---

Voice features like **Claude's voice mode**, dictation apps and push-to-talk tools often want you to
**hold** a key the whole time you speak. SticKey sits in your menu bar and turns that key into a toggle:

- **Tap** the key (right ⌘ by default): it stays held down for you.
- **Tap again**: released.
- **Hold** it like before: works exactly as it always did.
- **Use a button**: a smart-home remote, Stream Deck, Flic, iPhone shortcut or Apple Watch can latch and release it too.

It works with any app that listens for a held modifier key, because SticKey simply holds that key down
system-wide. Claude's voice mode on right ⌘ is the main example.

## Features

- Menu bar app; the icon fills in while the key is latched
- While latched, typing or clicking releases the key first; Enter releases and then sends
- A small on-screen badge shows while the key is held
- Optional: release after a few seconds of silence (uses the microphone level only; nothing is recorded)
- Choose the key: right ⌘, right ⌥, right ⌃, right ⇧, fn / 🌐, or right ⌘ + ⌥ together (for apps that listen for both)
- Tap-to-latch keeps your shortcuts working (right ⌘+C still copies)
- Auto-release after 30 s to 10 min, or never
- `stickey://toggle` links for Shortcuts, Raycast, Stream Deck, Keyboard Maestro…
- Optional HTTP remote with a token for Home Assistant and other buttons ([guide](docs/buttons.md))
- Launch at login
- No network access unless you turn the remote on; no analytics

## Install

**Download:** grab `SticKey.zip` from [Releases](../../releases), unzip, and move **SticKey.app** to
Applications. Releases aren't notarized yet, so the first time, right-click SticKey → **Open**.

**Build from source** (Xcode command line tools, macOS 13+):

```bash
git clone https://github.com/stickey-dev/stickey.git
cd stickey
./scripts/build.sh
cp -R build/SticKey.app /Applications/
```

## Permission

SticKey has to see and post keyboard events system-wide, so macOS asks for permission on first launch:

**System Settings → Privacy & Security → Accessibility** (on newer macOS: **System & App Protection
Override**) → add SticKey and allow it.

macOS's warning is generic and lists everything such apps *could* do. SticKey only watches for your
chosen key and holds or releases it. The code is short; read [`Sources/SticKey`](Sources/SticKey).

> **Building yourself?** Ad-hoc builds get a new identity every time, so macOS forgets the permission
> after each rebuild. Sign with any stable identity, even a self-signed certificate:
> `SIGN_IDENTITY="My Cert" ./scripts/build.sh`

## How it works

```
your key / button ─▶ SticKey ─▶ holds the key down system-wide (CGEventPost) ─▶ your voice app
```

- A quick tap of the chosen key (under 300 ms, no other key pressed in between) latches it.
  SticKey posts a key-down and keeps it held; the next tap posts the key-up.
- Ordinary keystrokes are only *observed* (listen-only tap), so typing never waits on SticKey.
- Events SticKey posts itself carry a marker so it never reacts to them.

## Buttons and automations

See **[docs/buttons.md](docs/buttons.md)** for Home Assistant (Zigbee, Z-Wave and Matter buttons
like IKEA SYMFONISK), Apple Shortcuts and Apple Watch, Stream Deck, Flic, Raycast, Hammerspoon,
Node-RED and curl.

## FAQ

**Does it work with apps other than Claude?** Yes, with anything that reacts to holding a modifier
key: dictation and push-to-talk apps, game chat, and so on.

**Can it stay latched forever?** Set *Auto-Release After → Never*. The default is 2 minutes, so a
forgotten latch doesn't leave a modifier held down.

**Typing feels odd while latched.** The key really is held, so other keys act as shortcuts
(⌘+letter). Release before typing.

## Contributing

Issues and pull requests are welcome; see [CONTRIBUTING.md](CONTRIBUTING.md). Please keep it small, dependency-free and focused on one job.

## License

[MIT](LICENSE). SticKey is an independent project, not affiliated with Anthropic or any other app it works with.

Questions or ideas: hello@stickey.dev
