#!/bin/sh
# 把本技能装到 Claude Code / dsh / dst / Codex CLI / opencode。
# 五个宿主都读同一份 SKILL.md（Agent Skills 标准），差别只在目录位置和开关。
# 默认只复制、不软链：Codex 明确忽略软链接目录，复制是唯一全家通吃的做法。

set -eu

SKILL_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
SKILL_NAME=chinese-code-comments

TOOLS=""
SCOPE=user
MODE=copy
DRY_RUN=0
FORCE=0
DEST_OVERRIDE=""

usage() {
	cat <<'EOF'
用法: ./install.sh [选项]

  --tool, -t <name>   目标工具，可重复：claude dsh dst codex opencode all（默认 all）
  --scope, -s <s>     user（默认）或 project
  --mode, -m <m>      copy（默认）或 link；link 更快，但 Codex 不认软链接
  --dest <dir>        只装到这一个目录（覆盖上面的路径推导）
  --dry-run, -n       只打印将要发生的动作，不落盘
  --force, -f         目标已存在时先备份再覆盖
  --list, -l          打印各工具的安装位置对照表
  --help, -h          显示本帮助

示例:
  ./install.sh -n                      # 先看看会装到哪
  ./install.sh -t claude -t codex      # 只装 Claude Code 和 Codex
  ./install.sh -s project              # 装到当前仓库，随代码一起提交
EOF
}

list_targets() {
	cat <<'EOF'
工具          用户级目录                              项目级目录               备注
claude        ~/.claude/skills/<name>/                .claude/skills/<name>/   直接加载，/clear 后刷新
dsh           ~/.dsh/skills/<name>/                   .dsh/skills/<name>/      也识别 ~/.agents/skills
dst           同 dsh                                  同 dsh                   dst 复用 dsh 的技能目录
codex         $CODEX_HOME/skills/<name>/（默认 ~/.codex）  .codex/skills/<name>/   需 [features] skills = true 并重启
opencode      ~/.config/opencode/skills/<name>/        .opencode/skills/<name>/ 也识别 ~/.claude 与 ~/.agents
EOF
}

die() { printf '错误: %s\n' "$*" >&2; exit 1; }

# 目录推导：tool + scope -> 技能根目录
root_for() {
	case "$1:$2" in
	claude:user) printf '%s\n' "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/skills" ;;
	claude:project) printf '%s\n' "$PWD/.claude/skills" ;;
	dsh:user) printf '%s\n' "${DSH_HOME:-$HOME/.dsh}/skills" ;;
	dsh:project) printf '%s\n' "$PWD/.dsh/skills" ;;
	dst:user) printf '%s\n' "${DSH_HOME:-$HOME/.dsh}/skills" ;;
	dst:project) printf '%s\n' "$PWD/.dsh/skills" ;;
	codex:user) printf '%s\n' "${CODEX_HOME:-$HOME/.codex}/skills" ;;
	codex:project) printf '%s\n' "$PWD/.codex/skills" ;;
	opencode:user) printf '%s\n' "${XDG_CONFIG_HOME:-$HOME/.config}/opencode/skills" ;;
	opencode:project) printf '%s\n' "$PWD/.opencode/skills" ;;
	*) die "未知目标: $1" ;;
	esac
}

# 装之前先自检，避免把坏文件散播到五个地方
preflight() {
	[ -f "$SKILL_DIR/SKILL.md" ] || die "找不到 $SKILL_DIR/SKILL.md"
	if command -v python3 >/dev/null 2>&1 && [ -f "$SKILL_DIR/scripts/validate.py" ]; then
		python3 "$SKILL_DIR/scripts/validate.py" "$SKILL_DIR" >/dev/null || {
			printf '错误: SKILL.md 未通过可移植性校验，先运行\n  python3 %s/scripts/validate.py %s\n' "$SKILL_DIR" "$SKILL_DIR" >&2
			exit 1
		}
	fi
}

copy_payload() {
	dest=$1
	mkdir -p "$dest"
	cp "$SKILL_DIR/SKILL.md" "$dest/SKILL.md"
	for d in references scripts assets; do
		if [ -d "$SKILL_DIR/$d" ]; then
			cp -R "$SKILL_DIR/$d" "$dest/$d"
		fi
	done
}

