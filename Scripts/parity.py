#!/usr/bin/env python3
"""Runs compose files through `docker compose config --format json` (Docker Compose 2.32.4) and writes
Tests/ComposeVolumeClaimKitTests/ParityFixture.swift: whether compose refuses each file, each service's mounts
(type, source, target, read-only, nocopy) and the name Docker gives each declared volume.
Usage: python3 -I Scripts/parity.py  (needs docker; about 2 s per case)."""
import json, os, random, subprocess, sys, tempfile

HOME = os.environ["HOME"]
ENV = {"PATH": os.environ["PATH"], "HOME": HOME}

HAND = [
    "services:\n  app:\n    image: nginx\n    volumes:\n      - data:/x\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - data/sub:/x\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - ./data:/x\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - ~/d:/x\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - /abs:/x:ro\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - ./d:x\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - ./a:/x\n      - ./b:/x\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - ./d:/x:rx\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - data:/x\nvolumes:\n  data:\n    external: true\n    driver: local\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - data:/x\nvolumes:\n  data:\n    external: true\n    driver_opts:\n      type: none\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - type: bind\n        source: ./d\n        target: /x\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - data:/x\nvolumes:\n  data:\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - data:/x\nvolumes:\n  data:\n    name: shared\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - data:/x\nvolumes:\n  data:\n    external: true\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - /app/node_modules\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - data:/x:nocopy\nvolumes:\n  data:\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - .:/app\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - ../shared:/x\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - data\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - type: volume\n        source: data\n        target: /x\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - type: volume\n        target: /x\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - data:/x\nvolumes:\n  data:\n    external: true\n    name: pgdata\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - ./d:/x:rw,ro\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - ./d:/x:z\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - my-data:/x\nvolumes:\n  my-data:\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - ./d:/x:nocopy\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - ./a:/x:ro:z\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - Data:/x\nvolumes:\n  Data:\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - data:/x\nvolumes:\n  data:\n    name: ${VOL:-fallback}\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - /cache:ro\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - ${DIR:-./data}:/x\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - ${UNSET_DIR}:/x\n",
    "name: My Proj\nservices:\n  app:\n    image: nginx\n    volumes:\n      - data:/x\nvolumes:\n  data:\n",
    "name: shop\nservices:\n  app:\n    image: nginx\n    volumes:\n      - data:/x\nvolumes:\n  data:\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - type: bind\n        source: ./d\n        target: /x\n        read_only: true\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - type: volume\n        source: data\n        target: /x\n        volume:\n          nocopy: true\nvolumes:\n  data:\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - type: tmpfs\n        target: /run\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - type: volume\n        source: data\n        target: rel\nvolumes:\n  data:\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - \"./quoted:/x:ro\"\n",
    "services:\n  a:\n    image: nginx\n    volumes:\n      - data:/x\n  b:\n    image: nginx\n    volumes:\n      - data:/y:ro\nvolumes:\n  data:\n",
    "services:\n  app:\n    image: nginx\nvolumes:\n  data:\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - ./a:/x\n      - data:/x\nvolumes:\n  data:\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - :/x\n",
    "services:\n  app:\n    image: nginx\n    volumes:\n      - ./d:/x:\n",
]

SOURCES = ["data", "cache", "./data", "./conf.d", "/srv/app", "~/files", "../shared", ".", "logs", "undeclared"]
TARGETS = ["/x", "/var/lib/data", "/app", "rel", "/x"]
MODES = ["", "", "", ":ro", ":rw", ":z", ":nocopy", ":ro,z", ":foo", ":cached", ":readonly"]


