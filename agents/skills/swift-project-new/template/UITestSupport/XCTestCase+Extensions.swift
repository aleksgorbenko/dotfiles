import XCTest

extension XCTestCase {
    private static func describe(_ issue: XCUIAccessibilityAuditIssue, element: XCUIElement) -> String {
        let text =
            if element.label.isEmpty {
                String(describing: element.value ?? "")
            } else {
                element.label
            }
        return "\(issue.compactDescription): '\(text.prefix(AuditSettings.descriptionLength60))' at \(element.frame)"
    }

    private static func isReportable(_ issue: XCUIAccessibilityAuditIssue, element: XCUIElement, window: XCUIElement)
        -> Bool
    {
        if !window.frame.intersects(element.frame) {
            return false
        }
        if element.frame.maxY <= window.frame.minY + AuditSettings.titleBarHeight {
            return false
        }
        return !(issue.auditType == .sufficientElementDescription && element.frame == window.frame)
    }

    @MainActor
    internal func auditDemoWindow(open view: String, title: String, type: XCUIElement.ElementType) throws {
        for theme in AuditSettings.themes {
            try self.auditDemoWindow(open: view, title: title, type: type, theme: theme)
        }
    }

    @MainActor
    internal func auditDemoWindow(
        open view: String,
        title: String,
        type: XCUIElement.ElementType,
        theme: String
    ) throws {
        let app = XCUIApplication()
        app.launchArguments = ["-__SLUG__Theme", theme]
        app.launchEnvironment = ["__DEMO_VARIABLE__": "1", "__DEMO_VARIABLE___OPEN": view]
        app.launch()
        let window = app.descendants(matching: type)[title]
        XCTAssertTrue(window.waitForExistence(timeout: AuditSettings.launchTimeout10Seconds))

        var found: [String] = []
        try app.performAccessibilityAudit(for: AuditSettings.types) { issue in
            let elements = [issue.element].compactMap(\.self).filter { element in
                Self.isReportable(issue, element: element, window: window)
            }
            if elements.isEmpty {
                return true
            }
            found.append(Self.describe(issue, element: elements[0]))
            return true
        }
        XCTAssertTrue(found.isEmpty, "\(title) (\(theme)):\n" + found.joined(separator: "\n"))
        app.terminate()
    }
}
