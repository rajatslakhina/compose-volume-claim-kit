@testable import ComposeVolumeClaimKit
import Testing

@Suite("Corrections")
struct WordingTests {
    @Test func everyRuleAndProblemHasACorrection() {
        let rules = Set(Rule.allCases.map(Wording.rule))
        #expect(rules.count == 10 && rules.allSatisfy { $0.hasSuffix(".") })
        let problems = FileProblem.allCases.map {
            Wording.file(FileFinding(problem: $0, service: "app", line: 2, detail: "d"))
        }
        #expect(Set(problems).count == FileProblem.allCases.count && problems.allSatisfy { $0.hasPrefix("`app`, line 2: ") })
    }

    @Test func details() {
        let undeclared = FileFinding(problem: .undeclaredVolume, service: "", line: 1, detail: "data/pg")
        #expect(Wording.file(undeclared).contains("`./data/pg`"))
        #expect(Wording.mountType("data:/x", source: "data").contains("`./data`"))
        #expect(Wording.volumeName(key: "d", stated: "d", actual: nil).contains("`<project>_d`"))
        #expect(Wording.volumeName(key: "d", stated: "d", actual: "p_d") == "Docker calls the volume `p_d`, not `d`.")
    }
}
