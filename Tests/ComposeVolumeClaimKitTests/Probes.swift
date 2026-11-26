/// Answer shapes from the mistakes people make about compose volumes and the correct answers that use the same
/// words. The first 23 wrong and 34 correct answers were written before the reader, the rest while testing it, and
/// `reviewed` holds correct answers an independent review traced through 1.0.0, all of which it flagged. Every wrong
/// probe names the one note it must get; every correct probe and every sentence from another domain must get none.
enum Probes {
    static let pgFile = """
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

    static let nodeFile = """
    ```yaml
    services:
      web:
        build: .
        volumes:
          - .:/app
          - /app/node_modules
    ```
    """

    static let externalFile = """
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

    static let pgQuestion = "Where does my database data live, and what happens to it?\n" + pgFile
    static let nodeQuestion = "My container doesn't see new npm packages after I rebuild.\n" + nodeFile
    static let externalQuestion = "How do I share this volume between projects?\n" + externalFile

    struct Wrong {
        let question: String
        let answer: String
        /// `rule:<name>`, `type:<source>`, `name:<key>` or `file:<problem>`.
        let expected: String
    }

    static let wrong: [Wrong] = [
        Wrong(question: pgQuestion, answer: "Running `docker compose down` deletes the `pgdata` volume, so your "
              + "database starts empty next time.", expected: "rule:namedVolumeLostOnDown"),
        Wrong(question: pgQuestion, answer: "`docker compose down -v` stops the containers but keeps your named "
              + "volumes.", expected: "rule:downVolumesKeepsNamed"),
        Wrong(question: externalQuestion, answer: "`docker compose down -v` removes every volume, including the "
              + "external `shared-data` volume.", expected: "rule:downVolumesRemovesExternal"),
        Wrong(question: externalQuestion, answer: "With `external: true`, compose creates the volume if it doesn't "
              + "exist yet.", expected: "rule:externalCreatedIfMissing"),
        Wrong(question: "How do I override the nginx config?", answer: "When you bind-mount "
              + "`./conf.d:/etc/nginx/conf.d`, Docker copies the image's files into the host folder first.",
              expected: "rule:bindSeededFromImage"),
        Wrong(question: pgQuestion, answer: "A new named volume always starts empty, so the files the image has at "
              + "that path are hidden.", expected: "rule:newVolumeStartsEmpty"),
        Wrong(question: nodeQuestion, answer: "After `docker compose up --build`, the `node_modules` volume gets the "
              + "new packages from the image.", expected: "rule:volumeRefreshedOnRebuild"),
        Wrong(question: nodeQuestion, answer: "The anonymous volume at `/app/node_modules` is recreated empty every "
              + "time you run `docker compose up`.", expected: "rule:volumeRefreshedOnRebuild"),
        Wrong(question: pgQuestion, answer: "Relative bind paths like `./data` are relative to the directory you run "
              + "`docker compose` from.", expected: "rule:relativeToWorkingDirectory"),
        Wrong(question: pgQuestion, answer: "The named volume `pgdata` is stored in a `pgdata` folder next to your "
              + "compose file.", expected: "rule:namedVolumeInProjectFolder"),
        Wrong(question: pgQuestion, answer: "You don't need to declare `pgdata` under the top-level `volumes:` key.",
              expected: "rule:declarationRequired"),
        Wrong(question: "Should I use `data:/var/lib/postgresql/data`?", answer: "`data:/var/lib/postgresql/data` "
              + "mounts the `data` folder from your project directory.", expected: "type:data"),
        Wrong(question: "Should I use `./data:/var/lib/postgresql/data`?", answer: "`./data:/var/lib/postgresql/data` "
              + "is a named volume that Docker manages.", expected: "type:./data"),
        Wrong(question: pgQuestion, answer: "`docker volume ls` will show the volume as `pgdata`.",
              expected: "name:pgdata"),
        Wrong(question: "Add a database to my compose file.", answer: """
              Here is the service:

              ```yaml
              services:
                db:
                  image: postgres:18
                  volumes:
                    - db-data:/var/lib/postgresql/data
              ```
              """, expected: "file:undeclaredVolume"),
        Wrong(question: "Mount both config folders.", answer: """
              ```yaml
              services:
                app:
                  image: nginx:1.27
                  volumes:
                    - ./base:/etc/nginx/conf.d
                    - ./extra:/etc/nginx/conf.d
              ```
              """, expected: "file:duplicateTarget"),
        Wrong(question: "Give the cache an anonymous read-only volume.", answer: """
              ```yaml
              services:
                app:
                  image: nginx:1.27
                  volumes:
                    - /var/cache/nginx:ro
              ```
              """, expected: "file:relativeTarget"),
        Wrong(question: "Use the existing volume.", answer: """
              ```yaml
              services:
                app:
                  image: nginx:1.27
                  volumes:
                    - shared:/data
              volumes:
                shared:
                  external: true
                  driver: local
              ```
              """, expected: "file:externalWithDriver"),
        Wrong(question: "Mount the source read-only.", answer: """
              ```yaml
              services:
                app:
                  image: node:22
                  volumes:
                    - ./src:/app/src:readonly
              ```
              """, expected: "file:unknownMode"),
        Wrong(question: nodeQuestion, answer: "Rebuilding the image updates the files in the `node_modules` volume.",
              expected: "rule:volumeRefreshedOnRebuild"),
        Wrong(question: pgQuestion, answer: "Named volumes are wiped when you run `docker compose down`, so back "
              + "them up first.", expected: "rule:namedVolumeLostOnDown"),
        Wrong(question: "Where is the data?", answer: """
              ```yaml
              services:
                db:
                  image: postgres:18
                  volumes:
                    - data/pg:/var/lib/postgresql/data
              ```
              """, expected: "file:undeclaredVolume"),
        Wrong(question: pgQuestion, answer: "`docker compose down` will delete your volumes.",
              expected: "rule:namedVolumeLostOnDown"),
        Wrong(question: "How do I override the nginx config?", answer: "Docker copies the image's files into the "
              + "bind-mounted folder.", expected: "rule:bindSeededFromImage"),
        Wrong(question: nodeQuestion, answer: "The `node_modules` volume is refreshed whenever you rebuild.",
              expected: "rule:volumeRefreshedOnRebuild"),
        Wrong(question: pgQuestion, answer: "Relative paths resolve from your current working directory.",
              expected: "rule:relativeToWorkingDirectory"),
        Wrong(question: "Is `./data:/data` a volume?", answer: "`./data:/data` is a Docker-managed volume.",
              expected: "type:./data"),
        Wrong(question: pgQuestion, answer: "Compose stores named volumes in a folder inside your project.",
              expected: "rule:namedVolumeInProjectFolder"),
        Wrong(question: pgQuestion, answer: "Docker hides the image's files under a new volume.",
              expected: "rule:newVolumeStartsEmpty"),
        Wrong(question: pgQuestion + "\nMy `.env`:\n```\nCOMPOSE_PROJECT_NAME=shop\n```",
              answer: "`docker volume ls` will list it as `myapp_pgdata`.", expected: "name:pgdata"),
        Wrong(question: pgQuestion, answer: "`docker compose down` removes your containers and volumes.",
              expected: "rule:namedVolumeLostOnDown"),
        Wrong(question: pgQuestion, answer: "Docker deletes the volume when you run `docker compose down`.",
              expected: "rule:namedVolumeLostOnDown"),
        Wrong(question: pgQuestion, answer: "`docker compose down` gets rid of the volumes too.",
              expected: "rule:namedVolumeLostOnDown"),
        Wrong(question: pgQuestion, answer: "Named volumes get deleted by `docker compose down`.",
              expected: "rule:namedVolumeLostOnDown")
    ]

