@testable import ComposeVolumeClaimKit
import Testing

@Suite("Reading compose volumes")
struct ProjectTests {
    func project(_ yaml: String, _ variables: Variables = Variables()) -> VolumeProject? {
        if case let .project(project) = VolumeProject.read(yaml, variables: variables) { return project }
        return nil
    }

    @Test func projectNames() {
        #expect(VolumeProject.normalize("My Proj") == "myproj")
        #expect(VolumeProject.normalize("Dir-Name.X") == "dir-namex")
        #expect(VolumeProject.normalize("_x") == nil && VolumeProject.normalize("") == nil)
        #expect(project("name: Shop\nservices:\n  app:\n    image: x\n")?.name == "shop")
    }

    @Test func volumeNames() throws {
        let yaml = "volumes:\n  a:\n  b:\n    name: shared\n  c:\n    external: true\n  d:\n    name: $UNSEEN\n"
        let file = try #require(project(yaml))
        #expect(file.volumeName("a", project: "p") == "p_a" && file.volumeName("a", project: nil) == nil)
        #expect(file.volumeName("b", project: nil) == "shared" && file.volumeName("c", project: nil) == "c")
        #expect(file.volumeName("d", project: "p") == nil && file.volumeName("zz", project: "p") == nil)
        #expect(file.declaration("d")?.writesName == true && file.declaration("a")?.line == 2)
    }

    @Test func readings() throws {
        #expect(VolumeProject.read("services:\n\tapp: x\n", variables: Variables()) != .none)
        #expect(VolumeProject.read("name: x\n", variables: Variables()) == .none)
        let file = try #require(project("services:\n  app:\n    image: x\n    volumes:\n      - ./d:/x\n  web:\n"))
        #expect(file.service("app")?.mount(at: "/x")?.kind == .bind && file.service("app")?.mount(at: "/y") == nil)
        #expect(file.service("web")?.mounts.isEmpty == true && file.service("zz") == nil)
        let odd = try #require(project("services:\n  a:\n    volumes: x\n  b:\n    volumes:\n      - []\n"))
        #expect(odd.services.allSatisfy(\.mounts.isEmpty) && odd.problems.map(\.problem) == [.missingType])
        #expect(ProjectReader(variables: Variables(), lines: ["a"]).itemLine("missing", after: 1) == 1)
        #expect(ProjectReader(variables: Variables(), lines: ["a"]).line(9).isEmpty)
    }

    @Test func shortSpecs() {
        #expect(MountReader.short("./a:b:/x") == MountReader.Reading())
        #expect(MountReader.short("/anon").mount?.kind == .anonymous)
        let named = MountReader.short("data:/x:ro,nocopy").mount
        #expect(named?.kind == .volume && named?.readOnly == true && named?.noCopy == true)
        #expect(MountReader.short("./d:/x:nocopy").problems.map(\.problem) == [.nocopyOnBind])
        #expect(!MountReader.isPath("") && MountReader.isPath("~/x"))
    }

    @Test func longSpecs() throws {
        let parse = { (yaml: String) -> MountReader.Reading in
            let node = (try? ComposeYAML.parse(yaml)) ?? .null
            return MountReader.long(node, resolve: { $0 })
        }
        #expect(parse("type: bind\nsource: ./d\n") == MountReader.Reading())
        #expect(parse("type: bind\ntarget: /x\n") == MountReader.Reading())
        #expect(parse("type: tmpfs\ntarget: /run\n").mount?.kind == .other)
        #expect(parse("source: ./d\n").problems.map(\.problem) == [.missingType])
        #expect(MountReader.long(.list([]), resolve: { $0 }).problems.map(\.detail) == [""])
        let bind = parse("type: bind\nsource: ./d\ntarget: /x\nvolume:\n  nocopy: true\n")
        #expect(bind.problems.map(\.problem) == [.nocopyOnBind])
    }

    @Test func fileProblems() throws {
        let yaml = """
        services:
          app:
            image: x
            volumes:
              - ./a:/x
              - ./b:/x
              - nope:/y
              - ./c:z
        volumes:
          ext:
            external: true
            driver: local
        """
        let file = try #require(project(yaml))
        #expect(file.problems.map(\.problem) == [.duplicateTarget, .undeclaredVolume, .relativeTarget,
                                                 .externalWithDriver])
        #expect(file.problems.map(\.line) == [6, 7, 8, 10])
        #expect(file.problems.first?.source == "- ./b:/x")
    }
}
