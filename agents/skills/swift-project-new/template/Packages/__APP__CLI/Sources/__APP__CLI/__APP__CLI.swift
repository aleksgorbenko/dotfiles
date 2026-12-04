import ArgumentParser

public struct __APP__CLI: ParsableCommand {
    public static var configuration: CommandConfiguration {
        CommandConfiguration(commandName: "__SLUG__", version: Self.version)
    }

    @TaskLocal public static var version = ""

    public init() {}

    public func run() throws {
        throw CleanExit.helpRequest(self)
    }
}
