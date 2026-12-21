/// The version of the package: of the command, its options, exit codes and
/// JSON, and of its libraries' public API. A release changes it, in the pull
/// request that adds the release to CHANGELOG.md, and the Maintainer then tags
/// that commit with it; the release workflow refuses a tag that differs.
/// AGENTS.md, *Releases and versions*. Item 28 of TODOs-Archive.md.
public enum Version {
    public static let current = "0.1.0"
}
