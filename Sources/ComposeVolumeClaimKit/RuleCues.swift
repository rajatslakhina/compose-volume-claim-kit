/// The words that state each rule. A clause states a rule when its topic is there, one of the cue's phrases is
/// there (after the topic, unless the cue says the order is free), and the clause holds no other negation than one
/// just before the phrase, which turns the statement round.
struct RuleCue: Sendable {
    let rule: Rule
    /// Whether the phrases say the rule is so (`true`) or not so (`false`).
    let affirms: Bool
    /// Where the topic starts, or `nil` when the clause is not about it.
    let topic: @Sendable (Scan) -> String.Index?
    let phrases: [String]
    var topicFirst = true
    /// Words anywhere in the clause that make it state nothing for this cue.
    var excludes: [String] = []
    /// The phrase must be about a volume: its subject or object (see `Scan.boundToVolume`).
    var binds = false
    /// Words one of which the clause must hold, code included ("the image's" for a statement about seeding).
    var requires: [String] = []
}

enum RuleCues {
    static let lostPhrases = [
        "deletes", "delete", "removes", "remove", "wipes", "wipe", "erases", "erase", "destroys", "throws away",
        "is wiped", "are wiped", "is deleted",
        "are deleted", "is removed", "are removed", "is erased", "are erased", "is lost", "are lost", "loses",
        "lose", "is gone", "are gone", "gets deleted", "get deleted", "gets wiped", "get wiped", "gets removed",
        "get removed", "gets rid of", "get rid of"
    ]
    static let keptPhrases = [
        "keeps", "keep", "is kept", "are kept", "survives", "survive", "persists", "persist", "stays", "stay",
        "remains", "remain", "is preserved", "are preserved", "preserves", "leaves", "is left", "are left",
        "is untouched", "are untouched"
    ]
    static let createdPhrases = [
        "creates it", "create it for you", "creates the volume", "creates one", "will create it", "creates them",
        "is created automatically", "are created automatically", "gets created", "get created", "makes it for you",
        "creates it for you", "creates the missing volume", "is created on the first", "is created on first"
    ]
    static let mustExistPhrases = [
        "must exist", "must already exist", "has to exist", "needs to exist", "need to exist", "have to exist",
        "must be created", "has to be created", "needs to be created", "need to be created", "have to be created",
        "is created outside", "are created outside", "you create it", "you create yourself", "create it yourself",
        "fails", "is not found", "stops with", "errors out"
    ]
    static let seededPhrases = [
        "copies the image's", "copy the image's", "copies the files from the image",
        "copies the contents of the image", "copies what the image has", "copies the existing files",
        "is populated with", "are populated with",
        "gets populated", "get populated", "is filled with the image's", "are filled with the image's",
        "gets the image's", "get the image's", "is seeded", "are seeded", "gets seeded", "is pre-populated",
        "is prepopulated", "copied into the host", "copied into it", "copied into the volume", "copied into the folder"
    ]
    static let hidePhrases = [
        "hides", "hide", "shadows", "shadow", "masks", "obscures", "replaces the image's", "replace the image's",
        "overrides the image's", "override the image's", "takes the place of", "is hidden", "are hidden"
    ]
    static let emptyPhrases = [
        "starts empty", "start empty", "starts out empty", "start out empty", "is created empty", "are created empty",
        "comes up empty", "is empty at first", "is always empty", "are always empty", "will be empty",
        "hides the image's", "hide the image's", "has none of the image's"
    ]
    static let refreshPhrases = [
        "gets the new", "get the new", "picks up the new", "pick up the new", "is updated", "are updated",
        "updates the files", "updates the volume", "is refreshed", "are refreshed", "is recreated", "are recreated",
        "starts fresh", "start fresh", "starts empty", "start empty", "is fresh", "is reset", "are reset",
        "is wiped", "are wiped", "copies the new", "is overwritten", "are overwritten", "gets a new",
        "gets the updated",
        "is replaced", "are replaced", "is emptied", "contains the new", "has the new", "is cleared"
    ]
    static let keptOnRebuildPhrases = [
        "keeps the old", "keep the old", "still has the old", "still holds the old", "still holds", "keeps its",
        "keep its", "keeps the previous", "is kept", "are kept", "is reused", "are reused", "survives", "survive",
        "persists", "persist", "stays", "is preserved", "are preserved", "keeps the data", "keeps your data",
        "keep your data", "reuses", "reuse", "still has"
    ]
    static let workingDirectoryPhrases = [
        "to the directory you run", "to the directory where you run", "to where you run", "to wherever you run",
        "to the folder you run", "to the folder where you run", "to the current directory", "to your current directory",
        "to the current working directory", "to your current working directory", "to the working directory",
        "to your working directory", "from the directory you run", "from where you run", "from wherever you run",
        "from the current directory", "from your current directory", "from the current working directory",
        "from the working directory", "from your current working directory", "to the directory you're in",
        "from the directory you're in", "to your shell's", "to the shell's current"
    ]
    static let composeFilePhrases = [
        "to the compose file", "to the docker-compose.yml", "to the compose.yaml", "to the directory of the compose",
        "to the compose file's", "to the first compose file", "to the project directory", "to the project folder",
        "from the compose file", "from the directory of the compose", "from the directory of the first compose",
        "from the first compose file", "from the project directory", "from the compose file's",
        "to the folder containing the compose", "to the directory containing the compose",
        "to the directory of the first compose", "to where the compose file"
    ]
    static let projectFolderPhrases = [
        "next to your compose file", "next to the compose file", "in your project folder", "in your project directory",
        "in the project folder", "in the project directory", "in the current directory", "in your repo",
        "in the repository", "beside the compose file", "alongside the compose file", "in a folder next to",
        "in your working directory", "in a local folder", "in a folder in your project", "in your project's folder",
        "inside your project", "inside the project folder", "inside your project folder"
    ]
    static let managedPhrases = [
        "docker manages", "managed by docker", "docker's data directory", "docker's storage", "inside the docker vm",
        "under docker's data root", "docker's own storage", "in docker's own", "docker keeps it", "docker stores it"
    ]
    static let requiredPhrases = [
        "need to declare", "needs to be declared", "must be declared", "has to be declared", "have to declare",
        "has to declare", "must declare", "need to be declared", "have to be declared", "required to declare",
        "is required", "must be listed", "needs to be listed", "has to be listed", "need to list", "must be defined",
        "needs to be defined", "has to be defined"
    ]
    static let optionalPhrases = [
        "no need to declare", "is optional", "are optional", "without declaring", "optional to declare",
        "no declaration is needed", "no declaration needed", "skip the declaration"
    ]

