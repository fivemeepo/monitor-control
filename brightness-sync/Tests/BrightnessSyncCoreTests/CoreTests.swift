import Foundation
import Testing
@testable import BrightnessSyncCore

@Suite struct CurveTests {
    let curve = CalibrationCurve(points: Config.defaultPoints)

    @Test func hitsDefaultPoints() {
        #expect(curve.external(for: 0.0) == 10)
        #expect(curve.external(for: 0.45) == 35)
        #expect(curve.external(for: 0.80) == 95)
        #expect(curve.external(for: 1.0) == 100)
    }

    @Test func interpolatesAndRounds() {
        #expect(curve.external(for: 0.225) == 23)
    }

    @Test func clampsOutOfRange() {
        #expect(curve.external(for: -1) == 10)
        #expect(curve.external(for: 2) == 100)
    }

    @Test func unsortedPointsSameResult() {
        let shuffled = CalibrationCurve(points: Config.defaultPoints.reversed())
        for b in stride(from: 0.0, through: 1.0, by: 0.05) {
            #expect(shuffled.external(for: b) == curve.external(for: b))
        }
    }
}

@Suite struct RampTests {
    @Test func stepsUp() { #expect(nextRampValue(current: 35, target: 95, deadband: 2, maxStep: 4) == 39) }
    @Test func stepsDown() { #expect(nextRampValue(current: 95, target: 35, deadband: 2, maxStep: 4) == 91) }
    @Test func insideDeadband() { #expect(nextRampValue(current: 35, target: 36, deadband: 2, maxStep: 4) == nil) }
    @Test func smallJumpLandsOnTarget() { #expect(nextRampValue(current: 35, target: 38, deadband: 2, maxStep: 4) == 38) }
}

@Suite struct PauseTests {
    var cal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return c
    }

    func date(_ d: Int, _ h: Int) -> Date {
        cal.date(from: DateComponents(year: 2026, month: 12, day: d, hour: h))!
    }

    @Test func lateEveningGoesToNextMorning() {
        #expect(nextMorning(after: date(19, 23), calendar: cal) == date(20, 6))
    }

    @Test func earlyMorningGoesToSameDay() {
        #expect(nextMorning(after: date(19, 5), calendar: cal) == date(19, 6))
    }

    @Test func pauseFileRoundTripsAndRejectsGarbage() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("pause-\(UUID().uuidString)")
        defer { PauseFile.clear(url) }
        let when = Date(timeIntervalSince1970: 1_800_000_000)
        try PauseFile.write(when, to: url)
        #expect(PauseFile.read(url) == when)
        try "garbage".write(to: url, atomically: true, encoding: .utf8)
        #expect(PauseFile.read(url) == nil)
        PauseFile.clear(url)
        #expect(PauseFile.read(url) == nil)
    }
}

@Suite struct ConfigTests {
    @Test func emptyJSONGivesDefaults() throws {
        let c = try JSONDecoder().decode(Config.self, from: Data("{}".utf8))
        #expect(c == Config())
    }

    @Test func partialJSONKeepsOtherDefaults() throws {
        let c = try JSONDecoder().decode(Config.self, from: Data(#"{"deadband":5}"#.utf8))
        var expected = Config()
        expected.deadband = 5
        #expect(c == expected)
    }

    @Test func missingFileGivesDefaults() {
        #expect(Config.load(from: URL(fileURLWithPath: "/nonexistent/config.json")) == Config())
    }
}

@Suite struct LuminanceParseTests {
    @Test func acceptsInRange() {
        #expect(parseLuminance("35\n") == 35)
        #expect(parseLuminance("0") == 0)
        #expect(parseLuminance("100") == 100)
    }

    @Test func rejectsBogusReplies() {
        #expect(parseLuminance("110\n") == nil)
        #expect(parseLuminance("-1") == nil)
        #expect(parseLuminance("") == nil)
        #expect(parseLuminance("The specified display does not exist.") == nil)
    }
}

@Suite struct DisplayMatchTests {
    let list = """
    [1] (null) (37D8832A-2D66-02CA-B9F7-8F30A301B230)
    [2] DELL S2722QC (99ABE5C7-9967-4902-9D29-0527964027F3)
    """

    @Test func parsesDisplayList() {
        #expect(parseDisplayList(list) == [
            DisplayEntry(name: "(null)", uuid: "37D8832A-2D66-02CA-B9F7-8F30A301B230"),
            DisplayEntry(name: "DELL S2722QC", uuid: "99ABE5C7-9967-4902-9D29-0527964027F3"),
        ])
    }

    @Test func skipsNonDisplayLines() {
        #expect(parseDisplayList("No external display found\n\n[x] junk (not-a-uuid)") == [])
    }

    @Test func matchesEitherDellByDefaultName() {
        #expect(matchDisplay(parseDisplayList(list), names: Config().displayNames)?.name == "DELL S2722QC")
        let other = parseDisplayList("[1] (null) (37D8832A-2D66-02CA-B9F7-8F30A301B230)\n[2] DELL U2723QE (EEE5CFDD-8922-4855-99E9-FA9E0BC9CB84)")
        #expect(matchDisplay(other, names: ["dell"])?.uuid == "EEE5CFDD-8922-4855-99E9-FA9E0BC9CB84")
    }

    @Test func nameOrderSetsPriority() {
        let both = parseDisplayList("[1] DELL A (37D8832A-2D66-02CA-B9F7-8F30A301B230)\n[2] DELL B (99ABE5C7-9967-4902-9D29-0527964027F3)")
        #expect(matchDisplay(both, names: ["DELL B", "DELL A"])?.name == "DELL B")
    }

    @Test func noMatchWhenNotConnected() {
        #expect(matchDisplay(parseDisplayList("[1] (null) (37D8832A-2D66-02CA-B9F7-8F30A301B230)"), names: ["DELL"]) == nil)
    }

    @Test func configReadsDisplayNamesAndIgnoresOldUUID() throws {
        let c = try JSONDecoder().decode(Config.self, from: Data(#"{"displayUUID":"X","displayNames":["DELL S2722QC","DELL U2723QE"]}"#.utf8))
        #expect(c.displayNames == ["DELL S2722QC", "DELL U2723QE"])
        let empty = try JSONDecoder().decode(Config.self, from: Data(#"{"displayNames":[]}"#.utf8))
        #expect(empty.displayNames == ["DELL"])
    }
}
