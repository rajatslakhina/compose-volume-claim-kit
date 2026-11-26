@testable import ComposeVolumeClaimKit
import Testing

@Suite("What the conversation shows")
struct SceneTests {
    let checker = VolumeClaimChecker()

    @Test func projectNamePrecedence() {
        let file = "```yaml\nname: fromfile\nservices:\n  db:\n    image: x\n    volumes:\n      - d:/x\nvolumes:\n  d:\n```"
        #expect(checker.scene(for: file).projectName == "fromfile")
        #expect(checker.scene(for: file).volumeName("d") == "fromfile_d")
        let dotEnv = "My `.env`:\n```\nCOMPOSE_PROJECT_NAME=Env\n```\n" + file
        #expect(checker.scene(for: dotEnv).projectName == "env")
        let shell = "```sh\nexport COMPOSE_PROJECT_NAME=sh\ndocker compose up\n```\n" + dotEnv
        #expect(checker.scene(for: shell).projectName == "sh")
        #expect(VolumeScene().projectName == nil && VolumeScene().volumeName("d") == nil)
    }

    @Test func blocks() {
        let blocks = SceneReader.classify("x\n```yaml\nkind: Pod\n```\n```ini title=\".env\"\nA=1\n```\n```\nls\n```")
        #expect(blocks.map(\.kind) == [.prose, .other, .env, .shell])
        let unfollowed = checker.scene(for: "```yaml\nservices:\n\tdb: x\n```")
        #expect(unfollowed.project == nil && unfollowed.aboutDocker)
    }

    @Test func quotedLinesAreNotTheAnswers() {
        let broken = "```yaml\nservices:\n  db:\n    image: x\n    volumes:\n      - nope:/x\n```"
        #expect(checker.check("Here it is again:\n" + broken, context: "Why?\n" + broken).verdict == .noClaims)
        #expect(checker.check("Try:\n" + broken).verdict == .wrong)
    }

    @Test func dockerSignals() {
        #expect(!checker.scene(for: "Turn the volume down.").aboutDocker)
        #expect(!checker.scene(for: "Copy it with `scp host:/tmp/x .`").aboutDocker)
        #expect(checker.scene(for: "Mount `data:/x` there.").aboutDocker)
    }
}
