/// Which noun a phrase is about: "`down` removes the database container" removes a container, "the container is
/// recreated with the same volume" recreates a container, and neither says anything about a volume.
extension Scan {
    /// Where a phrase's subject or object stops being the phrase's.
    static let boundaries = [",", ";", " and ", " but ", " while ", " so ", " because "]
    static let nouns: Set<String> = ["volume", "volumes", "data", "container", "containers", "network", "networks",
                                     "image", "images"]
    static let volumeNouns: Set<String> = ["volume", "volumes", "data"]
    static let intransitive: Set<String> = ["survives", "survive", "persists", "persist", "stays", "stay", "remains",
                                            "remain"]

    func isNoun(_ word: String) -> Bool {
        Self.nouns.contains(word) || isVolume(word)
    }

    func isVolume(_ word: String) -> Bool {
        Self.volumeNouns.contains(word) || context.keys.contains { $0.folded == word }
    }

    static func words(_ text: Substring) -> [String] {
        text.split { !($0.isLetter || $0.isNumber || $0 == "_" || $0 == "-") }.map(String.init)
    }

    /// The last noun before `index`, within the phrase's part of the clause.
    func noun(before index: String.Index) -> String? {
        var text = plain[..<index]
        for boundary in Self.boundaries {
            if let range = text.range(of: boundary, options: .backwards) { text = text[range.upperBound...] }
        }
        return Self.words(text).last(where: isNoun)
    }

    /// The nouns after `index`, within the phrase's part of the clause. A short list after " and " ("containers and
    /// volumes") still belongs to the object; a longer stretch ("and the anonymous volume hides them") does not.
    func nouns(after index: String.Index) -> [String] {
        var text = plain[index...]
        for boundary in Self.boundaries {
            guard let range = text.range(of: boundary) else { continue }
            let rest = text[range.upperBound...]
            let tail = Self.boundaries.compactMap { rest.range(of: $0)?.lowerBound }.min().map { rest[..<$0] } ?? rest
            if boundary == " and ", Self.words(tail).count <= 3 { continue }
            text = text[..<range.lowerBound]
        }
        return Self.words(text).filter(isNoun)
    }

    /// Whether the phrase at `index` is about a volume: its subject is one, or (for a verb that takes an object) its
    /// object is; a phrase with neither ("`down` deletes it") is taken as meant.
    func boundToVolume(at index: String.Index, phrase: String) -> Bool {
        let subject = noun(before: index)
        let words = phrase.split(separator: " ")
        let participle = words.count == 2 && ["gets", "get"].contains(words[0]) && words[1].hasSuffix("ed")
        let passive = ["is ", "are "].contains { phrase.hasPrefix($0) } || participle
            || Self.intransitive.contains(phrase)
        let objects = passive ? [] : nouns(after: plain.index(index, offsetBy: phrase.count))
        if subject.map(isVolume) == true || objects.contains(where: isVolume) { return true }
        return subject == nil && objects.isEmpty
    }
}
