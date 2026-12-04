import Foundation

struct BuildInfo {
    private let info = Bundle.main.infoDictionary ?? [:]
    private var version: String { info["CFBundleShortVersionString"] as? String ?? "unknown" }
    private var build: String { info["CFBundleVersion"] as? String ?? "unknown" }
    private var revision: String { info["TileRudderSourceRevision"] as? String ?? "unknown" }

    var menuTitle: String {
        let shortRevision = String(revision.prefix(7))
        let suffix = revision.hasSuffix("-dirty") ? "-dirty" : ""
        return "TileRudder \(version) (\(shortRevision)\(suffix))"
    }

    var copyText: String {
        #if arch(arm64)
        let architecture = "arm64"
        #elseif arch(x86_64)
        let architecture = "x86_64"
        #else
        let architecture = "unknown"
        #endif
        let os = ProcessInfo.processInfo.operatingSystemVersion
        return """
        TileRudder \(version) (build \(build))
        Commit: \(revision)
        Architecture: \(architecture)
        macOS: \(os.majorVersion).\(os.minorVersion).\(os.patchVersion)
        """
    }
}
