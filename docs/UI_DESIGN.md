# UI 设计说明（Z-MCP Hub 工作台 1.0.1）

## 1. 窗体与设计文件

- 主窗体：`app/Z.McpHub.Form.lfm`（设计期）+ `app/Z.McpHub.Form.pas`（成对实现），单元类 `TZMcpHubForm`；工程 `app/zmcphub-ui.lpi` / `app/zmcphub-ui.lpr`，DPI manifest 与资源 `app/zmcphub-ui.manifest`、`app/zmcphub-ui.rc/.res`。
- 工程与窗体同目录（`app/`），满足 Z 系 UI 审计「`.lpi` + `.lpr` + `.lfm` 同目录」的要求；`audit_repo.py` 判定 `designer+code`（非纯代码拼 UI）。
- 高 DPI：`.lpi` 已包含 `UseSPIManifest` / `XPManifest`（由 `apply_lcl_dpi_fix.py --fix` 写入），`ui_audit.py dpi` 审计未达标 0 个。

## 2. 布局（1296 × 839 单窗口三栏）

1. **顶部栏**：品牌块（「M」徽标 + Z-MCP Hub + 「MCP CONTROL PLANE · 1.0.1」）、页面标题与副标题（服务数/正常数/当前动作）、右端胶囊标签「FPC · LCL · stdio MCP」与「发现」「主题」按钮。
2. **左栏（MCP 服务）**：标题 + 计数 + 「重新发现」按钮；`TStringGrid` 四列（服务 / 传输 / 健康 / 工具）；底部动作按钮：`健康检查全部服务（initialize + tools/list）`、`接入选中服务到 Z-AgentHub（备份 → 写入）`、`回滚最近一次接入`、`导出 mcpServers 片段`，以及提示「所有写入前自动备份到 data\backups\，可一键回滚。」
3. **右栏（详情 / 工具 / 试调 / 日志）**：服务名 + 状态徽标（● 正常 · N ms · N 工具 / ● 失败 / ○ 待检查）；详情元信息 `lblDetailMeta` 三行（来源·传输·超时·已接入 / 命令 / CWD·服务端名称·版本·协议）；「读取工具列表」+ `TListBox` 工具列表；「调用参数（JSON 对象）」`TMemo` 默认 `{}`；「调用选中工具」+「调用结果 / 预览」`TMemo`；「操作日志」`TMemo`（带时间戳）。
4. **底部状态栏**：左侧圆点 + 状态文字；右侧「zShell 子进程 · JSON-RPC 2.0 stdio」。

## 3. 控件清单（全部为 LCL 标准控件，设计文件创建）

- `TStringGrid`：服务表格（固定列宽、整行选中、点击选中服务刷新详情）。
- `TListBox`：工具列表（`name — description` 单行省略；同步维护 `FToolNames`，双边界守护索引）。
- `TMemo`（3 个）：参数输入、结果预览、操作日志（只读 + 垂直滚动条）。
- `TButton`：发现、主题、健康检查全部服务、接入、回滚、导出、读取工具列表、调用选中工具。
- `TLabel`：标题、计数、徽标、详情、标签（参数/结果/日志标题）、提示与状态栏文字。
- `TPanel`：顶部栏、左栏、右栏、分隔线、状态栏容器。

## 4. 字号表（`.lfm` 只写 `Font.Height` px；pt ≈ |px| × 0.75）

- **品牌**：`lblLogo` -21（15.75pt）。
- **页面标题**：`lblPageTitle` -17（12.75pt，标准 -17～-19）。
- **详情服务名**：`lblDetailName` -16（12pt）。
- **品牌名 / 栏目标题**：`lblBrand`、`lblServersTitle` -15（11.25pt）。
- **工具 / 日志区标题**：`lblToolsTitle` -14（10.5pt）。
- **窗体默认与正文**：Form 继承 -13（9.75pt，高密度工具基准）；`lblStatus*`、`lblDetailState`、`lblDetailMeta`、`lbTools`、`mmArgs`、`mmResult`、`lblArgsTitle`、`lblResultTitle`、`lblLogTitle`、`lblEmptyHint` 为 -12（9pt，标准下限）。
- **辅助标签 / 日志正文**：`lblBrandSub`、`lblBadgeEngine`、`lblLeftHint`、`lblLeftFoot`、`mmLog` -12（9pt；1.0.1 由 -11 提升到 -12，达到下限）。

同屏字号阶梯：-21 / -17 / -16 / -15 / -14 / -12（视觉角色 4 级：品牌 → 标题 → 区块 → 正文/注释）；1.0.1 起无低于 9pt（-12）的文字。

