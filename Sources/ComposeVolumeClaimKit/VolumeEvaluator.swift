/// Judges claims: rules against what compose and the engine do, a stated mount type against the spec, a stated
/// name against the one Docker gives, file lines by what compose and the engine do with them.
struct VolumeEvaluator {
    func judge(_ claim: VolumeClaim) -> VolumeFinding {
        switch claim.kind {
        case let .rule(rule, affirmed):
            if affirmed == rule.holds { return VolumeFinding(claim: claim, severity: .holds, correction: nil) }
            return VolumeFinding(claim: claim, severity: .wrong, correction: Wording.rule(rule))
        case let .mountType(spec, statedBind):
            let source = String(spec.prefix { $0 != ":" })
            if MountReader.isPath(source) == statedBind {
                return VolumeFinding(claim: claim, severity: .holds, correction: nil)
            }
            return VolumeFinding(claim: claim, severity: .wrong, correction: Wording.mountType(spec, source: source))
        case let .volumeName(key, stated, actual):
            if Self.nameHolds(key: key, stated: stated, actual: actual) {
                return VolumeFinding(claim: claim, severity: .holds, correction: nil)
            }
            return VolumeFinding(claim: claim, severity: .wrong,
                                 correction: Wording.volumeName(key: key, stated: stated, actual: actual))
        case let .file(finding):
            return VolumeFinding(claim: claim, severity: finding.problem.isWrong ? .wrong : .caution,
                                 correction: Wording.file(finding))
        }
    }

    /// With the project name unknown, any `<project>_<key>` with a usable project name holds.
    static func nameHolds(key: String, stated: String, actual: String?) -> Bool {
        if let actual { return stated == actual }
        guard stated.hasSuffix("_" + key) else { return false }
        let project = String(stated.dropLast(key.count + 1))
        return VolumeProject.normalize(project) == project
    }
}

/// Reads an answer's claims about compose volumes and judges each against what compose and the engine do and the
/// compose file the conversation shows.
public struct VolumeClaimChecker: Sendable {
    public let reader: VolumeClaimReader

    public init() {
        reader = VolumeClaimReader()
    }

    /// What the answer and its context (the question, earlier turns) show.
    public func scene(for text: String, context: String = "") -> VolumeScene {
        SceneReader.read(answer: text, context: context, earlier: nil)
    }

    public func claims(in text: String, context: String = "") -> [VolumeClaim] {
        reader.claims(in: text, scene: scene(for: text, context: context))
    }

    public func judge(_ claim: VolumeClaim) -> VolumeFinding {
        VolumeEvaluator().judge(claim)
    }

    public func check(_ text: String, context: String = "") -> VolumeReport {
        check(text, context: context, earlier: nil).report
    }

    func check(_ text: String, context: String, earlier: VolumeScene?) -> (report: VolumeReport, scene: VolumeScene) {
        let scene = SceneReader.read(answer: text, context: context, earlier: earlier)
        let findings = reader.claims(in: text, scene: scene).map(VolumeEvaluator().judge)
        return (VolumeReport(findings: findings), scene)
    }
}

/// Checks the answers of one conversation in turn: a compose file or `.env` shown in an earlier answer still counts
/// for a later one, and a mistake stated again after it was flagged is marked as repeated.
public actor VolumeLedger {
    public struct Statistics: Sendable, Hashable {
        public var reviews = 0
        public var claims = 0
        public var flagged = 0
        public var repeated = 0
    }

    public nonisolated let checker: VolumeClaimChecker
    public private(set) var statistics = Statistics()
    private var scene: VolumeScene?
    private var flaggedBefore: Set<String> = []

    public init(checker: VolumeClaimChecker = VolumeClaimChecker()) {
        self.checker = checker
    }

    public func review(_ text: String, context: String = "") -> VolumeReport {
        let (report, scene) = checker.check(text, context: context, earlier: scene)
        self.scene = scene
        let findings = report.findings.map { finding in
            var marked = finding
            if finding.severity >= .caution, flaggedBefore.contains(finding.claim.repeatKey) {
                marked.isRepeated = true
            }
            return marked
        }
        let marked = VolumeReport(findings: findings)
        flaggedBefore.formUnion(marked.flagged.map(\.claim.repeatKey))
        statistics.reviews += 1
        statistics.claims += marked.findings.count
        statistics.flagged += marked.flagged.count
        statistics.repeated += marked.repeatedCount
        return marked
    }

    /// Starts a new conversation.
    public func forget() {
        scene = nil
        flaggedBefore = []
    }
}
