import ArgumentParser

public struct __APP__CLI: ParsableCommand {
    public static var configuration: CommandConfiguration {
        CommandConfiguration(commandName: "__SLUG__", version: Self.version)
    }

    @TaskLocal internal static var version = ""

    public init() {}

    public static func main(version: String) {
        Self.$version.withValue(version) {
            Self.main()
        }
    }

    public func run() throws {
        throw CleanExit.helpRequest(self)
    }
}
