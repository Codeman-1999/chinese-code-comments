# chinese-code-comments

为指定函数、文件或代码片段编写逐行中文注释，也可翻译英文注释、整理已有注释或用中文逐行讲解代码。

函数开头按顺序分六行说明 **作用 / 大致过程 / 使用场景 / 输入值 / 输出值 / 返回值**。作用写目标，大致过程用一句话概括主干步骤，使用场景写调用时机。输出值记录副作用，返回值说明 `return` 交给调用方的内容。

函数体内每一行非空代码都有专属中文说明，包括跨行参数和独立括号。完整规则与 C / C++ 示例见 [SKILL.md](SKILL.md)。

## 兼容矩阵

下表列出 `install.sh` 默认使用的目录。五个工具共用同一份 `SKILL.md`，其中 dst 通过 dsh 加载技能。

| 工具 | 用户级目录 | 项目级目录 | 备注 |
| --- | --- | --- | --- |
| Claude Code | `~/.claude/skills/<name>/SKILL.md` | `.claude/skills/<name>/SKILL.md` | 直接加载，`/clear` 后刷新 |
| dsh | `~/.dsh/skills/<name>/SKILL.md` | `.dsh/skills/<name>/SKILL.md` | 也识别 `~/.agents/skills`；项目 `.dsh/skills` 优先级最高 |
| dst | 同 dsh | 同 dsh | dst 本身不读技能，它跑的是 dsh 会话 |
| Codex CLI | `$CODEX_HOME/skills/<name>/`，默认 `~/.codex/skills/` | `.codex/skills/<name>/` | 当前官方扫描路径见下文，脚本默认路径与之不同 |
| opencode | `~/.config/opencode/skills/<name>/` | `.opencode/skills/<name>/` | 也会自动扫描 `~/.claude/skills` 和 `~/.agents/skills` |

## 安装

```sh
./install.sh --dry-run      # 先看会动哪些目录
./install.sh                # 装到五个工具的全局目录
./install.sh -t claude -t codex
./install.sh -s project     # 装进当前仓库，跟代码一起提交
./install.sh -l             # 只看路径对照表
```

脚本默认复制。按工具安装时，`--mode link` 让 Claude Code、dsh 和 opencode 使用软链接，脚本对 Codex 仍执行复制。使用 `--dest` 时，脚本直接在指定目录下创建 `chinese-code-comments/` 并复制文件。

手动安装时，从仓库的上一级目录执行所需命令，先确保目标 `skills/` 目录已存在。

```sh
cp -R chinese-code-comments ~/.claude/skills/
cp -R chinese-code-comments ~/.dsh/skills/
cp -R chinese-code-comments ~/.agents/skills/  # Codex CLI
cp -R chinese-code-comments ~/.config/opencode/skills/
```

`dst` 和 `dsh` 共用目录，不用装第二遍。

## 装完怎么确认

| 工具 | 验证方式 |
| --- | --- |
| Claude Code | `/skills`，或直接说“用 chinese-code-comments 给这段代码加注释” |
| dsh | 新会话问“现在有哪些可用技能”，或输入 `/chinese-code-comments` |
| dst | `dst skills list --json \| grep chinese-code-comments` |
| Codex CLI | 用 `/skills` 查看，或输入 `$chinese-code-comments` 调用 |
| opencode | 新会话里让 agent 列出技能，或直接 `/chinese-code-comments` |

## 各个工具的坑

**Codex CLI** 按 [官方技能文档](https://developers.openai.com/codex/skills/) 扫描用户级 `~/.agents/skills/` 和项目级 `.agents/skills/`，支持软链接并自动检测变更。如果未显示，尝试重启。可用以下命令任选一个范围安装到官方路径。

```sh
./install.sh --dest ~/.agents/skills
./install.sh --dest .agents/skills
```

**opencode** 会从六个位置加载，所以装到 `~/.claude/skills` 或 `~/.agents/skills` 它也能看见。同名技能取其中一个，别在多个位置放不同版本。

**dsh** 的发现优先级是 `项目 .dsh/skills` > `项目 .agents/skills` > 自定义目录 > `用户 ~/.dsh/skills` > `用户 ~/.agents/skills`。想一次性喂给 dsh + opencode，装到 `~/.agents/skills` 最省事：

```sh
./install.sh --dest ~/.agents/skills
```

**dst** 是 dsh 的终端前端，技能由底层的 dsh 提供，所以 `dst skills list` 看到的和 dsh 是同一批。

## 校验

使用 Python 3.9+，无需第三方库。在仓库根目录运行以下命令，第二条输出适合 CI 读取的 JSON。

```sh
python3 scripts/validate.py .
python3 scripts/validate.py . --json
```

脚本检查 UTF-8 无 BOM、单层单行 frontmatter、名称格式与目录名一致性、非空描述和正文等。`description` 最多 1024 字且不能含尖括号。使用 LF 换行以避免 CRLF 警告。静态校验不验证工具实际加载或注释质量。

## 目录结构

```
chinese-code-comments/
├── SKILL.md            # 技能描述、注释规则、示例与自检清单
├── README.md           # 本文件
├── install.sh          # 多工具安装脚本（支持 --dry-run / --force / --mode link）
└── scripts/validate.py # 可移植性校验，供安装脚本和 CI 使用
```

改完 `SKILL.md` 记得重跑一次 `python3 scripts/validate.py .`；检测到 `python3` 和校验脚本时，`install.sh` 会在安装前自检，校验失败则停止安装。