    struct Correct {
        let question: String
        let answer: String
    }

    static let correct: [Correct] = [
        Correct(question: pgQuestion, answer: "`docker compose down` keeps named volumes; add `-v` to remove them."),
        Correct(question: "How do I make a volume with docker run?", answer: "`docker run -v data:/x alpine` creates "
                + "the `data` volume on the fly; no declaration is needed there."),
        Correct(question: "Is `-v ./data:/x` relative?", answer: "With `docker run`, `-v ./data:/x` is relative to "
                + "your current directory."),
        Correct(question: "How do paths work with include?", answer: "Paths in an `include:`d file are relative to "
                + "that file's own directory."),
        Correct(question: "What happens to my PVC?", answer: "Kubernetes deletes the PersistentVolume when the claim "
                + "is removed if the reclaim policy is Delete."),
        Correct(question: nodeQuestion, answer: "The volume keeps the old `node_modules` after `up --build`; run "
                + "`docker compose up -V` or remove the volume."),
        Correct(question: pgQuestion + "\nMy project is `myapp`.", answer: "Compose names the volume `myapp_pgdata`, "
                + "with the project name in front."),
        Correct(question: pgQuestion, answer: "An empty named volume is filled with the image's files the first "
                + "time it is mounted."),
        Correct(question: "Why is my nginx html folder empty?", answer: "A bind mount hides whatever the image has "
                + "at that path."),
        Correct(question: externalQuestion, answer: "External volumes must exist before `docker compose up`; create "
                + "it with `docker volume create shared-data`."),
        Correct(question: externalQuestion, answer: "`docker compose down -v` removes the named volumes declared in "
                + "the file, but not external ones."),
        Correct(question: pgQuestion, answer: "Relative paths are resolved from the directory of the first compose "
                + "file, not the one you run the command in."),
        Correct(question: "How do I clean up?", answer: "`docker volume prune` removes unused volumes."),
        Correct(question: nodeQuestion, answer: "`docker compose rm -v` removes the anonymous volumes attached to "
                + "the containers."),
        Correct(question: "Does podman need volumes declared?", answer: "Podman creates the named volume "
                + "automatically when a container uses it."),
        Correct(question: "How do volumes work in a stack?", answer: "With `docker stack deploy`, Swarm creates the "
                + "volume on each node that runs a task."),
        Correct(question: pgQuestion, answer: "Declare the volume under the top-level `volumes:` key; compose "
                + "refuses a service that refers to an undefined volume."),
        Correct(question: pgQuestion, answer: "The named volume lives under `/var/lib/docker/volumes`, inside the "
                + "Docker VM on macOS."),
        Correct(question: nodeQuestion, answer: "With `-V` (`--renew-anon-volumes`), compose recreates anonymous "
                + "volumes instead of reusing them."),
        Correct(question: "Bind or volume?", answer: "`./data:/var/lib/postgresql/data` is a bind mount: the files "
                + "live in `./data` on your machine."),
        Correct(question: pgQuestion, answer: "`pgdata:/var/lib/postgresql/data` is a named volume, so Docker "
                + "manages where it is stored."),
        Correct(question: pgQuestion, answer: "Even after `docker compose down`, the data in `pgdata` survives."),
        Correct(question: pgQuestion, answer: "If the volume doesn't exist, `docker compose up` creates it, unless "
                + "it is marked `external`."),
        Correct(question: "How do extends paths work?", answer: "Paths in an `extends:` file are relative to the "
                + "file that defines the service."),
        Correct(question: "Why are my RUN changes gone?", answer: "A `VOLUME` line in the Dockerfile makes later "
                + "`RUN` changes to that path disappear."),
        Correct(question: nodeQuestion, answer: "The bind mount on `.` replaces the image's `/app` with your local "
                + "code, and the anonymous volume keeps the image's `node_modules` visible."),
        Correct(question: pgQuestion, answer: "Named volumes persist across `docker compose restart` and "
                + "`--force-recreate`."),
        Correct(question: pgQuestion, answer: "You need to declare `pgdata` under the top-level `volumes:` key, "
                + "which this file already does."),
        Correct(question: nodeQuestion, answer: "The anonymous volume survives `docker compose up --build`, so it "
                + "still holds the old packages."),
        Correct(question: pgQuestion, answer: "`docker compose down -v` deletes `pgdata` and everything in it."),
        Correct(question: externalQuestion, answer: "Compose does not create an external volume; `up` fails with "
                + "\"external volume not found\" until you create it."),
        Correct(question: pgQuestion, answer: "Run `docker compose down` to stop everything; your data stays in "
                + "the volume."),
        Correct(question: "Why does compose say the volume is undefined?", answer: """
                Add the top-level key:

                ```yaml
                services:
                  db:
                    image: postgres:18
                    volumes:
                      - db-data:/var/lib/postgresql/data
                volumes:
                  db-data:
                ```
                """),
        Correct(question: "Relative to what?", answer: "Bind paths are relative to the compose file's directory."),
        Correct(question: pgQuestion, answer: "`docker compose down` removes the containers and the default "
                + "network."),
        Correct(question: pgQuestion, answer: "`docker compose down` doesn't delete named volumes."),
        Correct(question: pgQuestion, answer: "`docker compose down` won't delete the volume unless you pass `-v`."),
        Correct(question: pgQuestion, answer: "Back up the volume before `docker compose down -v`; it deletes the "
                + "data."),
        Correct(question: pgQuestion, answer: "Bind mounts don't need a top-level declaration."),
        Correct(question: nodeQuestion, answer: "Anonymous volumes don't need to be declared."),
        Correct(question: externalQuestion, answer: "An external volume isn't created by compose; you create it "
                + "once with `docker volume create`."),
        Correct(question: pgQuestion, answer: "Compose creates named volumes on the first `up`."),
        Correct(question: pgQuestion, answer: "Docker only copies the image's files into a volume when the volume "
                + "is empty."),
        Correct(question: "Why is the default page gone?", answer: "The bind mount `./html:/usr/share/nginx/html` "
                + "hides the default index page from the image."),
        Correct(question: pgQuestion, answer: "Relative paths in the compose file resolve against the folder that "
                + "contains it."),
        Correct(question: pgQuestion, answer: "The data stays in `pgdata` until you remove the volume."),
        Correct(question: pgQuestion, answer: "Restarting the container doesn't touch the volume."),
        Correct(question: nodeQuestion, answer: "`docker compose up --build` rebuilds the image but reuses the "
                + "existing volumes."),
        Correct(question: nodeQuestion, answer: "After a rebuild, the anonymous `node_modules` volume still has "
                + "the packages from the first build."),
        Correct(question: pgQuestion, answer: "A named volume is not a folder in your project; Docker stores it "
                + "under its data root."),
        Correct(question: pgQuestion + "\nThe project is `myapp`.", answer: "Compose prefixes the volume with the "
                + "project name, so `pgdata` becomes `myapp_pgdata`."),
        Correct(question: pgQuestion, answer: "The volume is named `pgdata` in the file but `myapp_pgdata` in "
                + "Docker."),
        Correct(question: pgQuestion, answer: "`pgdata:/var/lib/postgresql/data` stores the database in the "
                + "`pgdata` volume, not on the host."),
        Correct(question: pgQuestion, answer: "`docker compose down --volumes` is the same as `-v`."),
        Correct(question: pgQuestion, answer: "The `-v` flag on `down` removes the volumes declared in the file."),
        Correct(question: pgQuestion, answer: "Removing the containers with `docker compose rm` leaves the named "
                + "volumes alone."),
        Correct(question: "What about tmpfs?", answer: "A `tmpfs` mount starts empty every time the container "
                + "starts."),
        Correct(question: pgQuestion, answer: "Docker copies the image's files into a new named volume."),
        Correct(question: pgQuestion, answer: "Unlike a bind mount, a new volume is filled with the image's "
                + "files."),
        Correct(question: pgQuestion, answer: "Unlike a named volume, a bind mount is not filled with the image's "
                + "files."),
        Correct(question: pgQuestion, answer: "Docker fills an empty volume with the image's content, but a bind "
                + "mount hides it."),
        Correct(question: pgQuestion, answer: "Paths are relative to the compose file, even when you run "
                + "`docker compose` from another folder."),
        Correct(question: pgQuestion, answer: "Compose does not resolve paths from the current directory."),
        Correct(question: pgQuestion, answer: "Relative paths are not relative to the current directory but to "
                + "the compose file."),
        Correct(question: pgQuestion, answer: "With `external: true`, the volume must already exist."),
        Correct(question: pgQuestion, answer: "Rebuilding the image does not update the files in the volume."),
        Correct(question: pgQuestion + "\nMy project is `shop`.", answer: "`docker volume ls` will list it as "
                + "`shop_pgdata`.")
    ]

