# UI 设计说明（Z-MCP Hub 工作台）

## 1. 窗体与设计文件

- 主窗体：`app/Z.McpHub.Form.lfm`（设计期）+ `app/Z.McpHub.Form.pas`（成对实现），单元类 `TZMcpHubForm`；工程 `app/zmcphub-ui.lpi` / `app/zmcphub-ui.lpr`，DPI manifest 与资源 `app/zmcphub-ui.manifest`、`app/zmcphub-ui.rc/.res`。
- 工程与窗体同目录（`app/`），满足 Z 系 UI 审计“`.lpi` + `.lpr` + `.lfm` 同目录”的要求。
- 高 DPI：`.lpi` 已包含 `UseSPIManifest` / `XPManifest`（由 `apply_lcl_dpi_fix.py --fix` 写入），`ui_audit.py dpi` 审计未达标 0 个。

## 2. 布局

1296 × 839 单窗口三栏：

1. **顶部栏**：品牌块（“M” 徽标 + Z-MCP Hub + “MCP CONTROL PLANE · 1.0.0”）、页面标题与副标题（显示服务数/正常数/当前动作）、右端胶囊标签“FPC · LCL · stdio MCP”与「发现」「主题」按钮。
2. **左栏（MCP 服务）**：标题 + 计数 + 「重新发现」按钮；`TStringGrid` 四列（服务 / 传输 / 健康 / 工具）；底部动作按钮：`健康检查全部服务（initialize + tools/list）`、`接入选中服务到 Z-AgentHub（备份 → 写入）`、`回滚最近一次接入`、`导出 mcpServers 片段`，以及提示文字“所有写入前自动备份到 data\backups\，可一键回滚。”
3. **右栏（详情 / 工具 / 试调 / 日志）**：服务名 + 状态徽标（● 正常 · N ms · N 工具 / ● 失败 / ○ 待检查）；详情元信息 `lblDetailMeta`（来源、传输、超时、已接入；命令；CWD、服务端名称/版本/协议）；「读取工具列表」+ `TListBox` 工具列表；「调用参数（JSON 对象）」`TMemo` 默认 `{}`；「调用选中工具」+ 「调用结果 / 预览」`TMemo`；「操作日志」`TMemo`（带时间戳）。
4. **底部状态栏**：左侧圆点 + 状态文字；右侧“zShell 子进程 · JSON-RPC 2.0 stdio”。

## 3. 控件清单（全部为 LCL 标准控件，非纯代码创建）

- `TStringGrid`：服务表格（固定列宽、整行选中、点击选中服务刷新详情）。
- `TListBox`：工具列表（`name — description` 单行省略）。
- `TMemo`（3 个）：参数输入、结果预览、操作日志（只读 + 垂直滚动条）。
- `TButton`：发现、主题、健康检查全部服务、接入、回滚、导出、读取工具列表、调用选中工具。
- `TLabel`：标题、计数、徽标、详情、标签（参数/结果/日志标题）、提示与状态栏文字。
- `TPanel`：顶部栏、左栏、右栏、分隔线、状态栏容器。

## 4. 主题

- 浅色：白/浅灰底、深灰文字、蓝色主色、绿色成功、红色失败、灰色次要文字。
- 深色：深蓝黑底、浅色文字、同色系强调；点「主题」即时切换并写日志“已切换主题: 深色”。
- 主题由 `src/Z.McpHub.Theme.pas` 提供调色板与 `ApplyTheme` 应用，标签 `Tag` 区分文字角色（0 主文字 / 1 次要 / 等）。

## 5. 交互与反馈

- 任意耗时动作：立即置忙（按钮禁用、状态栏显示“正在…”）、后台线程通过 zShell 调 `zmcphub-cli.exe --json`。
- 完成后：状态栏更新（绿色成功/红色失败/灰色就绪）、结果区显示 JSON、日志追加一行摘要。
- 字体：Microsoft YaHei UI，`fqCleartypeNatural` 渲染；标题 14–16，正文 9–10，等宽感受由 YaHei 保证中英文混排清晰。
- 路径脱敏：`MaskPaths` 把套件/客户端/数据目录替换为 `<ZToolBox>`、`<Z-AgentHub>`、`<data>`（含 JSON 转义形式），详情、结果、日志均生效。

## 6. 截图规范与已交付截图

四张 1296×839 单窗口截图（`docs/screenshots/`），全部由 `scripts/ui_smoke.ps1` 自动化点击真实控件后 `PrintWindow(PW_RENDERFULLCONTENT)` 截取，无桌面、无其他程序、无盘符路径：

- `zmcphub-ui-main.png`：启动后（11 个服务已发现，详情显示 zsd-studio）。
- `zmcphub-ui-health.png`：点击「健康检查全部服务」并等待完成后（11 正常，结果区为体检 JSON）。
- `zmcphub-ui-tools.png`：点击「读取工具列表」后（zsd-studio 6 个工具）。
- `zmcphub-ui-dark.png`：点击「主题」切换到深色后。