## 5. 颜色语义与对比度（`src/Z.McpHub.Theme.pas`，WCAG 2.1 相对亮度）

浅色主题：PageBg `#F3F5FB`、Surface `#FFFFFF`、SurfaceAlt `#F8FAFC`、StatusBg `#ECF0F7`、TextPrimary `#0F172A`、TextSecondary `#475569`、TextMuted `#526078`（1.0.1 由 `#728199` 加深）、Accent `#4338CA`、Success `#15803D`、Danger `#BE123C`、OnAccent `#FFFFFF`。

| 组合（浅色） | 对比度 | 判定 |
| --- | --- | --- |
| TextPrimary / PageBg | 16.38:1 | 通过 AA/AAA |
| TextSecondary / Surface | 7.58:1 | 通过 AAA |
| TextMuted / Surface | 6.36:1 | 通过 AA |
| TextMuted / SurfaceAlt | 6.08:1 | 通过 AA |
| TextMuted / StatusBg | 5.56:1 | 通过 AA |
| OnAccent / Accent | 7.90:1 | 通过 AAA |

深色主题：PageBg `#0B1120`、Surface `#111A2E`、SurfaceAlt `#17233C`、StatusBg `#0D1629`、TextPrimary `#E6EEF9`、TextSecondary `#A8B8D0`、TextMuted `#7F93B0`。

| 组合（深色） | 对比度 | 判定 |
| --- | --- | --- |
| TextPrimary / Surface | 14.83:1 | 通过 AAA |
| TextSecondary / Surface | 8.61:1 | 通过 AAA |
| TextMuted / Surface | 5.53:1 | 通过 AA |
| TextMuted / SurfaceAlt | 4.99:1 | 通过 AA |
| TextMuted / StatusBg | 5.76:1 | 通过 AA |

结论：正文与次要文字全部 ≥ 4.5:1（最低 4.99:1），1.0.0 浅色 TextMuted 仅 3.46–3.95:1 的问题已在 1.0.1 修复。所有颜色与字号来自 `Z.McpHub.Theme` 的语义字段，不在 `.pas` 里硬编码颜色值。

## 6. 状态清单

**页面 4 态**

- **空态**：无服务时左栏显示 `lblEmptyHint`（提示先安装/发现服务）；工具列表为空时调用按钮不取越界索引。
- **加载态**：耗时动作立即置忙（按钮禁用、状态栏「正在…」、日志追加摘要）；后台线程经 zShell 调 CLI，不阻塞主线程。
- **错误态**：失败时状态圆点与文字转红色，结果区显示失败原因文本，日志记录错误摘要，不弹模态阻塞批量操作。
- **成功态**：绿色状态圆点 + 摘要文字 + 结果区 JSON + 工具列表/详情刷新。

**控件 8 态（按 LCL 标准控件能力 + 通过 `Busy` 统一置灰）**

- 默认 / 悬停 / 聚焦 / 按下 / 禁用（动作中 `Enabled := not Busy`）/ 选中（Grid 行、ListBox 项）/ 只读（3 个 TMemo）/ 无数据（空 Grid / 空 List）。

**键盘与焦点**：全部可点击控件为标准 LCL `TButton`/`TStringGrid`/`TListBox`/`TMemo`，Tab 顺序由 `.lfm` `TabOrder` 定义，焦点由 LCL 默认绘制。

## 7. 交互与反馈

- 任意耗时动作：立即置忙（按钮禁用、状态栏显示「正在…」）、后台线程通过 zShell 调 `zmcphub-cli.exe --json`。
- 完成后：状态栏更新（绿色成功/红色失败/灰色就绪）、结果区显示 JSON、日志追加一行摘要。
- 字体：Microsoft YaHei UI（日志用 Consolas），`fqCleartypeNatural` 渲染。
- 路径脱敏：`MaskPaths` 把套件/客户端/数据目录替换为 `<ZToolBox>`、`<Z-AgentHub>`、`<data>`（含 JSON 转义形式），详情、结果、日志均生效。

## 8. 点击路径（对应 `scripts/ui_smoke.ps1` 自动化操作）

