import XCTest

nonisolated internal enum AuditSettings {
    private static let titleBarHeight28Points: CGFloat = 28
    internal static let titleBarHeight: CGFloat = Self.titleBarHeight28Points
    internal static let descriptionLength60 = 60
    internal static let launchTimeout10Seconds: TimeInterval = 10
    internal static let themes = ["light", "dark"]
    internal static let types = XCUIAccessibilityAuditType.all.subtracting(.contrast)
}
