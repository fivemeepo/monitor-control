import Foundation

/// One calibration point: built-in brightness (0–1) → external luminance (0–100).
public struct CalibrationPoint: Codable, Equatable, Sendable {
    public var builtin: Double
    public var external: Int

    public init(builtin: Double, external: Int) {
        self.builtin = builtin
        self.external = external
    }
}

/// Piecewise-linear mapping through sorted calibration points; inputs outside
/// the points' range are clamped to the end points.
public struct CalibrationCurve: Sendable {
    public let points: [CalibrationPoint]

    public init(points: [CalibrationPoint]) {
        self.points = points.sorted { $0.builtin < $1.builtin }
    }

    public func external(for builtin: Double) -> Int {
        guard let first = points.first, let last = points.last else { return 50 }
        if builtin <= first.builtin { return first.external }
        if builtin >= last.builtin { return last.external }
        for (a, b) in zip(points, points.dropFirst()) where builtin <= b.builtin {
            let span = b.builtin - a.builtin
            guard span > 0 else { return b.external }
            let t = (builtin - a.builtin) / span
            let v = Double(a.external) + t * Double(b.external - a.external)
            return Int(v.rounded(.toNearestOrAwayFromZero))
        }
        return last.external
    }
}
