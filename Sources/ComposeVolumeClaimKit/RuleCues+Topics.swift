/// Where each rule's topic starts in a clause.
extension RuleCues {
    static let volumeWords = ["volume", "volumes", "data", "database"]
    static let bindWords = ["bind mount", "bind mounts", "bind-mount", "bind-mounts", "bind-mounted", "bind mounted",
                            "bind mounting", "bind-mounting", "host folder", "host directory", "local folder",
                            "local directory"]
    static let newVolumeWords = ["new volume", "new volumes", "new named volume", "new named volumes", "empty volume",
                                 "empty volumes", "empty named volume", "empty named volumes", "fresh volume",
                                 "fresh named volume", "newly created volume", "brand-new volume"]
    static let pathWords = ["path", "paths", "bind", "mount", "mounts", "volume", "volumes", "./", "../"]
    static let namedWords = ["named volume", "named volumes", "docker volume", "docker volumes"]

    /// A code span that is a volume key the conversation declares.
    static func keyCode(_ scan: Scan) -> String.Index? {
        scan.code { scan.context.keys.contains($0) }
    }

    /// The clause is about a volume's data.
    static func aboutVolumes(_ scan: Scan) -> Bool {
        scan.anyPosition(of: volumeWords) != nil || keyCode(scan) != nil
    }

    /// Where the clause itself names `docker compose down`.
    static func downPosition(_ scan: Scan) -> String.Index? {
        scan.code { $0.folded == "down" || Words.contains($0.folded, "compose down") }
            ?? scan.position(of: "compose down")
    }

    /// `docker compose down` without `-v`, in the clause or (when the sentence names one) leaned on.
    static func plainDown(_ scan: Scan) -> String.Index? {
        guard !scan.context.volumesFlag, aboutVolumes(scan) else { return nil }
        if let own = downPosition(scan) { return own }
        return scan.context.down == .plain ? scan.plain.startIndex : nil
    }

    /// `docker compose down -v`, in the clause or leaned on. A plain `down` next to a separate `-v` ("won't delete
    /// it unless you pass `-v`") is neither.
    static func volumesDown(_ scan: Scan) -> String.Index? {
        guard scan.context.volumesFlag, aboutVolumes(scan) else { return nil }
        if let own = downPosition(scan) {
            return Set(SentenceContext.downMentions(scan.clause.text)) == [.volumes] ? own : nil
        }
        return scan.context.down == .volumes ? scan.plain.startIndex : nil
    }

    static func externalDown(_ scan: Scan) -> String.Index? {
        guard scan.anyPosition(of: ["external"]) != nil else { return nil }
        return volumesDown(scan)
    }

    /// An `external` volume, outside a `down` statement.
    static func external(_ scan: Scan) -> String.Index? {
        guard downPosition(scan) == nil, scan.context.down == nil else { return nil }
        return scan.anyPosition(of: ["external"])
    }

    /// `./conf:/etc/app`, `~/data:/data`, `/srv:/srv`: a short spec whose source is a host path.
    static func isBindSpec(_ code: String) -> Bool {
        let parts = code.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count >= 2, let first = parts[0].first, ".~/".contains(first) else { return false }
        return parts[1].hasPrefix("/")
    }

    static func bind(_ scan: Scan) -> String.Index? {
        [scan.anyPosition(of: bindWords), scan.code(where: isBindSpec)].compactMap { $0 }.min()
    }

    static func newVolume(_ scan: Scan) -> String.Index? {
        guard !scan.contains(["bind", "nocopy", "host"]) else { return nil }
        return scan.anyPosition(of: newVolumeWords)
    }

    /// A volume, in a sentence about rebuilding or recreating that names nothing that does replace its content.
    static func refresh(_ scan: Scan) -> String.Index? {
        guard scan.context.rebuild, !scan.context.blocksRefresh, newVolume(scan) == nil else { return nil }
        return [scan.anyPosition(of: ["volume", "volumes"]), keyCode(scan)].compactMap { $0 }.min()
    }

    /// Where relative paths resolve from; `include:` and `extends:` files resolve from their own folder.
    static func relative(_ scan: Scan) -> String.Index? {
        guard scan.anyPosition(of: pathWords) != nil,
              scan.anyPosition(of: ["include", "included", "includes", "extends", "project-directory"]) == nil
        else { return nil }
        return scan.anyPosition(of: ["relative", "resolved", "resolves", "resolve"])
    }

    static func namedVolume(_ scan: Scan) -> String.Index? {
        [scan.anyPosition(of: namedWords), keyCode(scan)].compactMap { $0 }.min()
    }

    static func declaration(_ scan: Scan) -> String.Index? {
        guard aboutVolumes(scan) || scan.code(where: { $0 == "volumes:" }) != nil else { return nil }
        return scan.anyPosition(of: ["declare", "declared", "declaring", "declaration"])
    }
}
