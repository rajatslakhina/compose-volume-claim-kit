/// A top-level `volumes:` entry.
public struct VolumeDeclaration: Sendable, Hashable {
    public let key: String
    /// `name:`, variables substituted; `nil` when unset or when it uses a variable nobody set.
    public let name: String?
    /// The entry writes `name:`, whether or not its value is known.
    public let writesName: Bool
    public let external: Bool
    public let line: Int
}

/// A service and the mounts compose gives its containers.
public struct VolumeService: Sendable, Hashable {
    public let name: String
    /// In file order, after compose drops an earlier mount on a repeated target.
    public let mounts: [Mount]

    public func mount(at target: String) -> Mount? {
        mounts.first { $0.target == target }
    }
}

/// What a compose file says about volumes: the project name it sets, the volumes it declares, each service's
/// mounts, and the lines compose or the engine refuse.
public struct VolumeProject: Sendable, Hashable {
    /// Top-level `name:`, normalized the way compose does (lowercased, other characters than `a-z0-9_-` dropped).
    public let name: String?
    public let declarations: [VolumeDeclaration]
    public let services: [VolumeService]
    /// Every problem in the file, in file order.
    public let problems: [FileFinding]

    public func declaration(_ key: String) -> VolumeDeclaration? {
        declarations.last { $0.key == key }
    }

    public func service(_ name: String) -> VolumeService? {
        services.first { $0.name == name }
    }

    /// The name Docker gives a declared volume: its `name:`, its key when `external`, else `<project>_<key>`;
    /// `nil` when that needs a project name nobody gave.
    public func volumeName(_ key: String, project: String?) -> String? {
        guard let declaration = declaration(key) else { return nil }
        if declaration.writesName { return declaration.name }
        if declaration.external { return key }
        return project.map { "\($0)_\(key)" }
    }

    /// The project name compose makes of a folder name or `name:`; `nil` when nothing usable is left.
    public static func normalize(_ name: String) -> String? {
        let kept = String(name.lowercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber || "_-".contains($0)) })
        guard let first = kept.first, first.isLetter || first.isNumber else { return nil }
        return kept
    }

    enum Reading: Hashable {
        case project(VolumeProject)
        /// YAML this reader does not follow.
        case unfollowed(String)
        /// Not a compose file.
        case none
    }

    static func read(_ text: String, variables: Variables) -> Reading {
        let root: ComposeNode
        do {
            root = try ComposeYAML.parse(text)
        } catch {
            return .unfollowed(error.reason)
        }
        guard root["services"] != nil || root["volumes"] != nil else { return .none }
        return .project(ProjectReader(variables: variables, lines: text.components(separatedBy: "\n")).read(root))
    }

    /// Whether a code block is a compose file.
    static func looksLikeCompose(_ text: String) -> Bool {
        text.components(separatedBy: "\n").contains { $0.hasPrefix("services:") || $0.hasPrefix("volumes:") }
    }
}

/// Reads a compose file's volumes.
struct ProjectReader {
    let variables: Variables
    let lines: [String]

    /// The text with variables substituted, or `nil` when it uses one the conversation does not set (compose would
    /// take it from an unseen shell) or one this reader does not follow.
    func resolve(_ text: String) -> String? {
        guard let result = try? Interpolation.resolve(text, variables), result.unknown.isEmpty else { return nil }
        return result.value
    }

    func line(_ number: Int) -> String {
        number > 0 && number <= lines.count ? lines[number - 1].trimmed : ""
    }

    func read(_ root: ComposeNode) -> VolumeProject {
        var problems: [FileFinding] = []
        var declarations: [VolumeDeclaration] = []
        for entry in root["volumes"]?.entries ?? [] {
            let external = entry.value["external"]?.text.map(MountReader.isTrue) ?? false
            let written = entry.value["name"]?.text
            declarations.append(VolumeDeclaration(key: entry.key, name: written.flatMap(resolve),
                                                  writesName: written != nil, external: external, line: entry.line))
            if external, entry.value["driver"] != nil || entry.value["driver_opts"] != nil {
                problems.append(FileFinding(problem: .externalWithDriver, service: entry.key, line: entry.line,
                                            detail: entry.key, source: line(entry.line)))
            }
        }
        let keys = Set(declarations.map(\.key))
        var services: [VolumeService] = []
        for entry in root["services"]?.entries ?? [] {
            let (service, found) = self.service(entry, declared: keys)
            services.append(service)
            problems += found
        }
        let name = root["name"]?.text.flatMap(resolve).flatMap(VolumeProject.normalize)
        let ordered = problems.enumerated().sorted { ($0.element.line, $0.offset) < ($1.element.line, $1.offset) }
        return VolumeProject(name: name, declarations: declarations, services: services,
                             problems: ordered.map(\.element))
    }

    struct Entry {
        let mount: Mount?
        var issues: [MountReader.Issue]
        let line: Int
    }

    /// Compose keeps the last mount on a target and drops the earlier ones, then checks that every volume the
    /// remaining mounts use is declared.
    func service(_ entry: ComposeEntry, declared: Set<String>) -> (VolumeService, [FileFinding]) {
        guard let volumes = entry.value.entry("volumes") else {
            return (VolumeService(name: entry.key, mounts: []), [])
        }
        var kept: [Entry] = []
        var searchFrom = volumes.line
        for item in volumes.value.items ?? [] {
            let reading: MountReader.Reading
            let number: Int
            if let text = item.text {
                number = itemLine(text, after: searchFrom)
                guard let spec = resolve(text) else { continue }
                reading = MountReader.short(spec)
            } else {
                number = item.entries?.first?.line ?? searchFrom
                reading = MountReader.long(item, resolve: resolve)
            }
            searchFrom = max(searchFrom, number)
            var current = Entry(mount: reading.mount, issues: reading.problems, line: number)
            if let target = reading.mount?.target, kept.contains(where: { $0.mount?.target == target }) {
                kept.removeAll { $0.mount?.target == target }
                current.issues.append(MountReader.Issue(problem: .duplicateTarget, detail: target))
            }
            kept.append(current)
        }
        for index in kept.indices {
            if let mount = kept[index].mount, mount.kind == .volume, let source = mount.source,
               !declared.contains(source) {
                kept[index].issues.append(MountReader.Issue(problem: .undeclaredVolume, detail: source))
            }
        }
        let problems = kept.flatMap { item in
            item.issues.map {
                FileFinding(problem: $0.problem, service: entry.key, line: item.line, detail: $0.detail,
                            source: line(item.line))
            }
        }
        return (VolumeService(name: entry.key, mounts: kept.compactMap(\.mount)), problems)
    }

    /// The line of a list item: the first line after `after` that holds it.
    func itemLine(_ text: String, after: Int) -> Int {
        for number in (after + 1)...max(after + 1, lines.count) where number <= lines.count
            && lines[number - 1].contains(text) {
            return number
        }
        return after
    }
}
