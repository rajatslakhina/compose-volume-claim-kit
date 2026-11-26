/// The corrections people read.
enum Wording {
    static func rule(_ rule: Rule) -> String {
        switch rule {
        case .namedVolumeLostOnDown, .namedVolumeSurvivesDown, .downVolumesKeepsNamed, .downVolumesRemovesNamed,
             .downVolumesRemovesExternal, .downVolumesKeepsExternal, .externalCreatedIfMissing, .externalMustExist:
            lifecycle(rule)
        default:
            content(rule)
        }
    }

    /// What `down`, `-v` and `external` do to volumes.
    static func lifecycle(_ rule: Rule) -> String {
        switch rule {
        case .namedVolumeLostOnDown, .namedVolumeSurvivesDown:
            "`docker compose down` removes the containers and networks and keeps named volumes; only `down -v` "
                + "(`--volumes`) deletes them."
        case .downVolumesKeepsNamed, .downVolumesRemovesNamed:
            "`docker compose down -v` deletes the named volumes the file declares (and anonymous ones); their data "
                + "is gone."
        case .downVolumesRemovesExternal, .downVolumesKeepsExternal:
            "`docker compose down -v` never deletes an `external` volume; remove it with `docker volume rm`."
        default:
            "Compose does not create an `external` volume: `up` stops with \"external volume not found\" until it "
                + "exists (`docker volume create <name>`)."
        }
    }

    /// What a mount shows, and where paths and data live.
    static func content(_ rule: Rule) -> String {
        switch rule {
        case .bindSeededFromImage, .bindHidesImage:
            "A bind mount shows the host folder as it is: the image's files at that path are hidden, not copied "
                + "into it."
        case .newVolumeStartsEmpty, .newVolumeSeededFromImage:
            "An empty volume gets a copy of what the image has at that path the first time it is mounted (unless "
                + "`nocopy`); only a bind mount hides the image's files."
        case .volumeRefreshedOnRebuild, .volumeKeptOnRebuild:
            "Rebuilding or recreating keeps a volume, named or anonymous, and its content; a volume that already has "
                + "files is not copied into again. Use `docker compose up -V` (`--renew-anon-volumes`) or remove the "
                + "volume to get the new image's files."
        case .relativeToWorkingDirectory, .relativeToComposeFile:
            "Relative paths resolve from the compose file's directory (the first `-f` file's, or "
                + "`--project-directory`), not from the directory `docker compose` runs in."
        case .namedVolumeInProjectFolder, .namedVolumeManagedByDocker:
            "A named volume lives in Docker's own storage (`/var/lib/docker/volumes`, inside the VM on Docker "
                + "Desktop), not in the project folder; a path like `./data` makes a bind mount instead."
        default:
            "A named volume a service uses must be declared under the top-level `volumes:` key; compose refuses the "
                + "file otherwise (\"refers to undefined volume\")."
        }
    }

    static func mountType(_ spec: String, source: String) -> String {
        if MountReader.isPath(source) {
            return "`\(spec)` is a bind mount: a source starting with `.`, `/` or `~` is a host path, and its files "
                + "live there, not in a Docker volume."
        }
        return "`\(spec)` mounts the named volume `\(source)`, not a folder: write `./\(source)` for a host folder."
    }

    static func volumeName(key: String, stated: String, actual: String?) -> String {
        guard let actual else {
            return "Compose names the volume `<project>_\(key)` (the project is the folder name unless `name:`, "
                + "`COMPOSE_PROJECT_NAME` or `-p` sets it), not `\(stated)`; add `name: \(stated)` under the volume "
                + "to use that name."
        }
        return "Docker calls the volume `\(actual)`, not `\(stated)`."
    }

    static func file(_ finding: FileFinding) -> String {
        let place = (finding.service.isEmpty ? "" : "`\(finding.service)`, ") + "line \(finding.line)"
        return "\(place): " + problem(finding)
    }

    static func problem(_ finding: FileFinding) -> String {
        let detail = finding.detail
        switch finding.problem {
        case .undeclaredVolume:
            let folder = detail.contains("/") ? " (a source without `./` is a volume name: write `./\(detail)` for "
                + "a host folder)" : ""
            return "`\(detail)` is not declared under the top-level `volumes:` key, so compose refuses the "
                + "file\(folder)."
        case .tooManyColons:
            return "`\(detail)` has more than three parts; compose refuses it. Join options with commas "
                + "(`:ro,z`)."
        case .emptySection:
            return "`\(detail)` has an empty part (often an unset variable); compose refuses it."
        case .missingType:
            return "`\(detail):` reads as a mapping (a short spec must not end in `:`), and a mapping entry needs "
                + "`type:`; compose refuses it."
        case .externalWithDriver:
            return "an `external` volume cannot set `driver` or `driver_opts`; compose refuses the file."
        default:
            return mountProblem(finding)
        }
    }

    static func mountProblem(_ finding: FileFinding) -> String {
        let detail = finding.detail
        switch finding.problem {
        case .relativeTarget:
            return "the container path `\(detail)` is not absolute; the engine refuses to create the container."
        case .duplicateTarget:
            return "a second mount on `\(detail)`; compose keeps only the last one and drops the earlier."
        case .unknownMode:
            return "compose does not know the option `\(detail)` and drops it, so the mount is read-write; use "
                + "`ro`."
        default:
            return "`nocopy` only applies to volumes; a bind mount is never copied into."
        }
    }
}
