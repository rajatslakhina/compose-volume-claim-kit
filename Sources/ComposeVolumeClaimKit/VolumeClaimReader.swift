/// Reads what an answer says about compose volumes: general statements, the mount type it gives a short spec, the
/// name it gives a declared volume, and the volume lines of the answer's own compose file.
public struct VolumeClaimReader: Sendable {
    public init() {}

    /// Sentences about other tools: there the same words mean other things (`docker run -v data:/x` needs no
    /// declaration, and its relative paths do resolve from the current directory).
    static let elsewhere = ["kubernetes", "k8s", "kubectl", "kubelet", "persistentvolume", "persistentvolumeclaim",
                            "persistent volume claim", "pvc", "pvcs", "hostpath", "swarm", "docker stack",
                            "stack deploy", "podman", "docker run", "docker rm", "docker container rm",
                            "docker create", "volume prune", "system prune", "ebs", "aws", "makefile", "gitignore",
                            "vagrant", "lxc", "lxd", "nomad", "ecs", "helm"]

    /// Conditions that state nothing themselves: "compose creates it if it doesn't exist" says what compose does.
    static let neutralTails = ["if it doesn't exist yet", "if it does not exist yet", "if it doesn't exist",
                               "if it does not exist", "if it isn't there", "if it is not there",
                               "when it doesn't exist", "if one doesn't exist", "if the volume doesn't exist",
                               "if it's missing", "if missing"]

    public func claims(in text: String, scene: VolumeScene) -> [VolumeClaim] {
        guard scene.aboutDocker else { return [] }
        var claims = scene.answerProblems.map { VolumeClaim(kind: .file($0), sentence: $0.source) }
        for block in AnswerBlocks.split(text) where block.kind == .prose {
            // Headings and questions state nothing.
            let lines = block.lines.filter { !$0.trimmed.hasPrefix("#") }
            for sentence in Sentences.split(lines) where !Words.containsAny(sentence.folded, Self.elsewhere)
                && !sentence.hasSuffix("?") {
                claims += self.claims(sentence: sentence, scene: scene)
            }
        }
        return claims
    }

    func claims(sentence: String, scene: VolumeScene) -> [VolumeClaim] {
        let context = SentenceContext(sentence: sentence, keys: scene.keys)
        var claims: [VolumeClaim] = []
        for raw in Sentences.clauses(Self.neutral(sentence)) {
            let scan = Scan(Clause(raw), context: context)
            var kinds = rules(scan).map { VolumeClaim.Kind.rule($0.rule, affirmed: $0.affirmed) }
            kinds += StatedReader.mountType(scan).map { [$0] } ?? []
            kinds += StatedReader.volumeName(scan, scene: scene).map { [$0] } ?? []
            claims += kinds.map { VolumeClaim(kind: $0, sentence: sentence) }
        }
        return claims
    }

    /// The sentence without the conditions that state nothing.
    static func neutral(_ sentence: String) -> String {
        var text = sentence.replacingOccurrences(of: "\u{2019}", with: "'")
        for tail in neutralTails {
            while let range = text.range(of: tail, options: .caseInsensitive) {
                text.removeSubrange(range)
            }
        }
        return text
    }

    struct Statement: Hashable {
        let rule: Rule
        let affirmed: Bool
    }

    /// The rules a clause states; two cues that contradict each other in one clause state nothing.
    func rules(_ scan: Scan) -> [Statement] {
        var found: [Statement] = []
        for cue in RuleCues.all where !scan.contains(cue.excludes) && !scan.clause.isInstruction {
            guard let topic = cue.topic(scan), let (phrase, words) = scan.match(cue.phrases, from: cue.topicFirst
                ? topic : nil), !scan.hypothetical(before: phrase),
                let negated = scan.turned(at: phrase, words: words),
                !cue.binds || scan.boundToVolume(at: phrase, phrase: words),
                cue.requires.isEmpty || scan.anyPosition(of: cue.requires) != nil else { continue }
            let (rule, affirmed) = cue.rule.canonical(affirmed: cue.affirms != negated)
            let statement = Statement(rule: rule, affirmed: affirmed)
            if !found.contains(statement) { found.append(statement) }
        }
        return found.filter { statement in
            !found.contains(Statement(rule: statement.rule, affirmed: !statement.affirmed))
        }
    }
}
