@testable import ComposeVolumeClaimKit
import Testing

@Suite("Reading statements")
struct ReaderTests {
    let checker = VolumeClaimChecker()

    func kinds(_ answer: String, _ context: String = Probes.pgQuestion) -> [VolumeClaim.Kind] {
        checker.claims(in: answer, context: context).map(\.kind)
    }

    @Test func volumesFlag() {
        #expect(SentenceContext.hasVolumesFlag("run `down -v`") && SentenceContext.hasVolumesFlag("--volumes"))
        #expect(!SentenceContext.hasVolumesFlag("up -V") && !SentenceContext.hasVolumesFlag("--verbose -vv"))
        #expect(SentenceContext.downMentions("compose down then `docker compose down -v`") == [.plain, .volumes])
    }

    @Test func sentenceLevelReadings() {
        #expect(kinds("Running compose down deletes the volumes.") == [.rule(.namedVolumeLostOnDown, affirmed: true)])
        #expect(kinds("`docker compose down -v` stops the app, but the volumes stay.")
            == [.rule(.downVolumesKeepsNamed, affirmed: true)])
        #expect(kinds("`docker compose down` deletes and keeps the volume.").isEmpty)
        #expect(kinds("Docker creates an external volume if it is missing.").isEmpty)
        #expect(kinds("You might think a bind mount copies the image's files.").isEmpty)
        #expect(kinds("Does `docker compose down` delete volumes?").isEmpty)
        #expect(kinds("# `docker compose down` deletes volumes").isEmpty)
    }

    @Test func neutralTails() {
        #expect(VolumeClaimReader.neutral("It creates it if it doesn\u{2019}t exist.") == "It creates it .")
    }

    @Test func mountTypes() {
        #expect(kinds("`data:/x` is not a bind mount.") == [.mountType(spec: "data:/x", statedBind: false)])
        #expect(kinds("`data:/x` is a named volume, not a host folder.").isEmpty)
        #expect(kinds("Use `data:/x` as a bind mount.").isEmpty)
        #expect(kinds("`a:/x` and `b:/y` are bind mounts.").isEmpty)
        #expect(!StatedReader.isSpec("/anon") && !StatedReader.isSpec("a:b") && StatedReader.isSpec("a:/b"))
    }

    @Test func volumeNames() {
        let two = "```yaml\nservices:\n  db:\n    image: x\n    volumes:\n      - a:/x\n      - b:/y\nvolumes:\n  a:\n  b:\n```"
        #expect(kinds("Compose names the volume `b` as `shop_b`.", two).isEmpty)
        #expect(kinds("The `b` volume shows up as `shop_b`.", two)
            == [.volumeName(key: "b", stated: "shop_b", actual: nil)])
        #expect(kinds("The volume shows up as `shop_b`.", two).isEmpty)
        #expect(kinds("The volume shows up as `a b`.", two).isEmpty)
        let unseen = "```yaml\nservices:\n  db:\n    image: x\n    volumes:\n      - a:/x\nvolumes:\n  a:\n    name: $N\n```"
        #expect(kinds("The volume shows up as `a`.", unseen).isEmpty)
        #expect(StatedReader.isName("my-vol_1.x") && !StatedReader.isName("") && !StatedReader.isName("a/b"))
    }
}
