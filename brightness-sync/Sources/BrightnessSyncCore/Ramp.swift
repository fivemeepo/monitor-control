/// Next value to write while easing `current` toward `target`.
/// Returns nil when the difference is inside the deadband (no write needed).
public func nextRampValue(current: Int, target: Int, deadband: Int, maxStep: Int) -> Int? {
    let diff = target - current
    guard abs(diff) >= max(deadband, 1) else { return nil }
    let step = max(1, maxStep)
    return current + min(max(diff, -step), step)
}

/// Parses an `m1ddc ... get luminance` reply. Some monitors (e.g. Dell S2722QC)
/// intermittently answer reads with out-of-range values such as 110; those are rejected.
public func parseLuminance(_ reply: String) -> Int? {
    guard let v = Int(reply.trimmingCharacters(in: .whitespacesAndNewlines)), (0...100).contains(v)
    else { return nil }
    return v
}
