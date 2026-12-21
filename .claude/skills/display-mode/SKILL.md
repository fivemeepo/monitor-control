---
name: display-mode
description: Switch the external monitor between automatic brightness (following the MacBook's built-in display) and fixed daytime / night presets. Use this skill whenever the user says "auto mode", "automatic brightness", "follow the built-in screen", "daytime mode", "day mode", "night mode", "evening mode", asks to brighten or dim the external monitor to a preset, or otherwise indicates they want to change ambient screen brightness for time of day. Only the external display is adjusted — the built-in MacBook display is intentionally left alone (it has its own ambient sensor).
---

# Display Mode

The external monitor normally follows the MacBook's built-in display automatically: the `brightness-sync` LaunchAgent (in `brightness-sync/` of this repo) reads the built-in brightness, which macOS drives from the ambient light sensor, and mirrors it to the external monitor over DDC/CI.

The presets below are **manual overrides**: they pause automatic following (until 06:00 the next morning) and then set a fixed brightness.

| Mode | Argument | What happens |
|------|----------|--------------|
| Auto | `auto` | Resume following the built-in display |
| Daytime | `day` / `daytime` | Pause auto, set 95 |
| Night | `night` | Pause auto, set 35 |

Invoked as `/display-mode <argument>` (e.g. `/display-mode auto`), run the matching mode below. With no argument, run `brightness-sync status` and report the current mode.

## How to apply

Run the matching command exactly. `brightness-sync set` drives whichever external monitor is connected that matches `displayNames` in `~/.config/brightness-sync/config.json` (default `"DELL"`, so either of the two Dells). It looks the monitor up by name each time, because macOS changes display UUIDs now and then.

**Auto mode:**
```bash
brightness-sync resume
```

**Daytime mode:**
```bash
brightness-sync pause && brightness-sync set 95
```

**Night mode:**
```bash
brightness-sync pause && brightness-sync set 35
```

After running, briefly confirm to the user (e.g. "External display set to 35 — night mode; auto-follow paused until 6:00 tomorrow."). For daytime / night, no need to read back the value; the monitor sometimes returns a stale or bogus luminance (e.g. 110) right after a write.

To check what's going on, run `brightness-sync status`.

If `brightness-sync` is not found, the daemon isn't installed: run `brightness-sync/install.sh` from this repo (or, for a one-off, find the monitor's UUID with `m1ddc display list` and run `m1ddc display <UUID> set luminance N`).

## First-time setup (per machine)

The monitors are matched by name, from `displayNames` in `~/.config/brightness-sync/config.json`. The default `["DELL"]` matches any Dell monitor. To use other monitors, list them:

```bash
m1ddc display list
```

and put a part of each external monitor's name in `displayNames` (the built-in panel often shows as `(null)`). If several are connected at once, the first name in the list wins. Restart the daemon after changing the config:

```bash
launchctl kickstart -k gui/$(id -u)/com.fivemeepo.brightness-sync
```

## If no external display is found

`brightness-sync status` says which monitor it found. If none, the monitor is not connected, doesn't support DDC/CI, or its name doesn't match `displayNames`: compare with `m1ddc display list`.

## Dependencies

- `m1ddc` (`brew install m1ddc`) — sends DDC/CI commands over USB-C/HDMI on Apple Silicon. **Required.**
- `brightness-sync` — installed by `brightness-sync/install.sh` in this repo. Required for auto mode and for presets to stay put.
- An external display that supports **DDC/CI**.
