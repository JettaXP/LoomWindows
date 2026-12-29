#if os(Windows)
import Dispatch
#else
import QuartzCore
#endif

public enum LoomTraceClock {
    #if os(Windows)
    public static let origin = Double(DispatchTime.now().uptimeNanoseconds) / 1_000_000_000
    #else
    public static let origin = CACurrentMediaTime()
    #endif
    public static var glideActive = false
}