def generated(seed, count):
    rng = random.Random(seed)
    cases = []
    for _ in range(count):
        declared = {"data", "cache", "logs"}
        lines = ["services:"]
        for service in rng.sample(["app", "db", "web"], rng.randint(1, 2)):
            lines += ["  %s:" % service, "    image: nginx", "    volumes:"]
            for _ in range(rng.randint(1, 3)):
                if rng.random() < 0.15:
                    lines.append("      - %s" % rng.choice(["/anon", "/app/node_modules", "anon"]))
                else:
                    lines.append("      - %s:%s%s" % (rng.choice(SOURCES), rng.choice(TARGETS), rng.choice(MODES)))
        lines.append("volumes:")
        for key in sorted(declared):
            lines.append("  %s:" % key)
            roll = rng.random()
            if roll < 0.2:
                lines.append("    name: n-%s" % key)
            elif roll < 0.35:
                lines.append("    external: true")
        cases.append("\n".join(lines) + "\n")
    return cases


def relative(source, project):
    if source.startswith(project):
        rest = source[len(project):]
        return "." + rest if rest else "."
    parent = os.path.dirname(project)
    if source.startswith(parent + "/"):
        return ".." + source[len(parent):]
    if source.startswith(HOME):
        return "~" + source[len(HOME):]
    return source


def run(text, base, index):
    project = os.path.join(base, str(index), "proj")
    os.makedirs(project)
    with open(os.path.join(project, "compose.yaml"), "w") as handle:
        handle.write(text)
    done = subprocess.run(["docker", "compose", "config", "--format", "json"], cwd=project, env=ENV,
                          capture_output=True, text=True)
    if done.returncode != 0:
        return {"refused": True}
    model = json.loads(done.stdout)
    services = []
    for name, service in sorted(model.get("services", {}).items()):
        mounts = []
        for volume in service.get("volumes", []):
            source = volume.get("source")
            if volume["type"] == "bind":
                source = relative(source, os.path.realpath(project) if not source.startswith(project) else project)
            mounts.append([volume["type"], source or "", volume["target"], bool(volume.get("read_only")),
                           bool(volume.get("volume", {}).get("nocopy"))])
        services.append([name, mounts])
    names = sorted([key, value["name"]] for key, value in (model.get("volumes") or {}).items())
    return {"refused": False, "project": model["name"], "services": services, "names": names}


def swift(text):
    return json.dumps(text)


def main():
    base = tempfile.mkdtemp(prefix="volume-parity-", dir="/tmp")
    cases = HAND + generated(1126, 100)
    rows = []
    for index, text in enumerate(cases):
        result = run(text, base, index)
        rows.append((text, result))
        print(index, "refused" if result["refused"] else "ok", file=sys.stderr)
    out = ["// Generated by Scripts/parity.py from `docker compose config --format json` (Docker Compose 2.32.4).",
           "// Each case ran in a folder named `proj`. Do not edit by hand.", "", "enum ParityFixture {",
           "    struct Row {", "        let yaml: String", "        let refused: Bool",
           "        /// Service, then each mount as type, source, target, read-only, nocopy.",
           "        let services: [(String, [(String, String, String, Bool, Bool)])]",
           "        let names: [(String, String)]", "    }", "", "    static let rows: [Row] = ["]
    for text, result in rows:
        if result["refused"]:
            out.append("        Row(yaml: %s, refused: true, services: [], names: [])," % swift(text))
            continue
        services = ", ".join("(%s, [%s])" % (swift(name), ", ".join(
            "(%s, %s, %s, %s, %s)" % (swift(m[0]), swift(m[1]), swift(m[2]), str(m[3]).lower(), str(m[4]).lower())
            for m in mounts)) for name, mounts in result["services"])
        names = ", ".join("(%s, %s)" % (swift(k), swift(v)) for k, v in result["names"])
        out.append("        Row(yaml: %s, refused: false, services: [%s], names: [%s])," % (swift(text), services, names))
    out[-1] = out[-1].rstrip(",")
    out += ["    ]", "}", ""]
    path = os.path.join(os.path.dirname(__file__), "..", "Tests", "ComposeVolumeClaimKitTests", "ParityFixture.swift")
    with open(path, "w") as handle:
        handle.write("\n".join(out))
    print("cases", len(rows), "refused", sum(1 for _, r in rows if r["refused"]), file=sys.stderr)


if __name__ == "__main__":
    main()
