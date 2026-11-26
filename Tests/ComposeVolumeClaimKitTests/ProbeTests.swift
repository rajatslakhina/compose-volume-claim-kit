@testable import ComposeVolumeClaimKit
import Testing

@Suite("Probe answers")
struct ProbeTests {
    let checker = VolumeClaimChecker()

    static func key(_ finding: VolumeFinding) -> String {
        switch finding.claim.kind {
        case let .rule(rule, _): "rule:\(rule.rawValue)"
        case let .mountType(spec, _): "type:\(spec.prefix { $0 != ":" })"
        case let .volumeName(key, _, _): "name:\(key)"
        case let .file(file): "file:\(file.problem.rawValue)"
        }
    }

    @Test func wrongAnswersGetExactlyTheirNote() {
        for probe in Probes.wrong {
            let flagged = checker.check(probe.answer, context: probe.question).flagged.map(Self.key)
            #expect(flagged == [probe.expected], "\(probe.answer)")
        }
    }

    @Test func correctAnswersGetNoNote() {
        for probe in Probes.correct + Probes.reviewed + Probes.ownedElsewhere {
            let report = checker.check(probe.answer, context: probe.question)
            #expect(report.flagged.isEmpty, "\(probe.answer): \(report.flagged.map(Self.key))")
        }
    }

    @Test func otherDomainsStateNothing() {
        for sentence in Probes.otherDomain {
            #expect(checker.claims(in: sentence, context: Probes.pgQuestion).isEmpty, "\(sentence)")
        }
    }
}
