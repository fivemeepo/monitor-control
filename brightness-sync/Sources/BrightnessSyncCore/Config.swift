import Foundation

public struct Config: Codable, Equatable, Sendable {
    public static let defaultPoints: [CalibrationPoint] = [
        .init(builtin: 0.00, external: 10),
        .init(builtin: 0.45, external: 35),
        .init(builtin: 0.80, external: 95),
        .init(builtin: 1.00, external: 100),
    ]

    /// Names of the external monitors to drive, matched case-insensitively as substrings of
    /// the names in `m1ddc display list`. Whichever one is connected is used; if several are,
    /// the first name in this list wins. macOS changes display UUIDs now and then, so names
    /// are used instead.
    public var displayNames = ["DELL"]
    public var m1ddcPath = "/opt/homebrew/bin/m1ddc"
    public var points = Config.defaultPoints
    /// Seconds between reads of the built-in display while idle.
    public var pollInterval = 2.0
    /// Seconds between steps while easing toward a new target.
    public var rampInterval = 0.3
    /// Differences smaller than this are not written.
    public var deadband = 2
    /// Largest change per ramp step.
    public var maxStep = 4

    public init() {}

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Config()
        displayNames = try c.decodeIfPresent([String].self, forKey: .displayNames) ?? d.displayNames
        if displayNames.allSatisfy(\.isEmpty) { displayNames = d.displayNames }
        m1ddcPath = try c.decodeIfPresent(String.self, forKey: .m1ddcPath) ?? d.m1ddcPath
        points = try c.decodeIfPresent([CalibrationPoint].self, forKey: .points) ?? d.points
        if points.isEmpty { points = d.points }
        pollInterval = try c.decodeIfPresent(Double.self, forKey: .pollInterval) ?? d.pollInterval
        rampInterval = try c.decodeIfPresent(Double.self, forKey: .rampInterval) ?? d.rampInterval
        deadband = try c.decodeIfPresent(Int.self, forKey: .deadband) ?? d.deadband
        maxStep = try c.decodeIfPresent(Int.self, forKey: .maxStep) ?? d.maxStep
    }

    public static let directory = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".config/brightness-sync")
    public static let defaultURL = directory.appendingPathComponent("config.json")
    public static let pauseURL = directory.appendingPathComponent("pause-until")

    /// Defaults when the file is missing or unparsable.
    public static func load(from url: URL = defaultURL) -> Config {
        guard let data = try? Data(contentsOf: url),
              let config = try? JSONDecoder().decode(Config.self, from: data)
        else { return Config() }
        return config
    }

    public func encoded() throws -> Data {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try e.encode(self)
    }
}
