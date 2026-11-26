import ComposeVolumeClaimKit

/// Runs answers about compose volumes through the checker and prints what each one came to.
@main
struct ComposeVolumeClaimDemo {
    static let database = """
    ```yaml
    services:
      db:
        image: postgres:18
        volumes:
          - pgdata:/var/lib/postgresql/data
    volumes:
      pgdata:
    ```
    """

    static let node = """
    ```yaml
    services:
      web:
        build: .
        volumes:
          - .:/app
          - /app/node_modules
    ```
    """

    static let shared = """
    ```yaml
    services:
      app:
        image: nginx:1.27
        volumes:
          - shared-data:/usr/share/nginx/html
    volumes:
      shared-data:
        external: true
    ```
    """

    static func show(_ title: String, _ answer: String, context: String) {
        let report = VolumeClaimChecker().check(answer, context: context)
        print("\n== \(title)")
        print("answer: \(answer.replacingOccurrences(of: "\n", with: " / "))")
        for finding in report.findings {
            print("  - \(finding.severity)" + (finding.correction.map { ": " + $0 } ?? ""))
        }
        print("  verdict: \(report.summary)")
    }

    static func main() async {
        print("ComposeVolumeClaimKit demo: answers about compose volumes, checked against Compose 2.32.4")
        show("1. down without -v", "Running `docker compose down` deletes the `pgdata` volume, so your database "
             + "starts empty next time.", context: database)
        show("2. down -v", "`docker compose down -v` deletes `pgdata` and everything in it.", context: database)
        show("3. external volumes", "With `external: true`, compose creates the volume if it doesn't exist yet.",
             context: shared)
        show("4. bind mount over image files", "When you bind-mount `./conf.d:/etc/nginx/conf.d`, Docker copies "
             + "the image's files into the host folder first.", context: "How do I change the nginx config?")
        show("5. stale node_modules", "After `docker compose up --build`, the `node_modules` volume gets the new "
             + "packages from the image.", context: node)
        show("6. the fix that holds", "The anonymous volume survives `docker compose up --build`, so it still "
             + "holds the old packages.", context: node)
        show("7. relative paths", "Relative bind paths like `./data` are relative to the directory you run "
             + "`docker compose` from.", context: database)
        show("8. bare name or folder", "`pgdata:/var/lib/postgresql/data` mounts the `pgdata` folder from your "
             + "project directory.", context: database)
        let dotEnv = database + "\nMy `.env`:\n```\nCOMPOSE_PROJECT_NAME=shop\n```"
        show("9. the volume's real name", "`docker volume ls` will list it as `pgdata`.", context: dotEnv)
        show("10. a compose file with five problems", """
        ```yaml
        services:
          app:
            image: nginx:1.27
            volumes:
              - ./base:/etc/nginx/conf.d
              - ./extra:/etc/nginx/conf.d
              - cache:/var/cache/nginx
              - /tmp:ro
              - ./html:/usr/share/nginx/html:readonly
        volumes:
          logs:
            external: true
            driver: local
        ```
        """, context: "Write me a compose file for nginx.")

        let ledger = VolumeLedger()
        _ = await ledger.review("`docker compose down` wipes named volumes.", context: database)
        let again = await ledger.review("So named volumes are deleted by `docker compose down`.")
        let statistics = await ledger.statistics
        print("\n== 11. one conversation")
        print("  second answer repeats a flagged mistake: \(again.repeatedCount) repeated")
        print("  ledger: \(statistics.reviews) reviews, \(statistics.claims) claims, \(statistics.flagged) flagged")

        let scene = VolumeClaimChecker().scene(for: dotEnv)
        let mount = scene.project?.service("db")?.mount(at: "/var/lib/postgresql/data")
        print("\n== 12. what the scene knows")
        print("  project \(scene.projectName ?? "unknown"); `pgdata` is \(scene.volumeName("pgdata") ?? "unknown"); "
            + "db mounts \(mount?.kind.rawValue ?? "nothing") \(mount?.source ?? "")")
    }
}
