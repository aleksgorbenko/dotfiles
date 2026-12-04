import __APP__CLI
import CLIKit

__APP__CLI.main(version: SystemEmbeddedInfo.string(forKey: "CFBundleShortVersionString") ?? "")
