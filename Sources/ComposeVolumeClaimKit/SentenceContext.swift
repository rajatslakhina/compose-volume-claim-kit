/// What a whole sentence says that a clause of it may lean on.
struct SentenceContext: Sendable {
    enum Down: Sendable, Hashable {
        /// `docker compose down`.
        case plain
        /// `docker compose down -v` or `--volumes`.
        case volumes
    }

    /// The `docker compose down` the sentence names, when it names one kind only.
    var down: Down?
    /// The sentence writes `-v` or `--volumes` somewhere: a plain `down` in it may be meant with the flag.
    var volumesFlag = false
    /// The sentence is about rebuilding or recreating the containers.
    var rebuild = false
    /// The sentence names something that does replace a volume's content: `down`, `-v`, `-V`, renewing, removing,
    /// pruning, `nocopy`, or a bind mount.
    var blocksRefresh = false
    /// The named volume keys the conversation declares.
    var keys: Set<String> = []

    init(sentence: String, keys: Set<String>) {
        self.keys = keys
        let folded = Sentences.plain(sentence)
        volumesFlag = Self.hasVolumesFlag(sentence)
        let mentions = Self.downMentions(sentence)
        down = Set(mentions).count == 1 ? mentions.first : nil
        rebuild = Words.containsAny(folded, Self.rebuildWords)
        blocksRefresh = volumesFlag || sentence.contains("-V") || Words.containsAny(folded, Self.refreshBlockers)
    }

    static let rebuildWords = [
        "--build", "rebuild", "rebuilding", "rebuilt", "rebuilds", "new image", "--force-recreate", "recreate",
        "recreates", "recreating", "every time you run", "each time you run", "every up", "each up", "restart",
        "restarts", "restarting", "redeploy", "every time the container starts", "each time the container starts",
        "on every start"
    ]
    static let refreshBlockers = [
        "down", "--renew-anon-volumes", "renew", "prune", "docker volume rm", "remove the volume", "delete the volume",
        "nocopy", "bind", "bind-mount", "bind-mounted"
    ]

    /// `-v` (lowercase, as its own word) or `--volumes` anywhere in the text.
    static func hasVolumesFlag(_ text: String) -> Bool {
        if text.contains("--volumes") { return true }
        var rest = Substring(text)
        while let range = rest.range(of: "-v") {
            let before = range.lowerBound == text.startIndex ? nil : text[text.index(before: range.lowerBound)]
            let after = range.upperBound == text.endIndex ? nil : text[range.upperBound]
            if !Words.isWord(before), before != "-", !Words.isWord(after), after != "-" { return true }
            rest = text[range.upperBound...]
        }
        return false
    }

    /// Each `docker compose down` the text names, with or without its volumes flag.
    static func downMentions(_ text: String) -> [Down] {
        var mentions: [Down] = []
        for piece in Sentences.pieces(text) {
            let folded = piece.text.folded
            if piece.isCode, folded == "down" || Words.contains(folded, "compose down") {
                mentions.append(hasVolumesFlag(piece.text) ? .volumes : .plain)
            } else if !piece.isCode, Words.contains(folded, "compose down") {
                mentions.append(.plain)
            }
        }
        return mentions
    }
}
