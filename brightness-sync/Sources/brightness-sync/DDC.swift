import BrightnessSyncCore
import Foundation

/// Talks to the external display by shelling out to m1ddc.
struct DDC {
    let path: String
    let uuid: String

    /// Current luminance, or nil if no valid reply after a few tries
    /// (reads are flaky on some monitors; see `parseLuminance`).
    func get(attempts: Int = 4) -> Int? {
        for i in 0..<attempts {
            if i > 0 { Thread.sleep(forTimeInterval: 0.1) }
            if let out = run(["display", uuid, "get", "luminance"]), let v = parseLuminance(out) { return v }
        }
        return nil
    }

    @discardableResult
    func set(_ value: Int) -> Bool {
        run(["display", uuid, "set", "luminance", String(min(max(value, 0), 100))]) != nil
    }

    /// Stdout on exit status 0, else nil.
    private func run(_ args: [String]) -> String? {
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
