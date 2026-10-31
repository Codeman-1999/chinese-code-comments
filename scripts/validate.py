#!/usr/bin/env python3
"""检查一个技能目录能否被 Claude Code / dsh / dst / Codex CLI / opencode 直接安装。

只做静态检查：读 SKILL.md，核对这几家共同的格式约定（Agent Skills 标准）。
各家真正加载时还会有自己的目录和开关要求，那些写在 ../README.md 里。

用法:
    python3 scripts/validate.py <技能目录> [--json]

退出码: 0 通过，1 有错误。
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

NAME_RE = re.compile(r"^[a-z0-9]+(?:-[a-z0-9]+)*$")

HOSTS = {
    "claude": "Claude Code",
    "dsh": "dsh",
    "dst": "dst",
    "codex": "Codex CLI",
    "opencode": "opencode",
}

NOTES = {
    "codex": "需要 [features] skills = true（或 codex --enable skills），装完要重启；不认软链接目录",
    "opencode": "也会自动扫描 ~/.claude/skills 与 ~/.agents/skills",
    "dsh": "项目级 .dsh/skills 优先于 .agents/skills",
    "dst": "复用 dsh 的技能目录，可用 dst skills list --json 验证",
    "claude": "直接加载，/clear 后刷新",
}


def parse_frontmatter(raw: str) -> tuple[dict[str, str], str, list[str]]:
    """解析最简单的 key: value frontmatter，够用即可，不引入 YAML 依赖。"""
    errors: list[str] = []
    if not raw.startswith("---\n"):
        return {}, "", ["SKILL.md 第一行必须是 '---'"]
    end = raw.find("\n---", 4)
    if end == -1:
        return {}, "", ["frontmatter 缺少闭合的 '---'"]
    block = raw[4:end]
    body = raw[end + 4 :]

    meta: dict[str, str] = {}
    for line in block.splitlines():
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        if line[0] in " \t":
            errors.append(f"frontmatter 只支持单层 key: value，这行是缩进内容: {line.strip()[:40]}")
            continue
        if ":" not in line:
            errors.append(f"frontmatter 这行不是 key: value: {line.strip()[:40]}")
            continue
        key, value = line.split(":", 1)
        value = value.strip()
        if len(value) >= 2 and value[0] == value[-1] and value[0] in "\"'":
            value = value[1:-1]
        meta[key.strip()] = value
    return meta, body, errors


def validate(skill_dir: Path) -> dict:
    errors: list[str] = []
    warnings: list[str] = []

    skill_md = skill_dir / "SKILL.md"
    if not skill_md.is_file():
        return {
            "ok": False,
            "skill": skill_dir.name,
            "errors": [f"找不到 {skill_md}"],
            "warnings": [],
            "hosts": [],
            "notes": [],
        }

    data = skill_md.read_bytes()
    if data.startswith(b"\xef\xbb\xbf"):
        errors.append("文件带 BOM，多数宿主解析 frontmatter 会失败")
    if b"\r\n" in data:
        warnings.append("检测到 CRLF 换行，统一成 LF 更稳")
    try:
        raw = data.decode("utf-8")
    except UnicodeDecodeError as exc:
        return {
            "ok": False,
            "skill": skill_dir.name,
            "errors": [f"不是合法 UTF-8: {exc}"],
            "warnings": warnings,
            "hosts": [],
            "notes": [],
        }

    meta, body, fm_errors = parse_frontmatter(raw)
    errors.extend(fm_errors)

    if "\t" in raw.split("\n---", 1)[0]:
        errors.append("frontmatter 里有制表符，YAML 只认空格")

    name = meta.get("name", "")
    if not name:
        errors.append("frontmatter 缺少 name")
    else:
        if not NAME_RE.match(name):
            errors.append(f"name '{name}' 必须是小写 kebab-case（[a-z0-9] 加单个连字符）")
        if len(name) > 64:
            errors.append(f"name 太长（{len(name)} > 64）")
        if name != skill_dir.name:
            errors.append(f"name '{name}' 与目录名 '{skill_dir.name}' 不一致，opencode 会拒绝加载")

    description = meta.get("description", "")
    if not description:
        errors.append("frontmatter 缺少 description")
    else:
        if len(description) > 1024:
            errors.append(f"description 太长（{len(description)} > 1024）")
        if "<" in description or ">" in description:
            errors.append("description 不能包含尖括号 < >")

    if not body.strip():
        errors.append("正文为空，技能加载后没有任何指令")

    return {
        "ok": not errors,
        "skill": name or skill_dir.name,
        "name": name,
        "description_length": len(description),
        "body_lines": len([ln for ln in body.splitlines() if ln.strip()]),
        "errors": errors,
        "warnings": warnings,
        "hosts": list(HOSTS.values()),
        "notes": [NOTES[h] for h in HOSTS],
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="检查技能的跨工具可移植性")
    parser.add_argument("skill_dir", nargs="?", default=".", help="技能目录，默认当前目录")
    parser.add_argument("--json", action="store_true", help="输出 JSON")
    args = parser.parse_args()

    result = validate(Path(args.skill_dir).resolve())

    if args.json:
        print(json.dumps(result, ensure_ascii=False, indent=2))
        return 0 if result["ok"] else 1

    name = result.get("skill", "?")
    if not result["ok"]:
        print(f"✗ {name}")
        for err in result["errors"]:
            print(f"  ✗ {err}")
        for warn in result["warnings"]:
            print(f"  ! {warn}")
        return 1

    print(f"✓ {name}")
    print(f"  name 与目录名一致，description {result['description_length']} 字，正文 {result['body_lines']} 行")
    print(f"  可安装到: {' / '.join(result['hosts'])}")
    for note in result["notes"]:
        print(f"  · {note}")
    for warn in result["warnings"]:
        print(f"  ! {warn}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
