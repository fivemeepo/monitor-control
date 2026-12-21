import BrightnessSyncCore
import Foundation

/// Talks to the external display by shelling out to m1ddc.
struct DDC {
    let path: String
    let display: DisplayEntry

    /// The connected display matching `names` (see `Config.displayNames`), or nil if none is.
    static func find(path: String, names: [String]) -> DDC? {
        guard let out = run(path, ["display", "list"]),
              let hit = matchDisplay(parseDisplayList(out), names: names)
        else { return nil }
        return DDC(path: path, display: hit)
    }

    /// Current luminance, or nil if no valid reply after a few tries
    /// (reads are flaky on some monitors; see `parseLuminance`).
    func get(attempts: Int = 4) -> Int? {
        for i in 0..<attempts {
            if i > 0 { Thread.sleep(forTimeInterval: 0.1) }
            if let out = DDC.run(path, ["display", display.uuid, "get", "luminance"]), let v = parseLuminance(out) { return v }
        }
        return nil
    }

    /// Writes are occasionally dropped too, so one-off callers can ask for retries.
    @discardableResult
    func set(_ value: Int, attempts: Int = 1) -> Bool {
        for i in 0..<max(attempts, 1) {
            if i > 0 { Thread.sleep(forTimeInterval: 0.2) }
            if DDC.run(path, ["display", display.uuid, "set", "luminance", String(min(max(value, 0), 100))]) != nil { return true }
        }
        return false
    }

    /// Stdout on exit status 0, else nil.
    private static func run(_ path: String, _ args: [String]) -> String? {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = FileHandle.nullDevice
        do { try p.run() } catch { return nil }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        guard p.terminationStatus == 0 else { return nil }
        return String(decoding: data, as: UTF8.self)
    }
}
