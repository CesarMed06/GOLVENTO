from __future__ import annotations

import subprocess
import sys
from datetime import datetime
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_OUTPUT = ROOT.parent / "GOLVENTO_REPOMIX.md"
SKIP_DIRS = {".git", ".godot", ".freebuff", ".cloud-attachments", "ai_notes", "notes_private", "build", "builds", "export"}
SKIP_FILES = {".DS_Store", "Thumbs.db", "desktop.ini", "GOLVENTO_BRAIN.md"}
SKIP_SUFFIXES = {".import", ".uid", ".png", ".jpg", ".jpeg", ".webp", ".wav", ".ogg", ".mp3", ".ttf", ".otf", ".exe", ".pck", ".zip", ".log"}
LANGUAGES = {
    ".gd": "gdscript",
    ".py": "python",
    ".md": "markdown",
    ".json": "json",
    ".godot": "ini",
    ".tscn": "ini",
    ".cfg": "ini",
    ".txt": "text",
    ".yml": "yaml",
    ".yaml": "yaml",
}


def git_value(*args: str) -> str:
    try:
        return subprocess.check_output(["git", *args], cwd=ROOT, text=True, stderr=subprocess.DEVNULL).strip()
    except Exception:
        return ""


def collect_files() -> tuple[list[Path], list[Path]]:
    text_files: list[Path] = []
    binary_files: list[Path] = []
    for path in sorted(ROOT.rglob("*")):
        if not path.is_file():
            continue
        relative = path.relative_to(ROOT)
        if any(part in SKIP_DIRS for part in relative.parts):
            continue
        if path.name in SKIP_FILES or path.name.endswith(".import"):
            continue
        if path.suffix.lower() in SKIP_SUFFIXES:
            if path.suffix.lower() not in {".ttf", ".otf"}:
                binary_files.append(path)
            continue
        text_files.append(path)
    return text_files, binary_files


def build_tree() -> str:
    lines: list[str] = []
    for path in sorted(ROOT.rglob("*")):
        relative = path.relative_to(ROOT)
        if any(part in SKIP_DIRS for part in relative.parts):
            continue
        if path.name in SKIP_FILES or path.name.endswith(".import"):
            continue
        depth = len(relative.parts) - 1
        prefix = "  " * depth
        if path.is_dir():
            lines.append(f"{prefix}{relative.name}/")
        else:
            size = path.stat().st_size
            lines.append(f"{prefix}{relative.name} ({size} bytes)")
    return "\n".join(lines)


def language_for(path: Path) -> str:
    if path.name == ".gitignore":
        return "gitignore"
    return LANGUAGES.get(path.suffix.lower(), "text")


def render() -> str:
    text_files, binary_files = collect_files()
    commit = git_value("rev-parse", "--short", "HEAD")
    branch = git_value("rev-parse", "--abbrev-ref", "HEAD")
    generated = datetime.now().strftime("%Y-%m-%d %H:%M")
    total_lines = 0
    sections: list[str] = []
    for path in text_files:
        relative = path.relative_to(ROOT).as_posix()
        content = path.read_text(encoding="utf-8", errors="replace")
        total_lines += content.count("\n") + 1
        sections.append(f"## {relative}\n\n```{language_for(path)}\n{content.rstrip()}\n```\n")
    header: list[str] = []
    header.append("# GOLVENTO - Full project snapshot\n")
    header.append("Single-file export of the repository for external review. Binary assets are listed by name only. Private notes are excluded.\n")
    header.append(f"- Generated: {generated}")
    header.append(f"- Branch: {branch} at commit {commit}")
    header.append(f"- Text files: {len(text_files)}")
    header.append(f"- Text lines: {total_lines}")
    header.append(f"- Binary and asset files: {len(binary_files)}\n")
    header.append("## Repository tree\n")
    header.append("```\n" + build_tree() + "\n```\n")
    header.append("## Contents\n")
    for path in text_files:
        header.append(f"- {path.relative_to(ROOT).as_posix()}")
    header.append("")
    return "\n".join(header) + "\n" + "\n".join(sections)


def main() -> None:
    output = DEFAULT_OUTPUT
    if len(sys.argv) > 1:
        output = Path(sys.argv[1]).resolve()
    text = render()
    output.write_text(text, encoding="utf-8")
    print(f"snapshot written to {output} ({len(text)} chars)")


if __name__ == "__main__":
    main()