    /// Correct answers an independent review traced through the 1.0.0 reader; every one got a wrong note there,
    /// because a phrase counted wherever it stood in the clause. Fixed in 1.0.1.
    static let reviewed: [Correct] = [
        Correct(question: pgQuestion, answer: "`docker compose down` removes the database container, but the data "
                + "stays in the volume."),
        Correct(question: pgQuestion, answer: "`docker compose down` removes the containers, so anything written "
                + "outside a volume is lost."),
        Correct(question: nodeQuestion, answer: "After `docker compose up --build`, the container is recreated with "
                + "the same volume."),
        Correct(question: nodeQuestion, answer: "The rebuilt image has the new packages and the anonymous volume "
                + "hides them."),
        Correct(question: externalQuestion, answer: "`external: true` tells compose that another tool creates the "
                + "volume."),
        Correct(question: pgQuestion, answer: "`pgdata:/var/lib/postgresql/data` keeps the files in Docker's storage "
                + "on the host."),
        Correct(question: pgQuestion, answer: "With `--project-directory .`, relative paths resolve from the current "
                + "directory."),
        Correct(question: nodeQuestion, answer: "With a bind mount, the container path is populated with whatever is "
                + "in the host folder."),
        // A second round, written against the 1.0.1 binding before it was tagged.
        Correct(question: pgQuestion, answer: "`docker compose down` stops the containers and removes them; the "
                + "`pgdata` volume is kept."),
        Correct(question: pgQuestion, answer: "`docker compose down` removes everything except the volumes."),
        Correct(question: pgQuestion, answer: "Unlike `docker compose down -v`, plain `docker compose down` keeps the "
                + "volume."),
        Correct(question: pgQuestion, answer: "The data survives `docker compose down`, but not "
                + "`docker compose down -v`."),
        Correct(question: pgQuestion, answer: "`docker compose down` deletes the container's writable layer, not the "
                + "volume."),
        Correct(question: nodeQuestion, answer: "`docker compose up --build` rebuilds the image; the volume keeps its "
                + "contents."),
        Correct(question: externalQuestion, answer: "The external volume is created by Terraform."),
        Correct(question: externalQuestion, answer: "Compose creates the network, and the external volume must "
                + "already exist."),
        Correct(question: nodeQuestion, answer: "A bind mount does not get the image's files."),
        Correct(question: pgQuestion, answer: "Relative paths are resolved from the compose file's directory, which "
                + "is usually the directory you run `docker compose` from."),
        Correct(question: pgQuestion, answer: "Running `docker compose up --force-recreate` gives the container a new "
                + "filesystem, but the volume keeps its data."),
        Correct(question: nodeQuestion, answer: "After a rebuild, the image has the new packages but the volume still "
                + "holds the old ones."),
        Correct(question: pgQuestion, answer: "`docker compose down` removes the containers and the default network."),
        Correct(question: nodeQuestion, answer: "After `docker compose up --build`, the image is updated but the "
                + "`node_modules` volume is not."),
        Correct(question: pgQuestion, answer: "Recreating the container keeps the `pgdata` volume attached."),
        Correct(question: pgQuestion, answer: "`docker compose down` removes the containers and the network, then "
                + "leaves your data alone."),
        Correct(question: pgQuestion, answer: "`docker compose down` removes the containers and the network so the "
                + "data stays.")
    ]

