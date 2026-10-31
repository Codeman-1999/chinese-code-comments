# chinese-code-comments

给指定代码写逐行中文注释：函数开头的五项说明（作用 / 使用场景 / 输入值 / 输出值 / 返回值），加上函数体内每一行非空代码的专属注释。

`SKILL.md` 是唯一被加载的文件，内容与原稿一字不差。其余文件只是为了让它能装进不同工具。

## 兼容矩阵

五个工具都读同一份 `SKILL.md`（Agent Skills 标准），区别只在放哪个目录、要不要开开关。

| 工具 | 用户级目录 | 项目级目录 | 备注 |
| --- | --- | --- | --- |
| Claude Code | `~/.claude/skills/<name>/SKILL.md` | `.claude/skills/<name>/SKILL.md` | 直接加载，`/clear` 后刷新 |
| dsh | `~/.dsh/skills/<name>/SKILL.md` | `.dsh/skills/<name>/SKILL.md` | 也识别 `~/.agents/skills`；项目 `.dsh/skills` 优先级最高 |
| dst | 同 dsh | 同 dsh | dst 本身不读技能，它跑的是 dsh 会话 |
| Codex CLI | `$CODEX_HOME/skills/<name>/`，默认 `~/.codex/skills/` | `.codex/skills/<name>/` | 要开 feature flag，装完要重启，且不认软链接 |
| opencode | `~/.config/opencode/skills/<name>/` | `.opencode/skills/<name>/` | 也会自动扫描 `~/.claude/skills` 和 `~/.agents/skills` |

## 安装

```sh
./install.sh --dry-run      # 先看会动哪些目录
./install.sh                # 装到五个工具的全局目录
./install.sh -t claude -t codex
./install.sh -s project     # 装进当前仓库，跟代码一起提交
./install.sh -l             # 只看路径对照表
```

默认复制而非软链，因为 Codex 明确忽略软链接目录，复制是唯一五家通吃的做法。用 `--mode link` 时，Claude Code / dsh / opencode 走软链，Codex 那一份会自动降级成复制。

不想跑脚本的话，其实就是一个目录的复制：

```sh
cp -R chinese-code-comments ~/.claude/skills/
cp -R chinese-code-comments ~/.dsh/skills/
cp -R chinese-code-comments ~/.codex/skills/
cp -R chinese-code-comments ~/.config/opencode/skills/
```

`dst` 和 `dsh` 共用目录，不用装第二遍。

## 装完怎么确认

| 工具 | 验证方式 |
| --- | --- |
| Claude Code | `/skills`，或直接说“用 chinese-code-comments 给这段代码加注释” |
| dsh | 新会话问“现在有哪些可用技能”，或输入 `/chinese-code-comments` |
| dst | `dst skills list --json \| grep chinese-code-comments` |
| Codex CLI | `codex features list` 里 `skills ... true`，重启后输入 `$chinese-code-comments` |
| opencode | 新会话里让 agent 列出技能，或直接 `/chinese-code-comments` |

## 各个工具的坑

**Codex CLI** 默认可能没开技能：在 `~/.codex/config.toml` 写

```toml
[features]
skills = true
```

或者用 `codex --enable skills` 起一次。技能只在启动时扫描，装完必须重启；软链接目录会被忽略。

**opencode** 会从六个位置加载，所以装到 `~/.claude/skills` 或 `~/.agents/skills` 它也能看见。同名技能取其中一个，别在多个位置放不同版本。

**dsh** 的发现优先级是 `项目 .dsh/skills` > `项目 .agents/skills` > 自定义目录 > `用户 ~/.dsh/skills` > `用户 ~/.agents/skills`。想一次性喂给 dsh + opencode，装到 `~/.agents/skills` 最省事：

```sh
./install.sh --tool dsh --dest ~/.agents
```

**dst** 是 dsh 的终端前端，技能由底层的 dsh 提供，所以 `dst skills list` 看到的和 dsh 是同一批。

## 校验

不依赖第三方库，Python 3.9+ 直接跑：

```sh
python3 scripts/validate.py .
```

它检查的是五家共同的硬性约定：`name` 是 kebab-case 且与目录同名、`description` 非空且不超过 1024 字、frontmatter 无制表符、UTF-8 无 BOM、正文非空。`--json` 输出便于接 CI。

## 目录结构

```
chinese-code-comments/
├── SKILL.md            # 唯一被宿主加载的文件，内容与原稿逐字节一致
├── README.md           # 本文件
├── install.sh          # 多工具安装脚本（支持 --dry-run / --force / --mode link）
└── scripts/validate.py # 可移植性校验，安装前会自动跑一次
```

改完 `SKILL.md` 记得重跑一次 `python3 scripts/validate.py .`；`install.sh` 每次安装前也会先自检，不合格直接拒绝写入。
