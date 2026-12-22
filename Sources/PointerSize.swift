import Foundation
import CoreFoundation

enum PointerSize {
    static let key = "mouseDriverCursorSize"
    static let domain = "com.apple.universalaccess"

    static func decoded(_ value: Any?) -> CGFloat? {
        let number: Double
        if let value = value as? NSNumber { number = value.doubleValue }
        else if let value = value as? NSString { number = value.doubleValue }
        else { return nil }
        return (1...4).contains(number) ? CGFloat(number) : nil
    }

    static func saved(in data: Data?) -> CGFloat? {
        guard let data, let plist = try? PropertyListSerialization.propertyList(
            from: data, options: [], format: nil) as? [String: Any] else { return nil }
        return decoded(plist[key])
    }

    #if os(macOS)
    // A missing value is different from a user explicitly selecting 100%.
    // Prefer the user's saved slider, then check the normal host search path.
    static func read() -> CGFloat? {
        let id = domain as CFString
        let name = key as CFString
        CFPreferencesAppSynchronize(id)
        if let size = decoded(CFPreferencesCopyValue(name, id,
                kCFPreferencesCurrentUser, kCFPreferencesAnyHost)) { return size }
        if let size = decoded(CFPreferencesCopyAppValue(name, id)) { return size }
        let url = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Preferences/\(domain).plist")
        return saved(in: try? Data(contentsOf: url))
    }
    #endif
}