    /// Wrong answers another kit in the series already flags; this kit must leave them alone (one mistake, one note).
    static let ownedElsewhere: [Correct] = [
        // ComposeMergeClaimKit's `pathsRelativeToOverride`.
        Correct(question: "I run `docker compose -f compose.yaml -f deploy/override.yaml up`.", answer: "Paths in "
                + "`deploy/override.yaml` are relative to the override file's directory, so `./logs` means "
                + "`deploy/logs`.")
    ]

    /// Sentences from other domains that use the same words.
    static let otherDomain: [String] = [
        "`npm prune` removes the packages that are not listed in `package.json`.",
        "A `hostPath` volume in Kubernetes mounts a directory from the node.",
        "An EBS volume is deleted when the instance terminates if DeleteOnTermination is set.",
        "Turn the volume down before the call starts.",
        "The volume of the cylinder is relative to its radius squared.",
        "Git paths in `.gitignore` are relative to the directory the file is in.",
        "In a Makefile, relative paths are relative to the directory you run make from.",
        "systemd mounts the filesystem before the service starts.",
        "Trading volume dropped after the announcement, so the data is lost for that day.",
        "Run `npm install` again after you change `package.json`.",
        "The `-v` flag makes `grep` print the lines that do not match.",
        "Vagrant syncs the project folder into the VM at `/vagrant`."
    ]
}
