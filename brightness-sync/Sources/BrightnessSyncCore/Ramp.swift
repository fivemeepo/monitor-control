/// Next value to write while easing `current` toward `target`.
/// Returns nil when the difference is inside the deadband (no write needed).
public func nextRampValue(current: Int, target: Int, deadband: Int, maxStep: Int) -> Int? {
    let diff = target - current
    guard abs(diff) >= max(deadband, 1) else { return nil }
    let step = max(1, maxStep)
    return current + min(max(diff, -step), step)
}
