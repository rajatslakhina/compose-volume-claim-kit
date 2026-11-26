/// Something in a compose file's volumes that compose or the engine refuses, or that does not do what it looks like.
public enum FileProblem: String, Sendable, Hashable, CaseIterable {
    /// A service mounts a volume name (`data:/x`, `data/sub:/x`, long syntax `source: data`) that the top-level
    /// `volumes:` key does not declare: compose refuses the file ("refers to undefined volume").
    case undeclaredVolume
    /// A short spec with more than three parts (`./a:/x:ro:z`): compose refuses it ("too many colons").
    case tooManyColons
    /// A short spec with an empty part (`:/x`, often an unset variable): compose refuses it.
    case emptySection
    /// A `volumes:` entry that is a mapping without `type:`, often a short spec ending in `:` (`- ./d:/x:`), which
    /// YAML reads as a mapping: compose refuses it.
    case missingType
    /// `external: true` together with `driver:` or `driver_opts:`: compose refuses the file ("conflicting
    /// parameters").
    case externalWithDriver
    /// A container path that is not absolute (`./data:data`, `- data`, `/cache:ro`): compose accepts the file, the
    /// engine refuses to create the container ("mount path must be absolute").
    case relativeTarget
    /// Two mounts of one service on the same container path: compose keeps the last and drops the earlier silently.
    case duplicateTarget
    /// A short-spec option compose does not know (`:readonly`, `:rx`): it is dropped silently, so the mount is
    /// read-write.
    case unknownMode
    /// `:nocopy` on a bind mount: only volumes are copied into, so it changes nothing.
    case nocopyOnBind

    /// Compose or the engine stops on this file before any container runs.
    public var isRefused: Bool {
        [.undeclaredVolume, .tooManyColons, .emptySection, .missingType, .externalWithDriver, .relativeTarget]
            .contains(self)
    }

    /// Wrong as written, not only worth a second look.
    public var isWrong: Bool {
        isRefused || self == .duplicateTarget
    }
}

/// One file problem and where it is.
public struct FileFinding: Sendable, Hashable {
    public let problem: FileProblem
    /// The service, or the top-level volume key for `externalWithDriver`.
    public let service: String
    /// The line of the file the problem is on.
    public let line: Int
    /// The text the problem is about: the spec, the volume name, the container path, the option.
    public let detail: String
    /// The source line, for telling a line the question showed from one the answer wrote.
    let source: String

    public init(problem: FileProblem, service: String, line: Int, detail: String) {
        self.init(problem: problem, service: service, line: line, detail: detail, source: "")
    }

    init(problem: FileProblem, service: String, line: Int, detail: String, source: String) {
        self.problem = problem
        self.service = service
        self.line = line
        self.detail = detail
        self.source = source
    }
}
