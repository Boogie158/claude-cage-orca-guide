"""Called in Cage with mode and templates supplied by setup.ps1."""
import json
import os
from pathlib import Path
import subprocess
import tempfile

root = Path.home() / ".claude"


legacy = "-".join(("orca", "dispatch"))
marker = "<!-- orca-guide-v3 -->"


def merge_guide(old, template):
    header, body = template.split("\n---\n", 1)
    prefix = "派单、预览验收、文件审阅和工作区查询前，先读 "
    old = old.replace(prefix + "`~/.claude/skills/" + legacy, "派单前，先读 `~/.claude/skills/orchestration")
    old = old.replace(legacy, "orchestration")
    if not old.startswith("---\n"):
        old = header + "\n---\n\n" + old
    if marker in old:
        return old
    if "<!-- orca-guide-v2 -->" in old:
        routes = "\n".join(line for line in body.splitlines() if line.startswith("- 操作") or line.startswith("- 只有"))
        return old.replace("<!-- orca-guide-v2 -->", marker, 1).replace("## Orca 操作\n", "## Orca 操作\n\n" + routes + "\n", 1)
    return old.rstrip("\n") + "\n\n" + marker + body.split(marker, 1)[1]


def valid_skill(name, text):
    header, sep, body = text.partition("\n---\n")
    return (header.startswith("---\n") and sep and body.strip()
            and "name: " + name in header.splitlines()
            and any(line.startswith("description:") and line[12:].strip()
                    for line in header.splitlines()))


def write_file(path, data):
    path.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as out:
        tmp = Path(out.name)
    try:
        tmp.write_bytes(data)
        tmp.replace(path)
    finally:
        tmp.unlink(missing_ok=True)


def install():
    directory = root / "skills"
    previous = directory / legacy
    for path in [root, directory, previous, *(directory / name for name in skills)]:
        if path.is_symlink():
            raise ValueError("linked directory")
    if previous.exists():
        for item in previous.iterdir():
            if item.name != "SKILL.md" or item.is_symlink() or not item.is_file():
                raise ValueError("unexpected legacy contents")

    pending = {}
    for relative, text in templates.items():
        path = root / relative
        if path.is_symlink():
            raise ValueError("linked template")
        text = text.replace("\r\n", "\n").replace("\r", "\n")
        if path.exists():
            if relative == "settings.json":
                continue
            old = path.read_text(encoding="utf-8-sig")
            text = merge_guide(old, text) if relative == "CLAUDE.md" else old
            if path.read_bytes() == text.encode("utf-8"):
                continue
        pending[path] = text.encode("utf-8")

    for name in skills:
        path = directory / name / "SKILL.md"
        data = pending[path] if path in pending else path.read_bytes()
        if not valid_skill(name, data.decode("utf-8")):
            raise ValueError("invalid skill: " + name)
    for path, data in pending.items():
        write_file(path, data)
    if previous.exists():
        (previous / "SKILL.md").unlink(missing_ok=True)
        previous.rmdir()
    print("KIT_INSTALLED")


def check():
    directory = root / "skills"
    for name in skills:
        path = directory / name / "SKILL.md"
        if directory.is_symlink() or path.parent.is_symlink() or path.is_symlink() or not path.is_file():
            continue
        try:
            data = path.read_bytes()
            if b"\r" not in data and valid_skill(name, data.decode("utf-8")):
                print("KIT_SKILL_" + name)
        except (OSError, UnicodeError):
            pass
    if not os.path.lexists(directory / legacy):
        print("KIT_MIGRATED")
    try:
        lang = json.loads((root / "settings.json").read_text(encoding="utf-8-sig")).get("language", "")
        if lang.lower() in {"chinese", "chinese (simplified)", "simplified chinese", "简体中文", "zh-cn", "zh"}:
            print("KIT_CHINESE")
    except (OSError, ValueError, AttributeError):
        pass
    if os.getenv("LANG") == "en_US.UTF-8" and os.getenv("TZ") == "America/Los_Angeles":
        print("KIT_LOCALE")
    try:
        res = subprocess.run(
            ["curl", "-q", "-sI", "--max-time", "8", "https://www.anthropic.com/"],
            stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=10,
        )
        if res.returncode == 0:
            print("KIT_HTTPS")
    except (OSError, subprocess.TimeoutExpired):
        pass


if mode == "install":
    install()
elif mode == "check":
    check()
