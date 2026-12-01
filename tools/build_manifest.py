#!/usr/bin/env python3
"""Writes manifest.json into a data folder: the SHA-256 of every data file. The apps download a file only when
its hash differs from the copy they have. The Pages workflow runs this on the published copy of data/v1.

Run: python3 tools/build_manifest.py data/v1
"""

import datetime
import hashlib
import json
import pathlib
import sys


DATA_VERSION = 2


def main(folder: pathlib.Path) -> None:
    files = {
        path.name: hashlib.sha256(path.read_bytes()).hexdigest()
        for path in sorted(folder.glob("*.json"))
        if path.name != "manifest.json"
    }
    if not files:
        raise SystemExit(f"no data files in {folder}")
    for name in files:
        json.loads((folder / name).read_text(encoding="utf-8"))  # refuse to publish a broken file
    manifest = {
        "version": DATA_VERSION,
        "generated": datetime.datetime.now(datetime.timezone.utc).isoformat(timespec="seconds"),
        "files": files,
    }
    (folder / "manifest.json").write_text(json.dumps(manifest, indent=1) + "\n", encoding="utf-8")
    print(f"{folder / 'manifest.json'}: {len(files)} files")


if __name__ == "__main__":
    main(pathlib.Path(sys.argv[1]))