1. 启动 `zmcphub-ui.exe` → 自动发现 → 左栏网格出现 11 行 → 自动选中首行（zsd-studio）→ 截 `zmcphub-ui-main.png`。
2. 点击「健康检查全部服务」→ 轮询该按钮恢复可用（实测约 35 秒）→ 11/11 正常 → 截 `zmcphub-ui-health.png`。
3. 点击「读取工具列表」→ 右侧 `TListBox` 列出 zsd-studio 的 6 个工具 → 截 `zmcphub-ui-tools.png`。
4. 点击右上「主题」→ 切换深色 → 截 `zmcphub-ui-dark.png`。
5. 其余按钮：`重新发现`（重读 4 类来源）、`接入选中服务`（预览确认后备份写入）、`回滚最近一次接入`、`导出 mcpServers 片段`。

## 9. 评审记录（轨道 A 客观门禁 + 轨道 B 复核打分）

**轨道 A（客观门禁，v1.0.1）**

- `.lfm + .pas` 成对、`pure-code=0`、`audit_repo.py` `designer+code 1` / `DELPHI 0`。
- `pmmake --build` 3 工程 0 失败 0 警告；`ui_audit.py dpi` 未达标 0。
- 字号：无 `Font.Height` 小于 -12（9pt）的控件；对比度：最低 4.99:1（见 §5）。
- 4 张 1296×839 单窗口截图：仅工具窗口客户区，无豆包/桌面/任务栏/其他窗口/鼠标/盘符路径；详情 3 行完整无裁切；深色无白底白边。
- `check_md_layout.ps1` 0 违规；`check_submit_privacy.ps1` 0 违规。

**轨道 B（复核评分，依据 04 号门禁 §3）**

| 维度 | 得分 | 说明 |
| --- | --- | --- |
| 产品定义清晰度 | 9/10 | 定位、非目标、与 Z-AgentHub 分工写入 README 与 USER_GUIDE |
| 信息架构 | 14/15 | 单窗口三栏，主任务 ≤3 步可达 |
| 任务流与反馈 | 18/20 | 置忙、状态栏、结果与日志齐全；可回滚、可导出 |
| 状态完整 | 13/15 | 空/加载/错误/成功齐全；控件复用标准 LCL 状态 |
| 视觉与设计系统 | 14/15 | 语义 token、双主题一致、对比度达标、无 AI 味装饰 |
| 无障碍与键盘 | 8/10 | 标准控件可 Tab 聚焦；未做独立键盘走查脚本 |
| 文案与可读性 | 9/10 | 中文动词明确，错误给原因文本 |
| 产品化完成度 | 4/5 | 有版本、更新中心、使用指南；无关于对话框 |
| **总分** | **89/100** | **PASS**（≥85 且无 P0；无单项 <60%） |

**问题表（本轮复核，五要素）**

- U-01｜已关闭（1.0.1）｜5 个控件 `Font.Height=-11`（8.25pt）｜违反字号下限 9pt｜提升到 -12 并加高控件（`lblBrandSub`、`lblBadgeEngine`、`lblLeftHint`、`lblLeftFoot`、`mmLog`）。
- U-02｜已关闭（1.0.1）｜浅色 `TextMuted #728199` 在浅底仅 3.46–3.95:1｜低于正文 4.5:1｜改为 `#526078`，最低 5.56:1。
- U-03｜已关闭（1.0.1）｜`UI_DESIGN.md` 缺字号表、对比度数值、状态清单、评审打分｜门禁留痕不完整｜本文件补齐。
- U-04｜已知边界（P2）｜未做键盘完整走查与无鼠标操作验证｜无障碍项未完全覆盖｜后续版本补自动化键盘 smoke。
- U-05｜已知边界（P2）｜无内置「关于/帮助」入口｜产品化完成度略低｜后续版本加关于对话框或指向 USER_GUIDE。

评审结论：**PASS（可交付 v1.0.1）**；U-04/U-05 记录为 P2 改进，不阻塞发布。

## 10. 截图规范与已交付截图

四张 1296×839 单窗口截图（`docs/screenshots/`），全部由 `scripts/ui_smoke.ps1` 自动化点击真实控件后 `PrintWindow(PW_RENDERFULLCONTENT)` 截取，无桌面、无其他程序、无盘符路径：

- `zmcphub-ui-main.png`：启动后（11 个服务已发现，详情显示 zsd-studio）。
- `zmcphub-ui-health.png`：点击「健康检查全部服务」并等待完成后（11 正常，结果区为体检 JSON）。
- `zmcphub-ui-tools.png`：点击「读取工具列表」后（zsd-studio 6 个工具）。
- `zmcphub-ui-dark.png`：点击「主题」切换到深色后。

> 另见 `docs/images/`：6 张面向人类的定位/架构/流程图（`scripts/make_diagrams.py` 生成），用于 README 与使用指南帮助人类理解。