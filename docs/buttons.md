# Using SticKey with buttons and automations

SticKey can be driven by anything that can open a URL or send an HTTP request.
Two ways in:

| | Works from | Needs |
|---|---|---|
| **`stickey://` links** | the same Mac | nothing, always on |
| **HTTP remote** | any device on your network | *Remote Buttons → Enable Remote Control* + the token |

## Actions

| Action | Link | HTTP |
|---|---|---|
| Toggle (latch if released, release if latched) | `stickey://toggle` | `POST /toggle` |
| Latch | `stickey://latch` | `POST /latch` |
| Release | `stickey://release` | `POST /release` |
| Status | | `GET /status` → `latched` / `released` |

Every HTTP request must send the header `X-Token: <your token>`.
The menu has **Remote Buttons → Copy curl Command** with your address and token filled in:

```bash
curl -X POST -H 'X-Token: YOUR_TOKEN' http://192.168.1.20:8765/toggle
```

> Give your Mac a fixed IP address (a DHCP reservation in your router) so buttons keep finding it.

---

## Home Assistant (any Zigbee / Z-Wave / Matter button)

Works with IKEA SYMFONISK / RODRET / STYRBAR, Aqara, Hue Tap Dial, Shelly Button and anything
else Home Assistant sees.

1. In SticKey: **Remote Buttons → Enable Remote Control**, then **Copy Home Assistant Config**.
2. Paste into `configuration.yaml` (put the token in `secrets.yaml` if you prefer) and restart Home Assistant:

   ```yaml
   rest_command:
     stickey_toggle:
       url: "http://192.168.1.20:8765/toggle"
       method: post
       headers:
         X-Token: !secret stickey_token
       timeout: 3
   ```
3. Create an automation: trigger on your button press, action **`rest_command.stickey_toggle`**.

   ```yaml
   alias: Button toggles SticKey
   triggers:
     - trigger: device
       domain: zha
       device_id: YOUR_REMOTE_DEVICE_ID
       type: remote_button_short_press
       subtype: toggle          # the play button on an IKEA SYMFONISK remote
   actions:
     - action: rest_command.stickey_toggle
   ```

**Hold to talk on a button:** if your button reports separate press and release events
(for example `long_press_start` / `long_press_end`), call `/latch` on press and `/release`
on release instead of `/toggle`.

## Apple Shortcuts (iPhone, Apple Watch, Mac, Siri, Action button)

**On the same Mac:** add an **Open URLs** action with `stickey://toggle`.

**From iPhone / Apple Watch** (same network as the Mac):

1. New shortcut → **Get Contents of URL**
2. URL `http://YOUR-MAC-IP:8765/toggle`, Method **POST**
3. Headers → add `X-Token` = your token
4. Put it on the Action button, a Home Screen icon, a watch complication, or say "Hey Siri, SticKey".

## Elgato Stream Deck

* **Same Mac:** use the built-in **System → Website** action with URL `stickey://toggle`
  (turn off "GET request in background" so the link is opened).
* **Another computer:** use an HTTP plugin (e.g. *API Ninja*) with POST
  `http://YOUR-MAC-IP:8765/toggle` and header `X-Token`.

## Flic buttons

In the Flic app: action **Internet Request** → POST, URL `http://YOUR-MAC-IP:8765/toggle`,
header `X-Token: YOUR_TOKEN`.

## Raycast / Alfred / Keyboard Maestro / BetterTouchTool

Any "open URL" action works: `stickey://toggle`. For example a Raycast quicklink, or
Keyboard Maestro **Open URL**.

## Hammerspoon

```lua
hs.hotkey.bind({"ctrl", "alt"}, "space", function() hs.urlevent.openURL("stickey://toggle") end)
```

## Node-RED

**http request** node: method POST, URL `http://YOUR-MAC-IP:8765/toggle`, and set
`msg.headers = { "X-Token": "YOUR_TOKEN" }` in a function node before it.

## Terminal / scripts

```bash
open stickey://toggle                       # on this Mac
curl -X POST -H "X-Token: $TOKEN" http://mac.local:8765/toggle   # from anywhere on the LAN
```

---

### Security notes

* The HTTP remote is **off by default** and only listens while enabled.
* Every request needs the token; use **Reset Token…** if it leaks.
* Traffic is plain HTTP on your local network. Don't forward the port to the internet;
  use a VPN (WireGuard, Tailscale) if you need remote access.
* `stickey://` links can be opened by any app on your Mac. The worst they can do is
  hold or release your chosen key.
