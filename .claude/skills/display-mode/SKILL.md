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

Run the matching command exactly. The presets look up the monitor's UUID by name each time, because macOS assigns the external display a new UUID now and then (after reconnects or OS updates), so a pinned UUID goes stale.

**Auto mode:**
```bash
brightness-sync resume
```

**Daytime mode:**
```bash
brightness-sync pause && UUID=$(m1ddc display list | grep "DELL S2722QC" | sed -E 's/.*\(([^)]*)\)$/\1/') && m1ddc display "$UUID" set luminance 95
```

**Night mode:**
```bash
brightness-sync pause && UUID=$(m1ddc display list | grep "DELL S2722QC" | sed -E 's/.*\(([^)]*)\)$/\1/') && m1ddc display "$UUID" set luminance 35
```

> `DELL S2722QC` is this machine's monitor. If you move to a different monitor, replace the name — see **First-time setup** below.

After running, briefly confirm to the user (e.g. "External display set to 35 — night mode; auto-follow paused until 6:00 tomorrow."). For daytime / night, no need to read back the value; the monitor sometimes returns a stale or bogus luminance (e.g. 110) right after a write.

To check what's going on, run `brightness-sync status`.

If `brightness-sync` is not found, the daemon isn't installed: run `brightness-sync/install.sh` from this repo (or, for a one-off, fall back to the plain `m1ddc ... set luminance N` command).

## First-time setup (per machine)

DDC targets a monitor by a **display UUID that is unique to each Mac + monitor pairing**. On a new machine, list the displays:

```bash
m1ddc display list
```

Pick the entry that is **not** the built-in panel (the built-in often shows as `(null)`). Put its name in place of `DELL S2722QC` in the commands above, and its UUID in `displayUUID` of `~/.config/brightness-sync/config.json`.

## If `m1ddc` says "display not found"

The monitor is not connected, was replaced, or macOS gave it a new UUID. Re-run `m1ddc display list`: update the monitor name in this file if it changed, and the UUID in the config (then restart the daemon).

## Dependencies

- `m1ddc` (`brew install m1ddc`) — sends DDC/CI commands over USB-C/HDMI on Apple Silicon. **Required.**
- `brightness-sync` — installed by `brightness-sync/install.sh` in this repo. Required for auto mode and for presets to stay put.
- An external display that supports **DDC/CI**.
