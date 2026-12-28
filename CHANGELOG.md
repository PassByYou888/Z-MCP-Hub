# 更新日志（CHANGELOG）

本项目遵循语义化版本；日期为北京时间。

## v1.1.0 — 2026-12-28

主界面升级为「运行状态呈现中心」（v1.1.0）：这是一个**运行监视大屏**，不是把旧工作台换个皮；CLI / 自举 MCP / 核心服务层接口保持兼容。

### 新增

- **运行呈现中心主界面（`zmcphub-ui.exe`）**：采用「LCL 宿主窗体 `.lfm + .pas` + Z.DrawEngine 自绘画布」混合路线（`app/Z.McpHub.DashboardForm.*`、`app/Z.McpHub.Board.pas`、`app/Z.McpHub.SettingsForm.*`）。大屏呈现：实时时钟/状态胶囊/运行元信息；6 张 KPI（在线服务、异常服务、平均延迟、工具总数、巡检成功率、运行时长）；服务运行矩阵（状态点、延迟、传输/来源/工具数、延迟 sparkline、点击选中）；健康分布环图；延迟趋势折线图（平均/最大，最多 24 轮）；选中服务详情；运行事件流。
- **操作面精简**：仅保留 5 个 `TUIButton`：开始监测 / 停止监测 / 设置 / 大屏 / 关闭；快捷键 F5 开始、F6 停止、F8 设置、F11 全屏、Esc 退出全屏、← → 切换服务。
- **双主题与长跑**：浅色 Flux Workbench、深色监控大屏；全屏模式适合挂屏；`data\ui.ini` 持久化主题、巡检间隔（5–3600 秒）、启动自动开始、启动全屏；命令行支持 `--dark/--light/--fullscreen/--no-autostart/--interval=N`。
- **运行数据持久化与回放**：`data\monitor\metrics.csv`（每轮时间、总数、正常/异常、平均/最大延迟、工具数、轮耗时、成功标记）与 `data\monitor\events.log`（逐服务与每轮事件）；启动时自动回放最近 24 轮趋势与最近 30 条事件。
- **设置弹窗（`Z.McpHub.SettingsForm`）**：原生 LCL 控件，主题选择、巡检间隔校验、两个启动选项、只读路径提示、进入「高级工作台」（旧三栏调试台，保留工具清单/试调/接入/回滚/导出）。
- **依赖**：`dep/` 增加来自 Z-Chart 的 `Z.DrawEngine.LCL.Image.pas` 与 12 个 `Z.DrawEngine.UI.*` 单元（保留仓库原 `Z.DrawEngine.pas`）。
- **文档与图示**：新增 `07-runtime-presentation-center.png` 运行呈现数据流图；重写 `docs/UI_DESIGN.md`（混合路线、色板、状态机、快捷键、点击路径、截图清单、评审 90/100 PASS）；更新 README / README_en / USER_GUIDE / CHANGELOG。

### 修复（开发期实机探测发现）

- 标题/副标题与时钟重叠、KPI 数值与副文重叠、成功率被循环变量覆盖、服务卡长名与延迟相碰、健康分布图例被挤到下方、选中服务详情末行重叠、启动事件重复、按钮文字省略/裁切。
- 首轮只有 1 个样本时趋势与 sparkline 不显示 → 支持从第 1 个样本起绘制单点，第 2 轮成线；空数据文案不再误导。
- 设置弹窗在深色主题下原生单选/复选文字对比度不足 → 弹窗固定浅色 Flux Workbench，保存后主界面切换深色。
- `metrics.csv` 不存在时首轮追加缺表头 → 启动时写入表头。
- 全屏切换后自动化脚本句柄失效 → 重新查找主窗并校验 1456→1920→1446 恢复。

### 验证

- `pmmake pmmake.pms --build` 三工程 `build ok`。
- `scripts/ui_smoke.ps1` 全流程通过 `UI_SMOKE_OK`（真实完成 2 轮巡检 11/11 正常、113 个工具；截图 4 张；深色保存 `Dark=1`；全屏往返；事件 28 行）。
- 文档/隐私/仓库审计门禁复跑通过（见 `docs/verification.md`）。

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