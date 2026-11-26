@testable import ComposeVolumeClaimKit
import Testing

@Suite("Judging claims")
struct EvaluatorTests {
    let evaluator = VolumeEvaluator()

    func severity(_ kind: VolumeClaim.Kind) -> VolumeFinding.Severity {
        evaluator.judge(VolumeClaim(kind: kind, sentence: "s")).severity
    }

    @Test func rulesAndTypes() {
        #expect(severity(.rule(.bindHidesImage, affirmed: true)) == .holds)
        #expect(severity(.rule(.bindHidesImage, affirmed: false)) == .wrong)
        #expect(severity(.mountType(spec: "./d:/x", statedBind: true)) == .holds)
        #expect(severity(.mountType(spec: "d:/x", statedBind: false)) == .holds)
        #expect(severity(.mountType(spec: "d:/x", statedBind: true)) == .wrong)
        let correction = evaluator.judge(VolumeClaim(kind: .mountType(spec: "./d:/x", statedBind: false),
                                                     sentence: "s")).correction
        #expect(correction?.contains("is a bind mount") == true)
    }

    @Test func names() {
        #expect(severity(.volumeName(key: "data", stated: "app_data", actual: "app_data")) == .holds)
        #expect(severity(.volumeName(key: "data", stated: "data", actual: "app_data")) == .wrong)
        #expect(severity(.volumeName(key: "data", stated: "shop_data", actual: nil)) == .holds)
        #expect(severity(.volumeName(key: "data", stated: "data", actual: nil)) == .wrong)
        #expect(severity(.volumeName(key: "data", stated: "_data", actual: nil)) == .wrong)
        #expect(severity(.volumeName(key: "data", stated: "Shop_data", actual: nil)) == .wrong)
    }

    @Test func files() {
        let caution = FileFinding(problem: .unknownMode, service: "app", line: 3, detail: "rx")
        let wrong = FileFinding(problem: .duplicateTarget, service: "", line: 3, detail: "/x")
        #expect(severity(.file(caution)) == .caution && severity(.file(wrong)) == .wrong)
        #expect(Wording.file(wrong).hasPrefix("line 3: "))
    }

    @Test func checker() {
        let checker = VolumeClaimChecker()
        let answer = "A bind mount hides what the image has there."
        #expect(checker.claims(in: answer, context: Probes.pgQuestion).count == 1)
        #expect(checker.judge(checker.claims(in: answer).first ?? VolumeClaim(kind: .rule(.bindHidesImage,
                                                                                       affirmed: false),
                                                                            sentence: "")).severity == .holds)
        #expect(checker.scene(for: answer, context: Probes.pgQuestion).project?.declarations.count == 1)
        #expect(checker.check("Turn the volume up.").verdict == .noClaims)
    }

    @Test func ledgerMarksRepeats() async {
        let ledger = VolumeLedger()
        let first = await ledger.review("`docker compose down` deletes the `pgdata` volume.", context: Probes.pgFile)
        #expect(first.verdict == .wrong && first.repeatedCount == 0)
        // The compose file from the first turn still counts: `pgdata` is a declared volume.
        let second = await ledger.review("Named volumes are wiped by `docker compose down`.")
        #expect(second.flagged.first?.isRepeated == true)
        let statistics = await ledger.statistics
        #expect(statistics == VolumeLedger.Statistics(reviews: 2, claims: 2, flagged: 2, repeated: 1))
        await ledger.forget()
        #expect(await ledger.review("Named volumes are wiped by `docker compose down`.").repeatedCount == 0)
        #expect(ledger.checker.reader.claims(in: "x", scene: VolumeScene()).isEmpty)
    }
}