    static let all: [RuleCue] = downCues + externalCues + imageCues + refreshCues + pathCues + declarationCues

    static let downCues: [RuleCue] = [
        RuleCue(rule: .namedVolumeLostOnDown, affirms: true, topic: plainDown, phrases: lostPhrases, topicFirst: false,
                excludes: ["anonymous", "external"] + notTheVolume, binds: true),
        RuleCue(rule: .namedVolumeSurvivesDown, affirms: true, topic: plainDown, phrases: keptPhrases,
                topicFirst: false, excludes: ["anonymous", "external"] + notTheVolume, binds: true),
        RuleCue(rule: .downVolumesRemovesNamed, affirms: true, topic: volumesDown, phrases: lostPhrases,
                topicFirst: false, excludes: ["external"] + notTheVolume, binds: true),
        RuleCue(rule: .downVolumesKeepsNamed, affirms: true, topic: volumesDown, phrases: keptPhrases,
                topicFirst: false, excludes: ["external"] + notTheVolume, binds: true),
        RuleCue(rule: .downVolumesRemovesExternal, affirms: true, topic: externalDown, phrases: lostPhrases,
                topicFirst: false, excludes: notTheVolume, binds: true),
        RuleCue(rule: .downVolumesKeepsExternal, affirms: true, topic: externalDown, phrases: keptPhrases,
                topicFirst: false, excludes: notTheVolume, binds: true)
    ]

    /// "Everything except the volumes", "outside a volume", "unlike `down -v`": the statement is about the rest.
    static let notTheVolume = ["outside", "except", "other than", "apart from", "besides"] + comparisons

    /// Someone other than compose creates the volume: "another tool creates it" says nothing about compose.
    static let otherCreators = ["another tool", "yourself", "you create", "someone", "outside compose",
                                "outside of compose", "manually", "by hand", "terraform", "a script",
                                "another project", "tells compose"]

    static let externalCues: [RuleCue] = [
        RuleCue(rule: .externalCreatedIfMissing, affirms: true, topic: external, phrases: createdPhrases,
                excludes: ["docker volume create"] + otherCreators),
        RuleCue(rule: .externalMustExist, affirms: true, topic: external, phrases: mustExistPhrases)
    ]

    /// A comparison ("unlike a bind mount, a new volume is filled") states the other side.
    static let comparisons = ["unlike", "whereas", "while", "instead of", "rather than", "compared to", "as opposed to"]

    static let imageCues: [RuleCue] = [
        RuleCue(rule: .bindSeededFromImage, affirms: true, topic: bind, phrases: seededPhrases, topicFirst: false,
                excludes: comparisons + newVolumeWords + ["named volume", "named volumes"], requires: imageWords),
        RuleCue(rule: .bindHidesImage, affirms: true, topic: bind, phrases: hidePhrases, topicFirst: false,
                excludes: comparisons + newVolumeWords + ["named volume", "named volumes"]),
        RuleCue(rule: .newVolumeStartsEmpty, affirms: true, topic: newVolume, phrases: emptyPhrases,
                topicFirst: false, excludes: comparisons),
        RuleCue(rule: .newVolumeSeededFromImage, affirms: true, topic: newVolume, phrases: seededPhrases,
                topicFirst: false, excludes: comparisons, requires: imageWords)
    ]

    static let imageWords = ["image", "image's", "images"]

    static let refreshCues: [RuleCue] = [
        RuleCue(rule: .volumeRefreshedOnRebuild, affirms: true, topic: refresh, phrases: refreshPhrases,
                topicFirst: false, binds: true),
        RuleCue(rule: .volumeKeptOnRebuild, affirms: true, topic: refresh, phrases: keptOnRebuildPhrases,
                topicFirst: false, binds: true)
    ]

    static let pathCues: [RuleCue] = [
        RuleCue(rule: .relativeToWorkingDirectory, affirms: true, topic: relative, phrases: workingDirectoryPhrases),
        RuleCue(rule: .relativeToComposeFile, affirms: true, topic: relative, phrases: composeFilePhrases),
        RuleCue(rule: .namedVolumeInProjectFolder, affirms: true, topic: namedVolume, phrases: projectFolderPhrases,
                excludes: ["bind"]),
        RuleCue(rule: .namedVolumeManagedByDocker, affirms: true, topic: namedVolume, phrases: managedPhrases,
                excludes: ["bind"])
    ]

    static let declarationCues: [RuleCue] = [
        RuleCue(rule: .declarationRequired, affirms: true, topic: declaration, phrases: requiredPhrases,
                topicFirst: false, excludes: ["bind", "anonymous"]),
        RuleCue(rule: .declarationRequired, affirms: false, topic: declaration, phrases: optionalPhrases,
                topicFirst: false, excludes: ["bind", "anonymous"])
    ]
}
