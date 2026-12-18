import os
import sys
from pathlib import Path

from workshop_check import check_contents, parse_kv_file

PZ_APP_ID = 108600
UNLISTED = 3
BETA_SUFFIX = " [BETA]"


def vdf_escape(text):
    return text.replace("\\", "\\\\").replace('"', '\\"')


def main():
    workshop_dir = Path(os.environ.get("WORKSHOP_DIR", ".")).resolve()
    out_path = Path(os.environ.get("VDF_OUT", "workshop_beta.vdf")).resolve()
    note = os.environ.get("CHANGE_NOTE", "").strip()

    kv = parse_kv_file(workshop_dir / "workshop.txt")
    beta_id = kv.get("beta", "")
    if not beta_id.isdigit():
        sys.exit("workshop.txt has no numeric beta= Workshop ID.")

    title = kv.get("title", "").strip() or workshop_dir.name
    if not title.endswith(BETA_SUFFIX):
        title += BETA_SUFFIX

    contents = workshop_dir / "Contents"
    issues = check_contents(contents)
    if issues:
        print("Pre-upload checks failed:")
        for issue in issues:
            print("  - " + issue)
        sys.exit(1)

    lines = [
        '"workshopitem"',
        "{",
        '\t"appid" "%d"' % PZ_APP_ID,
        '\t"publishedfileid" "%s"' % beta_id,
        '\t"contentfolder" "%s"' % vdf_escape(str(contents)),
        '\t"visibility" "%d"' % UNLISTED,
        '\t"title" "%s"' % vdf_escape(title),
    ]
    if note:
        lines.append('\t"changenote" "%s"' % vdf_escape(note))
    lines.append("}")
    out_path.write_text("\n".join(lines) + "\n", encoding="utf-8")

    print("Workshop ID: " + beta_id)
    print("Title: " + title)
    print("Visibility: unlisted")
    print("Contents: " + str(contents))


if __name__ == "__main__":
    main()
