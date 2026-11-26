/// One entry of a service's `volumes:`, as compose hands it to the engine.
public struct Mount: Sendable, Hashable {
    public enum Kind: String, Sendable, Hashable {
        /// A host path (`./data`, `/srv`, `~/x`).
        case bind
        /// A named volume, by its key under the top-level `volumes:`.
        case volume
        /// A volume with no name: a fresh one for each new container, kept across recreates.
        case anonymous
        /// `tmpfs`, `npipe`, `image` or `cluster` (long syntax only).
        case other
    }

    public let kind: Kind
    /// The host path or volume key, variables substituted; `nil` for an anonymous volume.
    public let source: String?
    public let target: String
    public let readOnly: Bool
    public let noCopy: Bool

    public init(kind: Kind, source: String?, target: String, readOnly: Bool = false, noCopy: Bool = false) {
        self.kind = kind
        self.source = source
        self.target = target
        self.readOnly = readOnly
        self.noCopy = noCopy
    }
}

/// Reads a `volumes:` entry the way compose 2.32.4 does.
enum MountReader {
    struct Issue: Hashable {
        let problem: FileProblem
        let detail: String
    }

    /// What one entry came to: a mount, the problems in it, or nothing this reader follows.
    struct Reading: Hashable {
        var mount: Mount?
        var problems: [Issue] = []
    }

    static let knownModes: Set<String> = ["ro", "rw", "z", "Z", "nocopy", "consistent", "cached", "delegated",
                                          "shared", "rshared", "slave", "rslave", "private", "rprivate"]

    /// A host path, not a volume name: compose reads a source starting with `.`, `/` or `~` as a path.
    static func isPath(_ source: String) -> Bool {
        guard let first = source.first else { return false }
        return ".~/".contains(first)
    }

    /// `source:target[:options]` or a bare `target`.
    static func short(_ spec: String) -> Reading {
        let parts = spec.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
        if parts.count > 3 { return refused(.tooManyColons, spec) }
        if parts.contains(where: \.isEmpty) { return refused(.emptySection, spec) }
        if parts.count == 1 { return finish(Mount(kind: .anonymous, source: nil, target: spec), modes: []) }
        // `./a:b:/x` makes compose read `b:/x` as the target; this reader leaves such a spec alone.
        if parts.count == 3, parts[2].contains("/") { return Reading() }
        let modes = parts.count == 3 ? parts[2].split(separator: ",").map(String.init) : []
        let source = parts[0]
        let mount = Mount(kind: isPath(source) ? .bind : .volume, source: source, target: parts[1],
                          readOnly: modes.contains("ro"), noCopy: modes.contains("nocopy"))
        return finish(mount, modes: modes)
    }

    static func refused(_ problem: FileProblem, _ spec: String) -> Reading {
        Reading(problems: [Issue(problem: problem, detail: spec)])
    }

    static func finish(_ mount: Mount, modes: [String]) -> Reading {
        var issues: [Issue] = []
        if !mount.target.hasPrefix("/") { issues.append(Issue(problem: .relativeTarget, detail: mount.target)) }
        issues += modes.filter { !knownModes.contains($0) }.map { Issue(problem: .unknownMode, detail: $0) }
        if mount.kind == .bind, mount.noCopy { issues.append(Issue(problem: .nocopyOnBind, detail: "nocopy")) }
        return Reading(mount: mount, problems: issues)
    }

    /// `type:`, `source:`, `target:`, `read_only:`, `volume: {nocopy: true}`.
    static func long(_ node: ComposeNode, resolve: (String) -> String?) -> Reading {
        // `- ./d:/x:` ends in a colon, so YAML reads a mapping with no `type:`; compose refuses it.
        guard let type = node["type"]?.text else {
            return refused(.missingType, node.entries?.first?.key ?? "")
        }
        guard let target = node["target"]?.text.flatMap(resolve) else { return Reading() }
        let source = node["source"]?.text.flatMap(resolve)
        let readOnly = node["read_only"]?.text.map(isTrue) ?? false
        let noCopy = node["volume"]?["nocopy"]?.text.map(isTrue) ?? false
        let kind: Mount.Kind
        switch type {
        case "volume":
            kind = source == nil ? .anonymous : .volume
        case "bind":
            guard source != nil else { return Reading() }
            kind = .bind
        default:
            kind = .other
        }
        let mount = Mount(kind: kind, source: source, target: target, readOnly: readOnly, noCopy: noCopy)
        return finish(mount, modes: [])
    }

    static func isTrue(_ text: String) -> Bool {
        ["true", "True", "TRUE"].contains(text)
    }
}
