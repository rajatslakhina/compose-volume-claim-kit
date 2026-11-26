@testable import ComposeVolumeClaimKit
import Testing

@Suite("Parity with docker compose config")
struct ParityTests {
    /// `parity.py` runs compose under `env -i`, so these are unset there.
    let variables = Variables(unset: ["VOL", "DIR", "UNSET_DIR"])

    static func type(_ mount: Mount) -> String {
        switch mount.kind {
        case .bind: "bind"
        case .volume, .anonymous: "volume"
        // The fixture's only long-syntax type besides bind and volume.
        case .other: "tmpfs"
        }
    }

    @Test func everyCaseMatches() throws {
        #expect(ParityFixture.rows.count == 144)
        for row in ParityFixture.rows {
            guard case let .project(project) = VolumeProject.read(row.yaml, variables: variables) else {
                Issue.record("not read: \(row.yaml)")
                continue
            }
            let refused = project.problems.contains { $0.problem.isRefused && $0.problem != .relativeTarget }
            #expect(refused == row.refused, "\(row.yaml)")
            guard !row.refused else { continue }
            for (name, mounts) in row.services {
                let kit = (project.service(name)?.mounts ?? []).map {
                    "\(Self.type($0)) \($0.source ?? "") \($0.target) \($0.readOnly) \($0.noCopy)"
                }.sorted()
                let compose = mounts.map { "\($0.0) \($0.1) \($0.2) \($0.3) \($0.4)" }.sorted()
                #expect(kit == compose, "\(row.yaml)")
                // The engine refuses a container path that is not absolute; compose's config shows it as written.
                let relative = mounts.contains { !$0.2.hasPrefix("/") }
                let reported = project.problems.contains { $0.problem == .relativeTarget && $0.service == name }
                #expect(relative == reported, "\(row.yaml)")
            }
            for (key, name) in row.names {
                #expect(project.volumeName(key, project: project.name ?? "proj") == name, "\(row.yaml)")
            }
        }
    }
}
