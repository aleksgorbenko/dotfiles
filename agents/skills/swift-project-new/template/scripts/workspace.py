#!/usr/bin/env python3
import argparse
import subprocess
import sys
from pathlib import Path

APP = "__APP__"
WORKSPACE = Path(f"{APP}.xcworkspace/contents.xcworkspacedata")
SKIPPED = {".git", ".DS_Store", "Packages", "build.noindex", f"{APP}.xcodeproj", f"{APP}.xcworkspace", APP, f"{APP}Tests", f"{APP}UITests",
           f"{APP}DirectUITests", f"{APP}CLITool", "UITestSupport"}


def ignored(names):
    if not Path(".git").exists() or not names:
        return set()
    result = subprocess.run(["git", "check-ignore", *names], capture_output=True, text=True)
    return set(result.stdout.split())


def locations():
    packages = sorted((path.parent.as_posix() for path in Path("Packages").glob("*/Package.swift")), key=str.lower)
    names = [path.name for path in Path(".").iterdir() if path.name not in SKIPPED]
    skipped = ignored(names)
    others = sorted((name for name in names if name not in skipped), key=str.lower)
    return [f"{APP}.xcodeproj", *packages, *others]


def render():
    lines = ['<?xml version="1.0" encoding="UTF-8"?>', "<Workspace", '   version = "1.0">']
    for location in locations():
        lines += ["   <FileRef", f'      location = "group:{location}">', "   </FileRef>"]
    lines.append("</Workspace>")
    return "\n".join(lines) + "\n"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("command", choices=["write", "check"])
    arguments = parser.parse_args()
    expected = render()
    if arguments.command == "write":
        WORKSPACE.parent.mkdir(exist_ok=True)
        WORKSPACE.write_text(expected)
        return 0
    if not WORKSPACE.exists() or WORKSPACE.read_text() != expected:
        print(f"{WORKSPACE} is out of date: run make generate-project", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
