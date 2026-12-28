# 更新日志（CHANGELOG）

本项目遵循语义化版本；日期为北京时间。

## v1.0.1 — 2026-12-28

文档、图示与 UI 合规性修订（功能与 CLI/MCP 接口不变）。

### 新增

- **6 张面向人类的图示**（`docs/images/`，由 `scripts/make_diagrams.py` 确定性生成）：与 Z-AgentHub 的定位关系图、系统架构图、巡检排障 5 步流程图、安全接入/回滚流程图、数据来源与数据目录图、三个入口选择图。
- **`docs/USER_GUIDE.md`**：给第一次接触的人看的白话指南（它是干什么的、和 Z-AgentHub 的分工、三个入口怎么选、桌面工作台 5 步操作、命令行照抄示例、让 AI 自助使用、数据安全、常见问题）。
- **README / README_en 改版**：开头先讲「它是干什么的（总管 + 体检中心 + 接线员）」与「和 Z-AgentHub 的分工」对照表，嵌入 6 张图示与 4 张真实界面截图；`docs/PRODUCT.md` 增加 §1.1 分工说明；`docs/architecture.md` 增加架构图、数据流图与安全接入 Mermaid 时序图。
- **`docs/UI_DESIGN.md` 合规留痕**：新增字号表、浅/深色对比度实测表、页面 4 态与控件 8 态清单、点击路径、轨道 A 门禁记录与轨道 B 复核评分（89/100 PASS）及问题表。

### 修复

- **字号下限**：5 个控件（`lblBrandSub`、`lblBadgeEngine`、`lblLeftHint`、`lblLeftFoot`、`mmLog`）`Font.Height` 由 `-11`（8.25pt）提升到 `-12`（9pt），并同步加高/加宽对应控件避免裁切。
- **浅色对比度**：`Z.McpHub.Theme` 浅色 `TextMuted` 由 `#728199`（3.46–3.95:1）加深为 `#526078`（最低 5.56:1，全部 ≥ 4.5:1 AA）。
- 品牌副标版本显示更新为 `MCP CONTROL PLANE · 1.0.1`；四张界面截图按 1.0.1 重新截取。

## v1.0.0 — 2026-12-28

首个正式版本：Z 系 MCP 服务接入与调试中心（Lazarus/LCL 桌面工作台 + CLI + 自举 MCP 服务）。

### 新增

- **统一发现**：扫描 ZToolBox `data/installed.json`、Z-AgentHub `sources.mcp_servers`、手工登记 `registry.json` 与 `ZMCPHUB_SCAN_DIRS`；按 id/命令行去重合并，标注 `wired_clients`。
- **健康检查**：对服务执行 MCP `initialize` + `tools/list`（协议 `2025-06-18`），记录 `ok/fail`、耗时、服务端名称/版本、工具数。
- **工具清单与试调**：`tools <id>`、`call <id> <tool> --args={}`，UI 提供工具列表与参数/结果区。
- **Z-AgentHub 配置适配器**：`config preview / apply --confirm / rollback / history`，写入前自动备份到 `data\backups\`，回滚按备份还原。
- **配置片段导出**：`export-snippet --server=<id>`（写入 `data\generated`）。
- **手工登记**：`add --spec-file=<path>`（推荐）/ `add --spec=<json>`、`remove --server=<id>`。
- **自举 MCP 服务 `zmcphub-mcp.exe`**：11 个 `mcphub_*` 工具、3 个提示模板（`wire_new_server`、`diagnose_server`、`inventory`）。
- **桌面工作台 `zmcphub-ui.exe`**：单窗口三栏布局、浅色/深色主题、zShell 子进程执行、路径脱敏（`<ZToolBox>` / `<Z-AgentHub>` / `<data>`）、高 DPI 感知。
- **内置自检** `selftest` 与真实 Z-AgentHub 端到端测试 `tests/agenthub_e2e.py`（10/10 PASS）。
- 文档：`README.md`、`README_en.md`、`docs/` 全套（PRODUCT/DESIGN/UI_DESIGN/architecture/MCP_INVENTORY/MCP_API/CLI/verification）。

### 修复（开发期记录）

- 修复 GUI 进程启动时 `EOSError (OS Code 6)` 句柄无效崩溃：`Z.McpHub.Json` 改用 `FindKey`（手写 ASCII 比较），`Z.McpHub.Store` 改用字节级比较函数，避免 LCL 接管 `AnsiCompareText` 后的 `UTF8CompareText` 回调。
- 修复 Windows 命令行传引号 JSON 被剥引号的问题：新增 `--spec-file=<path>`。
- 移除源码中的硬编码盘符路径：套件目录按 参数 → 相对位置 → `ZTOOLBOX_ROOT` → 本机盘符扫描 解析。
- 修复详情元信息第 4 行被裁切的问题（合并为 3 行并调整标签高度）。
- 修复截图脚本固定等待导致体检未完成就截图的问题：改为轮询按钮可用状态。