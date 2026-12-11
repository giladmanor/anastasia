#!/usr/bin/env python3
"""Check that each asset file has an entry in a LICENSES.md file.

The script looks at each file under the asset folders (themes/ and assets/).
For each file, it finds the nearest LICENSES.md file in the same folder or in
a parent folder, up to the asset folder. The check passes if that LICENSES.md
contains the path of the file (relative to the LICENSES.md folder) or the file
name. The script exits with code 1 if one or more files have no entry.

Usage: python3 tools/check_asset_licenses.py [repo_root]
"""

import os
import sys

# The folders that contain assets. The script skips a folder that does not exist.
ASSET_DIRS = ("themes", "assets")

# These files are not assets. They describe the assets.
SKIP_NAMES = {"LICENSES.md", "style.md", "theme.json", "README.md", ".gitkeep", ".DS_Store"}


def find_licenses(file_dir, stop_dir):
    """Return the path of the nearest LICENSES.md, or None."""
    current = file_dir
    while True:
        candidate = os.path.join(current, "LICENSES.md")
        if os.path.isfile(candidate):
            return candidate
        if os.path.samefile(current, stop_dir):
            return None
        parent = os.path.dirname(current)
        if parent == current:
            return None
        current = parent


def main():
    root = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.getcwd())
    missing = []
    checked = 0
    cache = {}

    for asset_dir in ASSET_DIRS:
        top = os.path.join(root, asset_dir)
        if not os.path.isdir(top):
            continue
        for dirpath, _dirnames, filenames in os.walk(top):
            for name in sorted(filenames):
                if name in SKIP_NAMES:
                    continue
                path = os.path.join(dirpath, name)
                checked += 1
                licenses = find_licenses(dirpath, top)
                if licenses is None:
                    missing.append((path, "no LICENSES.md"))
                    continue
                if licenses not in cache:
                    with open(licenses, encoding="utf-8") as handle:
                        cache[licenses] = handle.read()
                text = cache[licenses]
                rel = os.path.relpath(path, os.path.dirname(licenses)).replace(os.sep, "/")
                if rel not in text and name not in text:
                    missing.append((path, "no entry in " + os.path.relpath(licenses, root)))

    for path, reason in missing:
        print("MISSING: %s (%s)" % (os.path.relpath(path, root), reason))
    print("Checked %d asset files. %d without a license entry." % (checked, len(missing)))
    return 1 if missing else 0


if __name__ == "__main__":
    sys.exit(main())
