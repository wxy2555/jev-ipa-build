import Foundation

enum JevAppGroup {
    private static let stockBundleID = "com.jevchat.jarvis"
    static let identifier = identifier(for: Bundle.main.bundleIdentifier)

    static func identifier(for bundleID: String?) -> String {
        var appID = bundleID ?? stockBundleID
        // iLoader inserts the team ID before the extension's existing suffix.
        for suffix in [".keyboard", ".live"] where appID.hasSuffix(suffix) {
            appID = String(appID.dropLast(suffix.count))
            break
        }
        guard appID == stockBundleID || appID.hasPrefix(stockBundleID + ".") else {
            return "group." + stockBundleID
        }
        return "group." + appID
    }
}
