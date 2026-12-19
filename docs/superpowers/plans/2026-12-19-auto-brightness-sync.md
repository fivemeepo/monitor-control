# Auto Brightness Sync Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A LaunchAgent daemon that makes the external Dell follow the MacBook built-in display's brightness.

**Architecture:** SwiftPM package in `brightness-sync/`. Pure logic (curve, ramp, pause, config) lives in a library target with Swift Testing tests; the executable wires it to DisplayServices (read), `m1ddc` (write) and a GCD timer.

**Tech Stack:** Swift 6.4 (Command Line Tools), SwiftPM, Swift Testing, `m1ddc`, launchd.

**Spec:** `docs/superpowers/specs/2026-12-19-auto-brightness-sync-design.md`

## Global Constraints

- External display UUID default: `8C24C5CE-90F0-4B41-B53B-1E6EB1E7F09F`
- Default curve points: `(0.00,10) (0.45,35) (0.80,95) (1.00,100)`
- Poll 2 s with 0.5 s leeway; ramp tick 0.3 s; deadband 2; max step 4
- Config `~/.config/brightness-sync/config.json`; pause file `~/.config/brightness-sync/pause-until`
- LaunchAgent label `com.fivemeepo.brightness-sync`; log `~/Library/Logs/brightness-sync.log`
- Default pause: until next 06:00 local time
- `m1ddc` path is absolute in config (default `/opt/homebrew/bin/m1ddc`) because launchd's PATH lacks Homebrew

## Review Focus

- Lid closed / no built-in display → tick does nothing, no write.
- Config file missing keys or missing entirely → defaults fill in, daemon still starts.
- Unsorted or out-of-range curve points / brightness outside 0–1 → clamped, sorted.
- Pause file garbage or in the past → treated as not paused.
- Returning from pause or sleep → external value re-read (or forced write), not assumed.

---

### Task 1: Core logic with tests

**Files:** `brightness-sync/Package.swift`, `brightness-sync/Sources/BrightnessSyncCore/{Curve,Ramp,Pause,Config}.swift`, `brightness-sync/Tests/BrightnessSyncCoreTests/CoreTests.swift`

**Produces:**
- `struct CalibrationPoint: Codable, Equatable { var builtin: Double; var external: Int }`
- `struct CalibrationCurve { init(points: [CalibrationPoint]); func external(for builtin: Double) -> Int }` — sorts points, clamps input to the points' range, linear interpolation, rounds.
- `func nextRampValue(current: Int, target: Int, deadband: Int, maxStep: Int) -> Int?` — nil when `abs(target-current) < deadband`, else `current` moved toward `target` by at most `maxStep`.
- `func nextMorning(after: Date, hour: Int = 6, calendar: Calendar = .current) -> Date`
- `enum PauseFile { static func read(_ url: URL) -> Date?; static func write(_ date: Date, to url: URL) throws; static func clear(_ url: URL) }` — ISO 8601 text; unreadable → nil.
- `struct Config: Codable` with `displayUUID, m1ddcPath, points, pollInterval, rampInterval, deadband, maxStep`; every key optional in JSON (decodeIfPresent → default); `static func load(from: URL) -> Config` returns defaults when the file is missing or unparsable.

- [ ] Tests: curve hits each default point exactly, midpoint 0.225→23 (rounded 22.5→23), clamps −1→10 and 2→100, unsorted points give same result; ramp 35→95 gives 39, 95→35 gives 91, 35→36 gives nil, 35→38 gives 38; nextMorning at 23:00 → next day 06:00, at 05:00 → same day 06:00; pause file round-trips, garbage → nil; config from `{}` equals defaults, from `{"deadband":5}` keeps other defaults.
- [ ] Run `swift test` in `brightness-sync/` → fails, implement, → passes.
- [ ] Commit.

### Task 2: Daemon + CLI

**Files:** `brightness-sync/Sources/brightness-sync/{main,BuiltinDisplay,DDC,Daemon}.swift`

- `BuiltinDisplay.brightness() -> Double?` — find display with `CGDisplayIsBuiltin`, `dlopen` DisplayServices, `DisplayServicesGetBrightness`; nil if none or nonzero return.
- `DDC(path:uuid:)` with `get() -> Int?` and `set(_:) -> Bool` via `Process`.
- `Daemon.run()` — `DispatchSourceTimer` on main queue; each tick: paused → mark `needsResync`; no built-in → skip; target = curve(brightness); if `current` unknown or `needsResync` → `current = ddc.get()`; if still nil, write target directly; else apply `nextRampValue`, write, and if still away from target schedule next tick at `rampInterval` instead of `pollInterval`. Wake (`NSWorkspace.didWakeNotification`) and `CGDisplayRegisterReconfigurationCallback` set `needsResync`. Log one line per write.
- CLI: `brightness-sync run | pause [hours] | resume | status`. `status` prints paused-until, built-in brightness, target, config path.
- [ ] `swift build -c release` succeeds; `brightness-sync status` prints a built-in value and target; `pause`/`resume` create/remove the pause file.
- [ ] Commit.

### Task 3: Install, skill, README

**Files:** `brightness-sync/install.sh`, `brightness-sync/uninstall.sh`, `.claude/skills/display-mode/SKILL.md`, `README.md`

- `install.sh`: release build → `~/.local/bin/brightness-sync`; write default config only if absent; write plist (RunAtLoad, KeepAlive, ProgramArguments `[bin, run]`, stdout/stderr → log); `launchctl bootout` (ignore error) then `bootstrap gui/$UID`.
- `uninstall.sh`: bootout, remove plist and binary; keep config.
- Skill: day/night run `brightness-sync pause` before `m1ddc ... set`; new "auto mode" runs `brightness-sync resume`.
- README: what it does, install, calibrate (edit points, `launchctl kickstart -k`), uninstall.
- [ ] Run install; `launchctl print gui/$UID/com.fivemeepo.brightness-sync` shows running; change built-in brightness and watch the log show a write within a few seconds.
- [ ] Commit.
