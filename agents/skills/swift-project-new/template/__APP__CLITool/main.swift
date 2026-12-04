import __APP__CLI
import CLIKit

__APP__CLI.$version.withValue(SystemEmbeddedInfo.string(forKey: "CFBundleShortVersionString") ?? "") {
    __APP__CLI.main()
}
