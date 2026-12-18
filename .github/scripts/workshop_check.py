import os
import sys
from pathlib import Path

B42_MIN_VERSION = 42000
BLOCKED_EXTENSIONS = (".exe", ".dll", ".bat", ".app", ".dylib", ".sh", ".so", ".zip")
CONTENTS_ALLOWED = {"buildings", "creative", "mods"}


def parse_kv_file(path):
    result = {}
    if not path.is_file():
        return result
    for line in path.read_text(encoding="utf-8-sig", errors="replace").splitlines():
        stripped = line.strip()
        if not stripped or stripped.startswith(("#", "//")) or "=" not in stripped:
            continue
        key, _, value = stripped.partition("=")
        key = key.strip().lower()
        if key == "description":
            continue
        result.setdefault(key, value.strip())
    return result


def version_from_name(name):
    parts = name.split(".")
    try:
        major = int(parts[0])
        minor = int(parts[1]) if len(parts) > 1 else 0
    except ValueError:
        return 0
    return major * 1000 + min(minor, 999)


def check_contents(contents):
    if not contents.is_dir():
        return ["Missing Contents folder: " + str(contents)]

    issues = []
    for entry in sorted(contents.iterdir()):
        if not entry.is_dir():
            issues.append("File not allowed directly in Contents: " + entry.name)
        elif entry.name not in CONTENTS_ALLOWED:
            issues.append("Folder not allowed in Contents: " + entry.name)

    mods_root = contents / "mods"
    if mods_root.is_dir():
        for mod in sorted(mods_root.iterdir()):
            if not mod.is_dir():
                issues.append("File not allowed in Contents/mods: " + mod.name)
                continue
            infos = [sub / "mod.info" for sub in mod.iterdir()
                     if sub.is_dir() and (sub.name == "common" or version_from_name(sub.name) >= B42_MIN_VERSION)
                     and (sub / "mod.info").is_file()]
            if not infos:
                issues.append(mod.name + ": no B42 mod.info (common/ or 42/), B42 won't load it.")
            elif not any(parse_kv_file(i).get("id") for i in infos):
                issues.append(mod.name + ": B42 mod.info has no id= line.")

    for dirpath, _, files in os.walk(contents):
        for name in files:
            if name.lower().endswith(BLOCKED_EXTENSIONS) and not name.lower().endswith("pyramid.zip"):
                issues.append("Blocked file type: " + os.path.relpath(os.path.join(dirpath, name), contents))
    return issues


def main():
    workshop_dir = Path(os.environ.get("WORKSHOP_DIR", ".")).resolve()
    kv = parse_kv_file(workshop_dir / "workshop.txt")
    item_id = kv.get("id", "")
    if not item_id.isdigit():
        sys.exit("workshop.txt has no numeric id= Workshop ID.")

    issues = check_contents(workshop_dir / "Contents")
    if issues:
        print("Pre-upload checks failed:")
        for issue in issues:
            print("  - " + issue)
        sys.exit(1)

    output = os.environ.get("GITHUB_OUTPUT")
    if output:
        with open(output, "a", encoding="utf-8") as f:
            f.write("id=%s\n" % item_id)
    print("Workshop ID: " + item_id)


if __name__ == "__main__":
    main()
