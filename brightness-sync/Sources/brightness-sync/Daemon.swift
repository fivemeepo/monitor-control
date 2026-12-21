import AppKit
import BrightnessSyncCore
import CoreGraphics
import Foundation

/// Polls the built-in display and eases the external display toward the mapped value.
@MainActor
final class Daemon {
    static var shared: Daemon?

    private let config: Config
    private let curve: CalibrationCurve
    /// The connected external display; looked up again on every resync.
    private var ddc: DDC?
    private var timer: DispatchSourceTimer?

    /// Last luminance known to be on the external display; nil = unknown.
    private var current: Int?
    /// Re-read the external display before the next write (wake, reconnect, end of pause).
    private var needsResync = true
    private var wasPaused = false
    private var lastProblem: String?

    init(config: Config) {
        self.config = config
        self.curve = CalibrationCurve(points: config.points)
    }

    func start() {
        Daemon.shared = self
        log("start: displays \(config.displayNames), poll \(config.pollInterval)s, points \(config.points.map { "(\($0.builtin),\($0.external))" }.joined(separator: " "))")
        if !BuiltinDisplay.isAPIAvailable { log("warning: DisplayServices unavailable; nothing will be synced") }

        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { _ in MainActor.assumeIsolated { Daemon.shared?.requestResync("wake") } }

        CGDisplayRegisterReconfigurationCallback({ _, flags, _ in
            guard !flags.contains(.beginConfigurationFlag) else { return }
            DispatchQueue.main.async { MainActor.assumeIsolated { Daemon.shared?.requestResync("display change") } }
        }, nil)

        schedule(after: 0)
    }

    func requestResync(_ reason: String) {
        if !needsResync { log("resync: \(reason)") }
        needsResync = true
        schedule(after: 1) // let the display settle
    }

    private func schedule(after seconds: Double) {
        timer?.cancel()
        let t = DispatchSource.makeTimerSource(queue: .main)
        t.schedule(deadline: .now() + seconds, leeway: .milliseconds(seconds >= 1 ? 500 : 50))
        t.setEventHandler { [weak self] in MainActor.assumeIsolated { self?.tick() } }
        t.resume()
        timer = t
    }

    private func problem(_ p: String?) {
        if p != lastProblem, let p { log(p) }
        lastProblem = p
    }

    private func tick() {
        let next = step()
        schedule(after: next)
    }

    /// One iteration; returns seconds until the next one.
    private func step() -> Double {
        if PauseFile.isPaused(Config.pauseURL) {
            if !wasPaused { log("paused until \(PauseFile.read(Config.pauseURL).map { $0.formatted(date: .abbreviated, time: .shortened) } ?? "?")") }
            wasPaused = true
            needsResync = true
            return config.pollInterval
        }
        if wasPaused { log("resumed"); wasPaused = false }

        guard let builtin = BuiltinDisplay.brightness() else {
            problem("built-in display unavailable (lid closed?); holding")
            return config.pollInterval
        }
        let target = curve.external(for: builtin)

        if needsResync || current == nil || ddc == nil {
            let found = DDC.find(path: config.m1ddcPath, names: config.displayNames)
            if let found, found.display != ddc?.display {
                log("external display: \(found.display.name) (\(found.display.uuid))")
            }
            ddc = found
            guard let ddc = found else {
                problem("no external display matching \(config.displayNames) connected")
                current = nil
                needsResync = true
                return config.pollInterval
            }
            current = ddc.get()
            needsResync = false
            guard current != nil else {
                // Can't read: write the target directly, or note the display is gone.
                if ddc.set(target) {
                    current = target
                    problem(nil)
                    log(String(format: "set %d (builtin %.3f, external unreadable)", target, builtin))
                } else {
                    problem("external display \(ddc.display.name) unreachable")
                    needsResync = true
                }
                return config.pollInterval
            }
        }

        guard let ddc, let cur = current,
              let value = nextRampValue(current: cur, target: target, deadband: config.deadband, maxStep: config.maxStep)
        else { return config.pollInterval }

        guard ddc.set(value) else {
            problem("external display \(ddc.display.name) unreachable")
            needsResync = true
            return config.pollInterval
        }
        problem(nil)
        current = value
        log(String(format: "set %d → target %d (builtin %.3f)", value, target, builtin))
        return value == target ? config.pollInterval : config.rampInterval
    }
}
