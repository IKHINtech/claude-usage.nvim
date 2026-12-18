#!/usr/bin/env python3
"""Check the Git index before publishing; not a comprehensive secret scanner."""
import pathlib
import re
import subprocess
import sys

ROOT_FILES = {
    ".gitignore", "README.md", "LICENSE", "CHANGELOG.md", "RELEASE.md",
    "RELEASE_NOTES.md", "CONTRIBUTING.md", "SECURITY.md",
}
DIRS = {".github", "doc", "docs", "examples", "lua", "plugin", "scripts", "tests"}
SUFFIXES = {".lua", ".py", ".sh", ".md", ".txt", ".yml", ".yaml"}
MARKERS = [
    re.compile(rb"gh[pousr]_[A-Za-z0-9]{30,}"),
    re.compile(rb"github_pat_[A-Za-z0-9_]{50,}"),
    re.compile(rb"sk-ant-[A-Za-z0-9_-]{30,}"),
    re.compile(rb"-----BEGIN (?:[A-Z0-9 ]+ )?PRIVATE KEY-----"),
]
REQUIRED = {"README.md","LICENSE","RELEASE.md","RELEASE_NOTES.md",
            ".github/workflows/ci.yml","examples/lazyvim-github.lua","lua/claude-usage/init.lua"}

def git(*args):
    return subprocess.check_output(["git", *args])

def main():
    staged = git("ls-files", "-z").split(b"\0")
    names = {p.decode("utf-8") for p in staged if p}
    errors = []
    for missing in sorted(REQUIRED - names):
        errors.append(f"Missing required indexed file: {missing}")
    for name in sorted(names):
        path = pathlib.PurePosixPath(name)
        preview = (len(path.parts) == 3 and path.parts[:2] == ("docs", "previews")
                   and path.suffix == ".png" and re.fullmatch(r"[a-z0-9_]+\.png", path.name))
        if not (preview or name in ROOT_FILES or (
            len(path.parts) > 1 and path.parts[0] in DIRS and path.suffix in SUFFIXES
            and all(not part.startswith(".") for part in path.parts[1:])
        )):
            errors.append(f"Unexpected indexed path: {name}")
            continue
        # Only regular file entries; reject symlinks/submodules.
        stage = git("ls-files", "--stage", "--", name).split(maxsplit=1)[0]
        if stage not in (b"100644", b"100755"):
            errors.append(f"Non-regular indexed file: {name}")
            continue
        data = git("show", ":" + name)
        if preview:
            # Only bounded PNG documentation assets are exempt from the text-only policy.
            # Header checks are not a general image/secret scanner.
            if (len(data) > 2 * 1024 * 1024 or len(data) < 33
                or data[:16] != b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR"
                or not 1 <= int.from_bytes(data[16:20], "big") <= 4096
                or not 1 <= int.from_bytes(data[20:24], "big") <= 4096):
                errors.append(f"Invalid or oversized preview PNG: {name}")
        elif len(data) > 2 * 1024 * 1024 or b"\0" in data:
            errors.append(f"Unexpected binary/large indexed file: {name}")
        if any(pattern.search(data) for pattern in MARKERS):
            errors.append(f"Possible credential in indexed file: {name}")
    if errors:
        for err in errors:
            print(err, file=sys.stderr)
        return 1
    subprocess.check_call(["git", "diff", "--cached", "--check"])
    print(f"Preflight passed: {len(names)} indexed files. Review git diff --cached manually.")
    return 0

if __name__ == "__main__":
    sys.exit(main())
