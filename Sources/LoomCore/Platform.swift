import Foundation

public enum LoomPlatform {
    #if os(Windows)
    public static let untrustedContentUnavailable = "plugins and widgets need a Windows sandbox"
    #else
    public static let untrustedContentUnavailable = "plugins and widgets need macOS 10.15 or later"
    #endif

    public static let supportsUntrustedContent: Bool = {
        #if os(Windows)
        return false
        #else
        if #available(macOS 10.15, *) { return true }
        return false
        #endif
    }()

    public static func allows(_ trust: LoomTrust) -> Bool {
        trust == .app || supportsUntrustedContent
    }
}
