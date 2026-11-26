@testable import ComposeVolumeClaimKit
import Testing

@Suite("Rules, claims and reports")
struct ModelTests {
    @Test func rulePairs() {
        for rule in Rule.allCases {
            if let opposite = rule.opposite {
                #expect(opposite.opposite == rule)
                #expect(opposite.holds != rule.holds)
                #expect(rule.canonical(affirmed: true).1 == (rule.canonical(affirmed: true).0 == rule))
            } else {
                #expect(rule.canonical(affirmed: false) == (rule, false))
            }
        }
        #expect(Rule.namedVolumeSurvivesDown.canonical(affirmed: true) == (.namedVolumeLostOnDown, false))
        #expect(Rule.namedVolumeLostOnDown.canonical(affirmed: true) == (.namedVolumeLostOnDown, true))
        #expect(Rule.declarationRequired.holds && !Rule.declarationRequired.canonical(affirmed: false).1)
    }

    @Test func repeatKeys() {
        let finding = FileFinding(problem: .undeclaredVolume, service: "db", line: 4, detail: "data")
        #expect(finding.source.isEmpty)
        let claims: [VolumeClaim.Kind] = [.rule(.bindHidesImage, affirmed: true),
                                          .mountType(spec: "data:/x", statedBind: true),
                                          .volumeName(key: "data", stated: "data", actual: nil), .file(finding)]
        #expect(claims.map { VolumeClaim(kind: $0, sentence: "s").repeatKey }
            == ["rule:bindHidesImage:true", "type:data:/x:true", "name:data:data", "file:undeclaredVolume:data"])
    }

    @Test func reports() {
        let claim = VolumeClaim(kind: .rule(.bindHidesImage, affirmed: true), sentence: "s")
        let holds = VolumeFinding(claim: claim, severity: .holds, correction: nil)
        let caution = VolumeFinding(claim: claim, severity: .caution, correction: "look")
        var wrong = VolumeFinding(claim: claim, severity: .wrong, correction: "fix")
        wrong.isRepeated = true
        #expect(VolumeReport(findings: []).verdict == .noClaims)
        #expect(VolumeReport(findings: [holds]).verdict == .verified)
        #expect(VolumeReport(findings: [holds, caution]).verdict == .caution)
        let report = VolumeReport(findings: [holds, caution, wrong])
        #expect(report.verdict == .wrong && report.flagged.count == 2 && report.repeatedCount == 1)
        #expect(report.corrections == ["look", "fix"])
        #expect(report.summary == "wrong: 3 claim(s), 1 wrong, 1 caution")
        #expect(VolumeFinding.Severity.holds < .caution && VolumeReport.Verdict.allCases.count == 4)
    }

    @Test func problems() {
        #expect(FileProblem.allCases.filter(\.isRefused).count == 6)
        #expect(FileProblem.duplicateTarget.isWrong && !FileProblem.duplicateTarget.isRefused)
        #expect(!FileProblem.unknownMode.isWrong && !FileProblem.nocopyOnBind.isWrong)
    }
}
