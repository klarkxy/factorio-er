# 开发文档 · Developer documentation

[中文首页](../../README.md) · [English home](../../README.en.md) · [玩家手册](../PLAYER_GUIDE.md) · [Player guide](../PLAYER_GUIDE.en.md)

以下文档涉及完整科技树与通关条件。These documents include the full progression and victory conditions.

| 用途 / Task | 文档 / Document |
| --- | --- |
| 理解设计取舍与试玩目标 · Design rationale | [玩法设计草案](DESIGN_SPEC.md)（中文，保留原提案） |
| 查找代码入口与跨模块调用 · Runtime and interfaces | [Architecture](ARCHITECTURE.md) |
| 查找实体 ID、尺寸与科技前置 · IDs, footprints and prerequisites | [Prototype index](PROTOTYPES.md) |
| 配置测试、对照旧数据 · Test setup and recorded results | [Verification](VERIFICATION_REPORT.md) |

## 本地开发 · Local development

安装时只需要 [mod/](../../mod/)。Windows 上可在仓库根目录运行[部署脚本](../../tools/deploy_local.ps1)。默认创建目录联接，修改源码后重启游戏即可载入。以下三条命令按需选用。

Only the mod folder is installed. On Windows, choose one of the following commands from the repository root. A junction points at the working tree. Restart Factorio after editing.

| 操作 / Action | PowerShell |
| --- | --- |
| 创建目录联接 / Link | `pwsh -File .\tools\deploy_local.ps1` |
| 复制独立副本 / Copy | `pwsh -File .\tools\deploy_local.ps1 -Copy` |
| 移除脚本管理的部署 / Remove managed deployment | `pwsh -File .\tools\deploy_local.ps1 -Remove` |

## 维护文档 · Editing documentation

- 中英文首页介绍模组特色和安装方式，具体接法与数值留给手册。Describe the main features and installation in both READMEs. Keep layouts and exact figures in the guides.
- [入门](../PLAYER_GUIDE.md)和[排障](../REFERENCE.md)按问题折叠，通关数据放在[试车页](../TRIAL.md)。Keep solutions behind individual disclosures and the final trial on its own page. Update the English counterparts alongside the Chinese pages.
- [文档插图](../images/)与[游戏贴图](../../mod/graphics/)分开维护。The waterwheel cover is an illustration. The SVG diagrams show port connections. For in-game art, see the [sprite registry](../../mod/prototypes/sounds_and_sprites.lua).
