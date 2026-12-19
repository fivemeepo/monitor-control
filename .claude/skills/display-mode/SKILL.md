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

Run the matching command exactly. The display UUID is pinned so the command targets the right monitor even if display order changes.

**Auto mode:**
```bash
brightness-sync resume
```

**Daytime mode:**
```bash
brightness-sync pause && m1ddc display "8C24C5CE-90F0-4B41-B53B-1E6EB1E7F09F" set luminance 95
```

**Night mode:**
```bash
brightness-sync pause && m1ddc display "8C24C5CE-90F0-4B41-B53B-1E6EB1E7F09F" set luminance 35
```

> The UUID above is this machine's Dell S2722QC. If you move to a different Mac/monitor, replace it — see **First-time setup** below.

After running, briefly confirm to the user (e.g. "External display set to 35 — night mode; auto-follow paused until 6:00 tomorrow."). For daytime / night, no need to read back the value; the monitor sometimes returns a stale or bogus luminance (e.g. 110) right after a write.

To check what's going on, run `brightness-sync status`.

If `brightness-sync` is not found, the daemon isn't installed: run `brightness-sync/install.sh` from this repo (or, for a one-off, fall back to the plain `m1ddc ... set luminance N` command).

## First-time setup (per machine)

DDC targets a monitor by a **display UUID that is unique to each Mac + monitor pairing**. On a new machine, list the displays:

```bash
m1ddc display list
```

Pick the entry that is **not** the built-in panel, copy its UUID, and replace the UUID in the commands above and in `~/.config/brightness-sync/config.json`.

## If `m1ddc` says "display not found"

The monitor was replaced, its EDID changed, or you're on a different machine. Re-run `m1ddc display list`, pick the external display, and update the UUID in this file and in the config.

## Dependencies

- `m1ddc` (`brew install m1ddc`) — sends DDC/CI commands over USB-C/HDMI on Apple Silicon. **Required.**
- `brightness-sync` — installed by `brightness-sync/install.sh` in this repo. Required for auto mode and for presets to stay put.
- An external display that supports **DDC/CI**.
