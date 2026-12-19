import CoreGraphics
import Foundation

/// Reads the built-in panel's brightness through the private DisplayServices
/// framework (the same call Lunar and MonitorControl use).
enum BuiltinDisplay {
    private typealias GetBrightness = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32

    private static let getBrightness: GetBrightness? = {
        guard let handle = dlopen(
            "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_NOW),
            let sym = dlsym(handle, "DisplayServicesGetBrightness")
        else { return nil }
        return unsafeBitCast(sym, to: GetBrightness.self)
    }()

    static var isAPIAvailable: Bool { getBrightness != nil }

    /// The built-in display's ID, or nil when it is not active (e.g. lid closed).
    static func displayID() -> CGDirectDisplayID? {
        var ids = [CGDirectDisplayID](repeating: 0, count: 16)
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(UInt32(ids.count), &ids, &count) == .success else { return nil }
        return ids.prefix(Int(count)).first { CGDisplayIsBuiltin($0) != 0 }
    }

    /// Brightness 0–1, or nil when there is no active built-in display or the read fails.
    static func brightness() -> Double? {
        guard let get = getBrightness, let id = displayID() else { return nil }
        var value: Float = -1
        guard get(id, &value) == 0, value >= 0 else { return nil }
        return Double(value)
    }
}
