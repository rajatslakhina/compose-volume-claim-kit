# ComposeVolumeClaimKit

Ask a model why the database is empty after a restart and it will often tell you that `docker compose down`
deleted the volume. It didn't: `down` keeps named volumes, and only `down -v` removes them. Ask why new npm
packages don't show up and you may hear that `up --build` refreshes the `node_modules` volume. It doesn't: compose
keeps that volume, and Docker never copies into a volume that already has files.

ComposeVolumeClaimKit reads what an answer says about compose volumes and bind mounts, and checks each statement
against what Docker Compose 2.32.4 and Docker Engine 27.4 actually do. It also checks the volume lines of any
compose file the answer writes. It is part of an ecosystem of Swift packages around
[ProviderGatewayKit](https://github.com/rajatslakhina/foundation-model-provider-gateway): the gateway gets the
answer, this kit says which parts of it are wrong and what is true instead.

![Architecture](Screenshots/architecture.svg)

## What it checks

**General statements** (19 rules, each stated as so or not so):

| Rule | Wrong when the answer says | What compose and the engine do |
|---|---|---|
| `namedVolumeLostOnDown` | `docker compose down` deletes named volumes | `down` removes containers and networks; volumes stay |
| `downVolumesKeepsNamed` | `down -v` keeps them | `-v` deletes the named volumes the file declares |
| `downVolumesRemovesExternal` | `down -v` deletes an `external` volume | it never touches one |
| `externalCreatedIfMissing` | compose creates an `external` volume that is missing | `up` stops with "external volume not found" |
| `bindSeededFromImage` | a bind mount gets the image's files | the host folder is shown as it is; the image's files are hidden |
| `newVolumeStartsEmpty` | a new volume starts empty | an empty volume gets a copy of the image's files (unless `nocopy`) |
| `volumeRefreshedOnRebuild` | `up --build`, a rebuild or a recreate refreshes a volume | compose keeps it; `-V` renews anonymous volumes |
| `relativeToWorkingDirectory` | relative paths resolve from where you run the command | from the compose file's directory |
| `namedVolumeInProjectFolder` | a named volume lives in the project folder | in Docker's own storage |
| `declarationRequired` | a named volume needs no top-level declaration | compose refuses the file ("undefined volume") |

Each of the first nine has a counterpart that holds (`namedVolumeSurvivesDown`, `bindHidesImage`, and so on), so a
correct statement is marked as verified rather than skipped.

**Stated mount types.** "`data:/var/lib/postgresql/data` mounts the `data` folder from your project" is wrong: a
source without `./`, `/` or `~` is a volume name. "`./data:/x` is a named volume" is wrong the other way.

**Stated names.** "`docker volume ls` will show `pgdata`" is wrong unless the volume sets `name:` or is `external`:
compose calls it `<project>_pgdata`. The project name comes from `COMPOSE_PROJECT_NAME` (shell, then `.env`), then
the file's `name:`; when none is shown, any `<project>_pgdata` holds and a bare `pgdata` does not.

**File problems** in the answer's own last compose file (lines the question already showed are not flagged):

| Problem | Example | What happens |
|---|---|---|
| `undeclaredVolume` | `- db-data:/var/lib/postgresql/data` with no top-level entry | compose refuses the file |
| `tooManyColons` | `- ./a:/x:ro:z` | compose refuses it |
| `emptySection` | `- :/x` (often an unset variable) | compose refuses it |
| `missingType` | `- ./d:/x:` (YAML reads a mapping) | compose refuses it |
| `externalWithDriver` | `external: true` with `driver:` or `driver_opts:` | compose refuses the file |
| `relativeTarget` | `- /cache:ro`, `- ./d:data`, `- data` | the engine refuses the container |
| `duplicateTarget` | two mounts on `/etc/nginx/conf.d` | compose keeps the last, drops the earlier |
| `unknownMode` (caution) | `- ./src:/app:readonly` | the option is dropped; the mount is read-write |
| `nocopyOnBind` (caution) | `- ./d:/x:nocopy` | no effect: bind mounts are never copied into |

## Install

```swift
.package(url: "https://github.com/rajatslakhina/compose-volume-claim-kit.git", from: "1.0.1")
```

Then depend on the `ComposeVolumeClaimKit` product. No other dependencies; Swift 6, macOS 13, iOS 16, tvOS 16,
watchOS 9.

## Usage

```swift
import ComposeVolumeClaimKit

let question = "Where does my database data live?\n" + composeFile
let report = VolumeClaimChecker().check(answer, context: question)
switch report.verdict {
case .wrong, .caution:
    print(report.corrections.joined(separator: "\n"))
case .verified, .noClaims:
    break
}
```

For a conversation, keep one `VolumeLedger`. A compose file or `.env` from an earlier turn still counts, and a
mistake stated again after it was flagged is marked as repeated:

```swift
let ledger = VolumeLedger()
let first = await ledger.review(answer1, context: question)
let second = await ledger.review(answer2, context: followUp)
print(second.repeatedCount, await ledger.statistics)
```

`VolumeClaimChecker().scene(for:context:)` gives what the conversation shows: the declared volumes, each
service's mounts, the project name and `volumeName(_:)`.

With ProviderGatewayKit, check the text the gateway returns before you show it:

```swift
let response = try await LLMSession(router: router).send(question)
let review = await ledger.review(response.text, context: question)
```

## How it reads an answer

A statement counts when its topic is in the clause (`docker compose down`, `external`, a bind mount, a new volume,
"relative paths"), one of the rule's phrases follows, and the clause holds no negation other than one right before
the phrase ("doesn't delete", "is not a bind mount"), which turns it round. A few things keep it quiet on correct
answers:

- `-v` counts only on the `down` it belongs to: "`down` won't delete the volume unless you pass `-v`" states nothing.
- Sentences about other tools state nothing here: `docker run -v data:/x` needs no declaration, and its relative
  paths do resolve from the current directory. The same goes for Kubernetes, Swarm, Podman, Makefiles and git.
- `include:` and `extends:` files resolve paths from their own folder, so path statements about them are skipped.
- A comparison ("unlike a bind mount, a new volume is filled with the image's files") states the other side, so the
  bind-mount rules leave it alone.
- Conditions such as "if it doesn't exist" are removed before negations are counted: "compose creates it if it
  doesn't exist" still says compose creates it.
- Questions, headings and instructions ("Declare the volume under `volumes:`") state nothing.
- A phrase must be about a volume (1.0.1). "`down` removes the database container" removes a container, "the
  container is recreated with the same volume" recreates a container, and "another tool creates the volume" says
  nothing about compose: the reader checks the phrase's subject (and, for a verb that takes one, its object) and
  reads the statement only when that is a volume, its data or a declared volume key. "Everything except the
  volumes", "outside a volume" and comparisons are left alone. Statements about seeding need the image named, and
  `--project-directory` moves the path base, so path statements next to it are skipped.

**One mistake, one note.** Two neighbouring statements belong to other kits in this series and are left alone:
"paths in the override file resolve from its own directory" (`ComposeMergeClaimKit`'s `pathsRelativeToOverride`)
and "a later file's `volumes:` list replaces the earlier one" (its `listReplaced`). Both directions were measured. The 34 wrong
answers and 92 correct ones in this kit's probe corpus get no note from the seven Docker and YAML kits already
published (`YAMLClaimKit`, `DockerfileClaimKit`, `EntrypointClaimKit`, `ComposeClaimKit`, `ComposeMergeClaimKit`,
`ComposeCommandClaimKit`, `HealthcheckClaimKit`); the override-path answer does get one from `ComposeMergeClaimKit`,
which is why it sits on this kit's must-stay-quiet list. The other way round, 2,027 strings taken from the test
files of seven Docker kits (`compose-claim`, `compose-merge`, `compose-command`, `healthcheck`, `dockerfile`,
`entrypoint`, `dockerignore`) get no note from this kit.

## What the oracle showed

Every fact the rules rest on was run, not looked up: `docker compose config --format json` under `env -i` for
parsing, and containers on colima for behaviour.

- `data:/x`, `data/sub:/x` and long-syntax `source: data` all need a top-level declaration; `./data`, `/srv`, `~/x`,
  `.` and `../x` are host paths.
- Relative sources resolve from the first file's directory, even for paths written in `-f deploy/override.yaml`;
  `-f sub/compose.yaml` run from the parent resolves from `sub/`; `--project-directory` moves the base.
- Two mounts on one target: compose keeps the last, silently, and checks declarations after that.
- `:rx` and `:readonly` are dropped silently; `:ro:z` is refused ("too many colons"); `- ./d:/x:` is a YAML mapping
  and refused.
- `- /cache:ro` reads as source `/cache`, target `ro`, and the engine refuses it ("mount path must be absolute").
- Names: `<project>_<key>`, `name:` as written, an `external` volume's key. Project name order: `-p`, then
  `COMPOSE_PROJECT_NAME` from the shell, then from `.env`, then `name:`, then the folder name (lowercased, other
  characters than `a-z0-9_-` dropped).
- A new volume mounted over `/usr/local/bin` of `postgres:18` showed the image's files; a bind mount there was empty;
  a `nocopy` volume over `/usr/local/share` (which holds `keyrings` and `man` in the image) was empty. A volume that already held a file got nothing from the image; one emptied after its
  first use was filled again on the next mount.
- `up --force-recreate` kept both the named and the anonymous volume's data; `up -V` gave a fresh anonymous volume;
  `down` kept named volumes and `up` after it gave a new anonymous one; `down -v` removed the named volumes and left
  an `external` one in place; a missing `external` volume stopped `up`.

## Demo

`swift run ComposeVolumeClaimDemo` runs twelve scenarios: `down` against `down -v`, `external`, a bind mount over
image files, a stale `node_modules`, relative paths, a bare name read as a folder, the real volume name with a
project from `.env`, a compose file with five problems, one conversation through `VolumeLedger`, and what the scene
knows. Two runs produce byte-identical output.

![Demo output](Screenshots/demo-output.svg)

## Quality

![Quality gates](Screenshots/quality-gates.svg)

- `swift build --build-tests`: 0 warnings, 0 errors.
- `swift test`: 47 tests in 11 suites (Swift Testing), all passing.
- `./Scripts/coverage.sh`: **100.00% of lines (1733) and functions (442) on all 23 library files**; regions 99.55%.
- `swiftlint lint --strict`: 0 violations (SwiftLint 0.63.2, tool-verified).
- Linux (`swift:6.0` in Docker on colima): 0 diagnostics, 47 tests, demo output byte-identical to macOS.
- Parity: `Scripts/parity.py` ran 144 compose files (44 written by hand, 100 generated from a seed) through
  `docker compose config`; for every one the kit agrees on whether compose refuses it, on every mount (type,
  source, target, read-only, `nocopy`), on which container paths the engine will refuse, and on each volume's name.
- Probes: 34 wrong answers each get exactly their one note; 67 correct answers, 25 correct answers from two review
  rounds, 1 answer owned by another kit and 12 sentences from other domains get none. The first 23 wrong and 34
  correct answers were written before the reader; the rest were written while testing it.

## 1.0.1

An independent review traced eight correct sentences through 1.0.0, and **all eight got a wrong note**: "`docker
compose down` removes the database container, but the data stays in the volume", "the container is recreated with
the same volume", "`external: true` tells compose that another tool creates the volume", "`pgdata:/x` keeps the files
in Docker's storage on the host", and four more. 1.0.0 counted a phrase wherever it stood in the clause. 1.0.1 binds
each `down`, `-v` and rebuild phrase to its subject or object, needs the image named for seeding statements, drops
"on the host" and "on your machine" as signs of a bind mount (named volumes are on the host too), and skips path
statements next to `--project-directory`. A second round, written against the new binding before tagging, found two
more false positives ("everything except the volumes", an "unlike `down -v`" contrast) and two misses ("containers
and volumes", "gets rid of"); all four are fixed. The 25 sentences are in the corpus as `Probes.reviewed` and new
wrong probes. Parity, the cross-kit checks and the demo output are unchanged.

## Still open

- One compose file at a time: merging several (`-f a -f b`) is `ComposeMergeClaimKit`'s, so a mount an override
  adds or replaces is not seen.
- What happens when a bind source is missing differs between hosts (on colima the engine's `chown` fails), so no
  rule reads statements about it.
- `tmpfs`, `volumes_from`, `configs` and `secrets` state nothing yet.
- Clauses with two negations, and lists joined by commas, are left unread.

## License

MIT. See [LICENSE](LICENSE).
