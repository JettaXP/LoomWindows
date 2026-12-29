import Foundation
#if os(Windows)
import Dispatch
#endif

enum LoomUptime {
    @inline(__always)
    static func now() -> UInt64 {
        #if os(Windows)
        return DispatchTime.now().uptimeNanoseconds
        #else
        return clock_gettime_nsec_np(CLOCK_UPTIME_RAW)
        #endif
    }
}
