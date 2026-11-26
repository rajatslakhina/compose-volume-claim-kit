/// What the conversation shows that decides how its volumes behave: the compose file, the variables compose
/// substitutes, and the project name.
public struct VolumeScene: Sendable, Hashable {
    /// The last compose file shown.
    public internal(set) var project: VolumeProject?
    public internal(set) var variables = Variables()
    /// The conversation is about Docker at all.
    public internal(set) var aboutDocker = false
    /// Problems in the answer's own last compose file, without lines the question already showed (an answer quotes
    /// the broken file to explain it).
    var answerProblems: [FileFinding] = []

    public init() {}

    /// The project name compose uses, when the conversation sets one: `COMPOSE_PROJECT_NAME` from the shell, then
    /// from `.env`, then the file's `name:`. (`-p` wins over all of them; a folder name is the fallback.)
    public var projectName: String? {
        variables.value("COMPOSE_PROJECT_NAME").flatMap(VolumeProject.normalize) ?? project?.name
    }

    /// The keys the last compose file declares under `volumes:`.
    var keys: Set<String> {
        Set(project?.declarations.map(\.key) ?? [])
    }

    /// The name Docker gives a declared volume, when the conversation shows enough to say.
    public func volumeName(_ key: String) -> String? {
        project?.volumeName(key, project: projectName)
    }
}

enum BlockKind: Equatable {
    case compose
    case env
    case shell
    case other
    case prose
}

enum SceneReader {
    static func kind(of block: AnswerBlock, after prose: String) -> BlockKind {
        guard case let .code(info) = block.kind else { return .prose }
        let topLevel = block.lines.filter { $0.first.map { !$0.isWhitespace } == true }
        let foreign = ["apiVersion:", "kind:", "jobs:", "on:", "steps:"]
        if topLevel.contains(where: { line in foreign.contains { line.hasPrefix($0) } }) { return .other }
        if VolumeProject.looksLikeCompose(block.text) { return .compose }
        if ["env", "dotenv"].contains(String(info.prefix { !" :{".contains($0) })) || info.contains(".env")
            || (EnvFile.looksLikeEnvFile(block.lines) && prose.contains(".env")) {
            return .env
        }
        return .shell
    }

    static func classify(_ text: String) -> [(block: AnswerBlock, kind: BlockKind)] {
        var previous = ""
        return AnswerBlocks.split(text).map { block in
            let kind = kind(of: block, after: previous)
            if kind == .prose { previous = block.lines.last { !$0.trimmed.isEmpty }?.folded ?? "" }
            return (block, kind)
        }
    }

    static let dockerWords = ["docker", "compose", "container", "containers", "dockerfile", "bind mount",
                              "bind mounts", "named volume", "named volumes", "docker-compose"]

    static func read(answer: String, context: String, earlier: VolumeScene?) -> VolumeScene {
        let answerBlocks = classify(answer)
        let contextBlocks = classify(context)
        var scene = VolumeScene()
        scene.variables = variables(contextBlocks + answerBlocks, earlier: earlier?.variables ?? Variables())
        let projects = { (blocks: [(block: AnswerBlock, kind: BlockKind)]) -> [VolumeProject] in
            blocks.filter { $0.kind == .compose }.compactMap { block in
                if case let .project(project) = VolumeProject.read(block.block.text, variables: scene.variables) {
                    return project
                }
                return nil
            }
        }
        let answerProjects = projects(answerBlocks)
        let shownProjects = projects(contextBlocks) + answerProjects
        scene.project = shownProjects.last ?? earlier?.project
        let quoted = Set(contextBlocks.filter { $0.kind != .prose }.flatMap(\.block.lines).map(\.trimmed))
        scene.answerProblems = (answerProjects.last?.problems ?? []).filter { !quoted.contains($0.source) }
        let folded = (answer + "\n" + context).folded
        let showsCompose = (contextBlocks + answerBlocks).contains { $0.kind == .compose }
        scene.aboutDocker = earlier?.aboutDocker == true || showsCompose || Words.containsAny(folded, dockerWords)
            || showsSpec(answer + "\n" + context)
        return scene
    }

    /// A `source:/target` spec in inline code, with words about mounting: `scp host:/tmp` alone is not one.
    static func showsSpec(_ text: String) -> Bool {
        Words.containsAny(text.folded, ["volume", "volumes", "mount", "mounts", "mounted"])
            && Sentences.codeSpans(text).contains(where: StatedReader.isSpec)
    }

    static func variables(_ blocks: [(block: AnswerBlock, kind: BlockKind)], earlier: Variables) -> Variables {
        var variables = earlier
        for (block, kind) in blocks {
            if kind == .env {
                for (name, value) in EnvFile.parse(block.lines) { variables.dotEnv[name] = value }
            } else if kind == .shell {
                let exports = block.lines.map(\.trimmed).filter { $0.hasPrefix("export ") }
                for (name, value) in EnvFile.parse(exports) { variables.shell[name] = value }
            }
        }
        return variables
    }
}
