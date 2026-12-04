@testable import __APP__CLI
import ArgumentParser
import Testing

internal struct __APP__CLITests {
    private static func output(of arguments: [String]) -> String {
        do {
            _ = try __APP__CLI.parseAsRoot(arguments)
            return ""
        } catch {
            return __APP__CLI.fullMessage(for: error)
        }
    }

    @Test
    internal func versionFlagPrintsTheAppVersion() {
        let output = __APP__CLI.$version.withValue("1.0.0") {
            Self.output(of: ["--version"])
        }

        #expect(output == "1.0.0")
    }

    @Test
    internal func noCommandShowsHelp() {
        #expect(throws: CleanExit.self) {
            try __APP__CLI().run()
        }
    }
}
