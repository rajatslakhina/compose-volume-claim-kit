/// Reads what a clause states about one spec or one volume: whether `data:/x` is a bind mount, and what Docker
/// calls a declared volume.
enum StatedReader {
    static let bindPhrases = [
        "bind mount", "bind-mount", "bind mounts", "bind-mounts", "host folder", "host directory",
        "folder on the host", "directory on the host", "folder on your machine", "directory on your machine",
        "folder from your project", "folder from the project", "directory from your project",
        "directory from the project", "folder in your project", "from your project directory",
        "from your project folder", "from the project directory", "local folder", "local directory"
    ]
    static let namedPhrases = [
        "named volume", "docker volume", "volume that docker manages", "volume docker manages",
        "docker-managed volume", "managed volume", "docker's storage", "docker's own storage", "docker manages",
        "managed by docker", "docker's data"
    ]
    static let namePhrases = [
        "names the volume", "names it", "will show the volume as", "shows the volume as", "will show it as",
        "shows it as", "shows up as", "show up as", "appears as", "is listed as", "will be listed as",
        "the real name is", "its real name is", "the actual name is", "creates a volume named",
        "creates a volume called", "creates the volume as", "is created as", "will be created as", "will be named",
        "becomes", "will list it as", "lists it as"
    ]

    /// `source:/target[:options]` naming a bind mount or a named volume.
    static func isSpec(_ code: String) -> Bool {
        guard code.contains(":"), let mount = MountReader.short(code).mount else { return false }
        return mount.kind != .anonymous && mount.target.hasPrefix("/")
    }

    /// "`data:/x` mounts the `data` folder from your project": the clause's one spec and the type it states.
    static func mountType(_ scan: Scan) -> VolumeClaim.Kind? {
        let specs = scan.codes.filter { isSpec($0.code) }
        guard specs.count == 1, let spec = specs.first, !scan.clause.isInstruction else { return nil }
        let bind = scan.match(bindPhrases, from: spec.range.upperBound)
        let named = scan.match(namedPhrases, from: spec.range.upperBound)
        guard (bind == nil) != (named == nil), let (position, phrase) = bind ?? named,
              !scan.hypothetical(before: position),
              let negated = scan.turned(at: position, words: phrase) else { return nil }
        return .mountType(spec: spec.code, statedBind: (bind != nil) != negated)
    }

    static func isName(_ text: String) -> Bool {
        !text.isEmpty && text.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || "_.-".contains($0)) }
    }

    /// "`docker volume ls` will show the volume as `pgdata`": the volume, the name stated, and Docker's name.
    static func volumeName(_ scan: Scan, scene: VolumeScene) -> VolumeClaim.Kind? {
        guard scan.anyPosition(of: ["volume", "volumes"]) != nil, scan.negations == 0, !scan.clause.isInstruction,
              !scan.contains(["key", "declare", "declared", "under", "refer", "refers"]),
              let (position, _) = scan.match(namePhrases),
              let stated = scan.codes.first(where: { $0.range.lowerBound > position })?.code, isName(stated)
        else { return nil }
        let before = scan.codes.filter { $0.range.upperBound <= position }.map(\.code)
        let keys = scene.keys
        guard let key = before.last(where: keys.contains) ?? (keys.count == 1 ? keys.first : nil),
              let declaration = scene.project?.declaration(key),
              !declaration.writesName || declaration.name != nil else { return nil }
        return .volumeName(key: key, stated: stated, actual: scene.volumeName(key))
    }
}
