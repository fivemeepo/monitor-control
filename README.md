# monitor-control

Makes an external monitor's brightness behave like the MacBook's own screen on Apple Silicon.

- **`brightness-sync/`**: a small background daemon. It reads the built-in display's brightness, which macOS drives from the ambient light sensor, and smoothly mirrors it to the external monitor over DDC/CI.
- **`.claude/skills/display-mode/`**: a [Claude Code](https://claude.com/claude-code) skill for manual overrides: *"auto mode"*, *"daytime mode"* (95) and *"night mode"* (35).

## Requirements

- macOS on Apple Silicon, with the lid open (no ambient light sensor when it's closed)
- Xcode Command Line Tools (`xcode-select --install`)
- [`m1ddc`](https://github.com/waydabber/m1ddc), installed with `brew install m1ddc`
- An external display that supports DDC/CI

## Install the daemon

```bash
cd brightness-sync && ./install.sh
```

The install script does four things:
- builds a release binary and copies it to `~/.local/bin/brightness-sync`
- writes a default `~/.config/brightness-sync/config.json`, but only if that file doesn't exist yet
- installs the LaunchAgent `com.fivemeepo.brightness-sync` so the daemon starts at login and restarts if it crashes
- logs every brightness write to `~/Library/Logs/brightness-sync.log`

**Which monitor:** `displayNames` in the config lists the external monitors to drive, matched by name against `m1ddc display list` (case-insensitive, part of the name is enough). The default `["DELL"]` matches any Dell, so either of two Dell monitors works, whichever is connected. If several match, the first name in the list wins. The daemon looks the monitor up again after wake, after any display change and after a failed write, so swapping monitors needs no restart. Names are used instead of UUIDs because macOS changes display UUIDs now and then. After editing the config, restart the daemon:

```bash
launchctl kickstart -k gui/$(id -u)/com.fivemeepo.brightness-sync
```

## Use it

```bash
brightness-sync status      # current state, built-in brightness, target value, external value
brightness-sync pause       # stop following until 06:00 tomorrow
brightness-sync pause 2     # stop following for 2 hours
brightness-sync resume      # start following again
brightness-sync set 60      # set the external monitor once
```

The daytime and night presets in the skill run `brightness-sync pause && brightness-sync set N`, so the daemon doesn't immediately override them.

## Calibrate

`points` in the config maps built-in brightness (0–1) to external luminance (0–100). Values between points are interpolated linearly. Defaults:

| built-in | external |
|----------|----------|
| 0.00 | 10 |
| 0.45 | 35 |
| 0.80 | 95 |
| 1.00 | 100 |

If the external monitor looks too bright or too dim at some level, follow these steps:
1. Run `brightness-sync status` to see the current built-in value.
2. Add or adjust the point for that value in the config.
3. Restart the daemon with the `kickstart` command above.

Other settings in the config:
- `pollInterval`: seconds between reads of the built-in display (default 2)
- `rampInterval`: seconds between steps while easing toward a new value (default 0.3)
- `maxStep`: largest change per step (default 4)
- `deadband`: changes smaller than this are ignored (default 2)

## Behaviour notes

- **Lid closed:** the external monitor holds its last brightness.
- **On battery, or idle before sleep:** macOS dims the built-in display, and the external monitor follows. This is intended.
- **After wake or a display reconnect:** the daemon reads the monitor's actual brightness before it writes again. Some monitors (including the Dell S2722QC) sometimes answer brightness reads with nonsense such as 110. Those replies are rejected and the read is retried.
- The daemon reads the built-in brightness through the private `DisplayServices` framework, the same way Lunar and MonitorControl do.

## Develop

```bash
cd brightness-sync
make test     # Swift Testing; the Makefile adds the plugin path that Command Line Tools need
make build
```

## Uninstall

```bash
cd brightness-sync && ./uninstall.sh   # config is kept
```