install_one() {
	tool=$1
	root=$(root_for "$tool" "$SCOPE")
	dest="$root/$SKILL_NAME"

	# dst 与 dsh 共用目录，别装两遍
	case " $SEEN_DIRS " in
	*" $dest "*) printf '  %-9s -> %s（与前面共用，跳过）\n' "$tool" "$dest"; return 0 ;;
	esac

	printf '  %-9s -> %s\n' "$tool" "$dest"

	if [ "$DRY_RUN" -eq 1 ]; then
		return 0
	fi

	if [ -e "$dest" ] || [ -L "$dest" ]; then
		if [ "$FORCE" -eq 1 ]; then
			backup="$dest.bak.$(date +%Y%m%d%H%M%S)"
			mv "$dest" "$backup"
			printf '            已存在，备份到 %s\n' "$backup"
		else
			printf '            已存在，跳过（加 --force 覆盖）\n'
			return 0
		fi
	fi

	mkdir -p "$root"
	if [ "$MODE" = "link" ] && [ "$tool" = "codex" ]; then
		printf '            Codex 会忽略软链接目录，这里改用复制\n'
		copy_payload "$dest"
	elif [ "$MODE" = "link" ]; then
		ln -s "$SKILL_DIR" "$dest"
	else
		copy_payload "$dest"
	fi
}

# ---- 解析参数 ----
while [ $# -gt 0 ]; do
	case "$1" in
	--tool | -t) TOOLS="$TOOLS ${2:-}"; shift 2 ;;
	--tool=*) TOOLS="$TOOLS ${1#*=}"; shift ;;
	--scope | -s) SCOPE=${2:-}; shift 2 ;;
	--scope=*) SCOPE=${1#*=}; shift ;;
	--mode | -m) MODE=${2:-}; shift 2 ;;
	--mode=*) MODE=${1#*=}; shift ;;
	--dest) DEST_OVERRIDE=${2:-}; shift 2 ;;
	--dest=*) DEST_OVERRIDE=${1#*=}; shift ;;
	--dry-run | -n) DRY_RUN=1; shift ;;
	--force | -f) FORCE=1; shift ;;
	--list | -l) list_targets; exit 0 ;;
	--help | -h) usage; exit 0 ;;
	*) usage >&2; die "未知参数: $1" ;;
	esac
done

case "$SCOPE" in user | project) ;; *) die "--scope 只能是 user 或 project" ;; esac
case "$MODE" in copy | link) ;; *) die "--mode 只能是 copy 或 link" ;; esac

[ -n "$TOOLS" ] || TOOLS="all"

if [ -n "$DEST_OVERRIDE" ]; then
	preflight
	printf '安装目标: %s\n' "$DEST_OVERRIDE/$SKILL_NAME"
	if [ "$DRY_RUN" -eq 0 ]; then
		dest="$DEST_OVERRIDE/$SKILL_NAME"
		if [ -e "$dest" ] || [ -L "$dest" ]; then
			if [ "$FORCE" -eq 1 ]; then
				backup="$dest.bak.$(date +%Y%m%d%H%M%S)"
				mv "$dest" "$backup"
				printf '已存在，备份到 %s\n' "$backup"
			else
				die "目标已存在，加 --force 覆盖"
			fi
		fi
		copy_payload "$dest"
	fi
	printf '完成。\n'
	exit 0
fi

# all 展开，去重保序
EXPANDED=""
for t in $TOOLS; do
	if [ "$t" = "all" ]; then
		for x in claude dsh dst codex opencode; do
			case " $EXPANDED " in *" $x "*) ;; *) EXPANDED="$EXPANDED $x" ;; esac
		done
	else
		case "$t" in claude | dsh | dst | codex | opencode) ;; *) die "未知工具: $t（可选 claude dsh dst codex opencode all）" ;; esac
		case " $EXPANDED " in *" $t "*) ;; *) EXPANDED="$EXPANDED $t" ;; esac
	fi
done

preflight

if [ "$DRY_RUN" -eq 1 ]; then
	printf '[dry-run] 目标名称: %s，范围: %s，方式: %s\n' "$SKILL_NAME" "$SCOPE" "$MODE"
else
	printf '安装 %s（范围: %s，方式: %s）\n' "$SKILL_NAME" "$SCOPE" "$MODE"
fi

SEEN_DIRS=""
for t in $EXPANDED; do
	install_one "$t"
	SEEN_DIRS="$SEEN_DIRS $(root_for "$t" "$SCOPE")/$SKILL_NAME"
done

if [ "$DRY_RUN" -eq 0 ]; then
	printf '\n验证:\n'
	printf '  Claude Code  /skills 或直接说“用 chinese-code-comments 给这段代码加注释”\n'
	printf '  dsh          新会话里问“现在有哪些可用技能”\n'
	printf '  dst          dst skills list --json | grep %s\n' "$SKILL_NAME"
	printf '  Codex CLI    codex features list 确认 skills=true，重启后输入 $%s\n' "$SKILL_NAME"
	printf '  opencode     新会话里让 agent 列出技能，或直接 /%s\n' "$SKILL_NAME"
fi
