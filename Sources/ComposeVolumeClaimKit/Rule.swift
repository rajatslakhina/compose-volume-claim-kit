/// A general statement about how compose and the engine treat volumes and bind mounts, settled against Docker
/// Compose 2.32.4 and Docker Engine 27.4.
public enum Rule: String, Sendable, Hashable, CaseIterable {
    /// `docker compose down` (without `-v`) deletes named volumes. Wrong: it removes containers and networks only.
    case namedVolumeLostOnDown
    /// Named volumes survive `docker compose down`. Holds.
    case namedVolumeSurvivesDown
    /// `docker compose down -v` keeps named volumes. Wrong: `-v` removes the named volumes the file declares.
    case downVolumesKeepsNamed
    /// `docker compose down -v` removes the named (and anonymous) volumes. Holds.
    case downVolumesRemovesNamed
    /// `docker compose down -v` removes `external` volumes too. Wrong: it never touches them.
    case downVolumesRemovesExternal
    /// `docker compose down -v` leaves `external` volumes alone. Holds.
    case downVolumesKeepsExternal
    /// Compose creates an `external` volume that does not exist. Wrong: `up` stops with "external volume not found".
    case externalCreatedIfMissing
    /// An `external` volume must exist before `up`. Holds.
    case externalMustExist
    /// A bind mount gets the image's files at its target. Wrong: it shows the host folder and hides the image's.
    case bindSeededFromImage
    /// A bind mount hides what the image has at its target. Holds.
    case bindHidesImage
    /// A new volume starts empty and hides the image's files. Wrong: the engine copies them into an empty volume.
    case newVolumeStartsEmpty
    /// An empty volume gets a copy of what the image has at its target (unless `nocopy`). Holds.
    case newVolumeSeededFromImage
    /// A volume (named or anonymous) picks up a rebuilt image's files, or starts fresh, on `up`, `--build`,
    /// `--force-recreate` or a restart. Wrong: compose keeps it, and a volume that has content is not copied into.
    case volumeRefreshedOnRebuild
    /// A volume keeps its content across rebuilds and recreates. Holds.
    case volumeKeptOnRebuild
    /// Relative paths resolve from the directory `docker compose` runs in. Wrong: from the compose file's directory.
    case relativeToWorkingDirectory
    /// Relative paths resolve from the compose file's directory (the first file's, with several `-f`). Holds.
    case relativeToComposeFile
    /// A named volume's files live in the project folder. Wrong: Docker keeps them in its own data directory.
    case namedVolumeInProjectFolder
    /// Docker stores a named volume in its own data directory. Holds.
    case namedVolumeManagedByDocker
    /// A named volume a service uses must be declared under the top-level `volumes:` key. Holds.
    case declarationRequired

    public var holds: Bool {
        switch self {
        case .namedVolumeSurvivesDown, .downVolumesRemovesNamed, .downVolumesKeepsExternal, .externalMustExist,
             .bindHidesImage, .newVolumeSeededFromImage, .volumeKeptOnRebuild, .relativeToComposeFile,
             .namedVolumeManagedByDocker, .declarationRequired:
            true
        default:
            false
        }
    }

    /// The rule that says the opposite, when there is one.
    var opposite: Rule? {
        Self.opposites[self]
    }

    static let opposites: [Rule: Rule] = {
        let pairs: [(Rule, Rule)] = [(.namedVolumeLostOnDown, .namedVolumeSurvivesDown),
                                     (.downVolumesKeepsNamed, .downVolumesRemovesNamed),
                                     (.downVolumesRemovesExternal, .downVolumesKeepsExternal),
                                     (.externalCreatedIfMissing, .externalMustExist),
                                     (.bindSeededFromImage, .bindHidesImage),
                                     (.newVolumeStartsEmpty, .newVolumeSeededFromImage),
                                     (.volumeRefreshedOnRebuild, .volumeKeptOnRebuild),
                                     (.relativeToWorkingDirectory, .relativeToComposeFile),
                                     (.namedVolumeInProjectFolder, .namedVolumeManagedByDocker)]
        var map: [Rule: Rule] = [:]
        for (first, second) in pairs {
            map[first] = second
            map[second] = first
        }
        return map
    }()

    /// The rule and whether it is stated true, written with the first rule of its pair (in declaration order).
    func canonical(affirmed: Bool) -> (Rule, Bool) {
        guard let opposite, let mine = Self.allCases.firstIndex(of: self),
              let theirs = Self.allCases.firstIndex(of: opposite), theirs < mine else { return (self, affirmed) }
        return (opposite, !affirmed)
    }
}
