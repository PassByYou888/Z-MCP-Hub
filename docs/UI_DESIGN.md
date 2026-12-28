# UI 设计说明（Z-MCP Hub 1.1.0 · 运行呈现中心）

> 本文对应 v1.1.0 主界面「运行呈现中心」。旧版三栏调试台保留为「设置 → 高级工作台」，说明见 §10。

## 1. 路线与窗体设计文件（混合路线）

v1.1.0 采用 **LCL 宿主窗体（`.lfm + .pas`）+ Z.DrawEngine 自绘画布** 的混合路线：

- **宿主窗体**：`app/Z.McpHub.DashboardForm.lfm`（设计期）+ `app/Z.McpHub.DashboardForm.pas`（成对实现），根对象 `ZMcpHubDashboard: TZMcpHubDashboardForm`；`.lfm` 只声明窗体、`imgBoard: TImage`（画布）和 `tmrTick: TTimer`（500 ms 节拍）。
- **呈现画布**：`app/Z.McpHub.Board.pas` 的 `TZMcpHubBoard = class(TUIView)` 用 `TDrawEngine` 绘制整块大屏；`Scene.Opaque := False` 由 Board 自绘背景；渲染用 `TDrawEngineLCLImage` + `Scene.Paint` + `Adapter.Render`。`DoMouseDown` 用 `FCardRects` 做点击命中并 `Repaint`（引擎内命中，不手写 OnPaint）。
- **按钮**：由 Z.DrawEngine.UI 的 `TUIButton` 创建并加入 `TUIScene.Root`，仅 5 个：开始监测 / 停止监测 / 设置 / 大屏 / 关闭。
- **设置弹窗**：`app/Z.McpHub.SettingsForm.lfm/.pas`（原生 LCL 控件），根对象 `ZMcpHubSettings: TZMcpHubSettingsForm`，`Create(nil)` + `ShowModal`。
- **高级工作台**：`app/Z.McpHub.Form.lfm/.pas`（v1.0.1 三栏工作台原样保留，作为试调 / 接入 / 回滚入口）。

为什么这样选：运行呈现需要密集的 KPI、卡片、环图、折线、sparkline 与事件流，纯 LCL 控件难以做出大屏观感；纯代码画整窗又不符合「`.lfm/.pas` 成对、禁止纯代码拼 UI」的 Z 系约束。混合路线把窗体生命周期、DPI、定时器交给 LCL，把数据可视化交给 Z.DrawEngine（Z-Chart 风格 token）。

工程同目录满足 `.lpi + .lpr + .lfm` 要求：`app/zmcphub-ui.lpi`、`app/zmcphub-ui.lpr`、`app/zmcphub-ui.manifest/.rc/.res`；`pmmake.pms` 的 ZMcpHubUI 单元列表包含 Board / Settings / Dashboard / Form。`audit_repo.py` 判定 `designer+code`；`.lpi` 已含 DPI manifest。

## 2. 布局（最小 1180×760，常用 1456×939 / 全屏 1920×1080）

![运行呈现中心：主界面信息架构](images/08-presentation-center-architecture.png)

1. **顶部栏**（y 0–64）：品牌图标（24,10–58,44）+ 标题「Z-MCP Hub · 运行呈现中心」（size 18.5）+ 副标题「MCP 服务运行监视 / 实时巡检 / 健康与延迟态势」（9.2）；右侧实时时钟（20）+ 日期/星期（8.8）。
2. **状态条**（y 70–102）：左侧状态胶囊（监测已停止 / 监测中 在线 N/N / 巡检中 N/M · 当前服务）；旁边两行运行元信息（运行时长/当前轮次/上次巡检时间与耗时/下次巡检倒计时）；右侧 5 个 104×34 按钮：**开始监测、停止监测、设置、大屏、关闭**（字号 13.5，PadX 10）。
3. **KPI 行**（y 120–212，6 等分卡片，高 92）：在线服务（绿/橙）、异常服务（红/绿）、平均延迟（紫/青，下方最大值）、工具总数（紫/青，下方协议版本）、巡检成功率（绿/红，下方累计轮数与上轮耗时）、运行时长（橙/红，下方「每 N 秒巡检一次」）。label 9.2，value 19.5，sub 8.8。
4. **服务运行矩阵**（左侧约 57% 宽，y 228–785）：标题「服务运行矩阵」+「N 个 MCP 服务 · 点击卡片查看详情」+ 右侧图例（待查灰 / 异常红 / 正常绿）；3 列卡片网格（窄宽时 2 列），卡片内：状态点 5px、服务名（10，Ellipsize）、右上延迟（9.5 右对齐，如 `484 ms` 或 `— ms`）、第二行「传输 · 来源 · N 工具」（8.6）、下半延迟 sparkline（浅底圆角，历史 ≥1 绘制最近点/折线；无数据时提示「等待首次巡检…」）。选中卡片有强调色描边。
5. **右侧列**（约 43% 宽，上下三块）：
   - **健康分布**（上左，约 43% 列宽）：环图（外半径 ≤42、内 68%，背景环 + 正常/异常/待查三段），中心总数（22）与「服务」（8.5）；右侧图例 正常/异常/待查 + 右对齐计数（12）。
   - **延迟趋势 (ms)**（上右）：平均（强调色）与最大（警告橙）双折线，最多 24 轮；4 条水平网格与 y 轴刻度（8）；底部「最近 N 轮 · 峰值 X ms」（8.2）；首轮前显示「等待首轮巡检完成…」。
   - **选中服务详情**（中）：服务名（13.5，带省略）+ 右上状态胶囊（9）+ 版本与 id（8.6）；两列 KV：传输/来源、延迟/工具数、超时/风险级别、最后检查、已接入客户端、协议版本、服务端；底部一行入口或错误（8.4，错误优先）。
   - **运行事件流**（下）：标题 + 右上「最近 N 条」；每行彩色圆点（ok 绿 / fail 红 / warn 橙 / info 强调色）+ 时间 `hh:nn:ss` + 正文（9，单行省略），显示最近 8–9 行。
- 卡片统一令牌：白/深蓝底、圆角 10–14、1px 边框；标题 13，正文 9.6–11，注释 8–8.8。

## 3. 颜色语义（`TZMcpHubBoard` 的 `TMHPalette`，Z-Chart 风格 token）

**浅色 · Flux Workbench**

| 语义 | 值 | 用途 |
| --- | --- | --- |
| PageBg | `#F3F5FB` | 页面背景 |
| Card | `#FFFFFF` | 卡片底 |
| Border | `#DDE4F0` | 卡片边框/分隔 |
| TextPrimary / Secondary / Muted | `#0F172A` / `#475569` / `#526078` | 主/次/弱文字 |
| Accent | `#4338CA` | 强调、平均延迟折线、选中描边、主按钮 |
| Ok / Warn / Fail | `#15803D` / `#B45309` / `#BE123C` | 正常 / 警告 / 异常与危险按钮 |

**深色 · 监控大屏**

| 语义 | 值 | 用途 |
| --- | --- | --- |
| BG | `#080B12` | 深色背景 |
| Card | `#0D1524` | 卡片底 |
| Border | `#22344C` | 卡片边框/网格 |
| TextPrimary / Secondary / Muted | `#E6EEF9` / `#A8B8D0` / `#7F93B0` | 主/次/弱文字 |
| Accent | `#4DD8FF` | 强调、平均折线、选中描边 |
| Ok / Warn / Fail | `#4FE08D` / `#FFB84D` / `#FF5D73` | 正常 / 警告 / 异常 |

设计约束：状态不只靠颜色（同时有点/文字「正常/异常/待查」）；深浅主文字与卡片对比度均 > 12:1。设置弹窗始终使用浅色 Flux Workbench 调色板（Windows 原生单选/复选框深色下文字不跟随 `Font.Color`，强行深色会导致选项文字看不清）；选择「深色监控大屏」并保存后主界面切深色。

## 4. 状态机

![运行状态机：从待机到长跑监测](images/10-runtime-state-machine.png)

```text
0 监测已停止 ──[开始监测 / F5]──▶ 1 监测中（等待下一轮）
1 监测中 ──[到达 NextRoundAt]──▶ 2 巡检中（ScanIndex/ScanTotal/ScanCurrent）
2 巡检中 ──[本轮完成]──▶ 1 监测中（写 metrics.csv 一行 + 事件 + 追加延迟历史）
2 巡检中 ──[停止监测 / F6]──▶ 请求终止 ──[线程收尾]──▶ 0 监测已停止（记录中止事件，不写样本）
1 监测中 ──[停止监测 / F6]──▶ 0 监测已停止
任意 ──[窗口关闭]──▶ 终止线程并退出
```

**首轮 / 空数据态**：所有服务「待查」灰点；成功率为 `—`；延迟趋势显示「等待首轮巡检完成…」；sparkline 显示「等待首次巡检…」；事件流至少有一条「界面启动：发现 N 个 MCP 服务」。

**单服务态**：待查（灰）→ 巡检中（状态条显示 `巡检中 k/N · 名称`）→ 正常（绿，显示延迟 ms 与工具数）或 异常（红，详情底部显示错误原因）。失败不中断整轮。

**窗口态**：常规（默认 1456×939，可缩放，最小 1180×760）↔ 全屏（F11 或点「大屏」：`BorderStyle=bsNone` 铺满当前显示器；Esc 或再点退出，恢复之前 BoundsRect）。

**ui.ini 持久化**：`data\ui.ini` `[ui]`：`Dark`、`IntervalSec`（5–3600，默认 30）、`AutoStart`（默认 True）、`StartFullScreen`（默认 False）。命令行可覆盖：`--dark/--light/--fullscreen/--no-autostart/--interval=N`。保存后立即应用主题/间隔并写一条事件。

## 5. 快捷键与可点击区域

| 操作 | 方式 |
| --- | --- |
| 开始监测 | 按钮「开始监测」/ F5 |
| 停止监测 | 按钮「停止监测」/ F6 |
| 设置 | 按钮「设置」/ F8 |
| 全屏切换 | 按钮「大屏」/ F11 |
| 退出全屏 | Esc（仅全屏时） |
| 关闭窗口 | 按钮「关闭」/ 标题栏 × |
| 切换选中服务 | 鼠标点服务卡片 / ← → 方向键（按列表循环） |

按钮由 `TUIButton` 绘制，带 hover/pressed/disabled 状态；监测中「开始监测」幂等，停止时「停止监测」置灰。设置弹窗为原生 LCL 控件，Tab 顺序：主题单选 → 间隔输入 → 自动开始 → 启动全屏 → 高级工作台 → 取消 → 保存设置；间隔校验失败用 `MessageDlg` 提示并聚焦输入框。

## 6. 数据与运行语义

- 服务发现：启动时 `Service.Discover`，调用 `Board.RebuildSnaps(Servers)`（保留同 id 历史延迟）。
- 巡检：后台线程 `TMonitorRoundThread.Execute` 对每个服务调 `Service.HealthCheck(id, 0)`，逐服务 `Synchronize` 更新快照、累计 `OkCount/FailCount/AvgSum/MaxMs/ToolSum`、追加事件；`SyncDone` 生成 `TMHMonSample`（Tick/At/Total/Ok/Fail/Avg/Max/Tools/RoundMs/Success）→ `Board.AddSample` → `metrics.csv` 追加一行 → 轮总结事件 → `NextRoundAt := Now + IntervalSec/86400`；500 ms `tmrTick` 负责调度下一轮并回收线程。
- 事件日志：`events.log` 每行 `yyyy-mm-dd hh:nn:ss<TAB>kind<TAB>text`；启动时 `LoadEvents` 读最后 30 条回放。
- 历史回放：`metrics.csv` 表头 `time,total,ok,fail,avg_ms,max_ms,tools,round_ms,success`，`LoadHistory` 读最后 24 条样本恢复延迟趋势与 KPI `Rounds`；启动时表头不存在则先写入表头。
- 线程安全：线程只通过 `Synchronize` 触碰窗体与 Board；窗体释放前先 `Terminate` + `WaitFor`。

## 7. 点击路径（`scripts/ui_smoke.ps1` 自动化）

1. 以 `--data-dir=<临时目录> --no-autostart --light --interval=6` 启动 → 等待主窗（可见、面积最大、标题含 `Z-MCP Hub`）→ 1.4 s 后截 `zmcphub-ui-main.png`（浅色待机）。
2. 向主窗发 `WM_KEYDOWN/UP` **F5** → 轮询 `data\monitor\metrics.csv` 至少 2 条数据行（实测 80.7 s 完成 2 轮）→ 等 1.6 s → 发 **RIGHT** 选中下一个服务 → 截 `zmcphub-ui-monitoring.png`。
3. 发 **F8** → 等标题含 `Z-MCP Hub · 设置` 窗口 → 截 `zmcphub-ui-settings.png` → 对子控件前缀「深色监控大屏」发 `BM_CLICK` → 对「保存设置」发 `BM_CLICK` → 等弹窗关闭 → 等 1.3 s → 发 **RIGHT** 选中另一服务 → 截 `zmcphub-ui-dark.png` → 校验 `ui.ini` 含 `Dark=1`。
4. 记录窗口宽度 → **F11** → 等 0.9 s 重新查找主窗，宽度变为 1920（`BorderStyle` 切换会重建句柄）→ **Esc** → 等待恢复为 1446（±40 允许）→ 打印 `fullscreen toggle OK (1456px -> 1920px -> 1446px)`。
5. **F6** 停止监测 → 等待 1.2 s 校验 `events.log` 存在 → `WM_CLOSE` 关闭，进程退出 → 输出 `metrics.csv rows=2; events=28 lines; UI_SMOKE_OK`。

其他人工入口：点服务卡片（`DoMouseDown` 命中 `FCardRects`）；「设置 → 高级工作台…」弹旧三栏调试台；「取消」不改设置；输入非法间隔（<5 或 >3600）提示并停留。

## 8. 截图清单（`docs/screenshots/`）

全部由 `scripts/ui_smoke.ps1` 驱动真实窗口后 `PrintWindow(PW_RENDERFULLCONTENT)` 截取，仅工具单窗口，无桌面/任务栏/豆包；逐张目检：

- `zmcphub-ui-main.png`（1456×939）：浅色待机，11 个服务待查，KPI 0/11、成功率 —、趋势等待首轮、事件流 1 条。
- `zmcphub-ui-monitoring.png`（1456×939）：浅色运行 2 轮，11/11 正常、113 工具、平均 3153 ms、最大 19672 ms、成功率 100%、运行 00:01:21；矩阵每卡带 sparkline，趋势图 2 轮平均/最大线，详情选中 Z.ImLang Workbench，事件流 26 条。
- `zmcphub-ui-dark.png`（1456×939）：深色监控大屏，选中 Z-FontStudio，详情 594 ms · 11 个工具，事件流含「设置已保存：深色主题，巡检间隔 6 秒，自动开始 关」。
- `zmcphub-ui-settings.png`（596×495）：原生设置弹窗，浅色 Flux Workbench，选项、间隔 6、两个复选框、只读数据路径、高级工作台入口、取消/保存设置。

## 9. 评审记录（v1.1.0）

**首轮实机探测发现并已关闭的问题**

- U-01 标题/副标题与时钟重叠 → 调整 brand/标题/时钟/日期位置与字号，状态条下移 y=70。
- U-02 KPI 数值与副文重叠、成功率被循环变量覆盖 → 卡片加高到 92，分离 `sampleN/tmpOk`，无样本时成功率显示 `—` 且不标红。
- U-03 服务卡名称与延迟相碰 → 名称 10 号、Ellipsize 宽度 `cw-130`（ASCII 系数 0.72）、延迟右对齐到 `cx+cw-84..cx+cw-12`；实测长名 `Z.ImLang Workbench` 显示为 `Z.ImLang Workben…` + `484 ms` 不再相碰。
- U-04 健康分布图例被挤到下方 → 环图卡占右列 43%，图例标签与计数分列左右；窄宽时退化为单行汇总。
- U-05 详情最后一行与入口/错误重叠 → 重写 `DrawSelectedDetail`，KV 三行紧凑行距 36，底部只留一行（错误优先，否则入口）。
- U-06 启动事件重复两次 → `InitUi` 先 `LoadHistory/LoadEvents` 再 `Reload/LogEvent`。
- U-07 按钮文字省略/垂直裁切 → 主题后设 `FontSize=13.5, PadX=10`，按钮 104×34 右对齐。
- U-08 两轮后趋势/sparkline 不显示（首轮等待文案有误导）→ 支持 `shown>=1` 绘制单点，第二点后成线；空数据文案改为「等待首次巡检…」/「等待首轮巡检完成…」。
- U-09 设置弹窗切深色后原生单选/复选文字黑底看不清 → 弹窗固定浅色 Flux Workbench，主题保存后主界面切换。
- U-10 全屏切换句柄重建导致自动化取到 0 宽度 → 脚本在 F11/Esc 后重新查找主窗；实测 1456→1920→1446 正常。
- U-11 `metrics.csv` 不存在时首轮追加缺表头 → 启动时写入表头，`LoadHistory` 正常回放。

**客观门禁**

- 构建：`pmmake pmmake.pms --build` 三工程 `build ok`（0 失败）。
- UI 冒烟：`scripts/ui_smoke.ps1` 输出 `UI_SMOKE_OK`；2 轮真实巡检 11/11 正常；`ui.ini Dark=1`；全屏往返通过。
- 截图：4 张单窗口，无重叠/裁切；中文 DrawEngine 字体清晰；深浅主题对比度满足 AA。
- 文档/隐私门禁：`check_md_layout.ps1`、`check_submit_privacy.ps1`、`audit_repo.py` 结果记录在 `docs/verification.md`。

**复核评分**

| 维度 | 得分 | 说明 |
| --- | --- | --- |
| 产品定义清晰度 | 9/10 | 主界面定位为运行呈现中心，操作少、状态呈现完整，写入 README/USER_GUIDE |
| 信息架构 | 14/15 | KPI → 矩阵 → 健康/趋势 → 详情 → 事件流，主任务 ≤2 步 |
| 任务流与反馈 | 18/20 | 开始/停止/设置/大屏/关闭 5 个操作；状态条给出轮次与倒计时 |
| 状态完整 | 14/15 | 停止/监测中/巡检中/待查/正常/异常/空数据齐全 |
| 视觉与设计系统 | 14/15 | Z.DrawEngine + Z-Chart 风格 token；深浅双主题；无 AI 味装饰 |
| 无障碍与键盘 | 8/10 | F5/F6/F8/F11/Esc/←→ 可完整驱动；未做屏幕阅读器 |
| 文案与可读性 | 8/10 | 中文动词明确，失败给原因；状态胶囊与图例清晰 |
| 产品化完成度 | 5/5 | 版本、更新中心、截图、文档、门禁齐全 |
| **总分** | **90/100** | **PASS**（≥85 且无 P0） |

已知边界（P2）：125%/150% 与多屏混合 DPI 仍建议目标机目检；设置弹窗不跟随深色主题；高级工作台内个别旧界面文字密度偏高，但功能完整。

## 10. 与旧版 1.0.1 的关系

v1.0.1 的浅色/深色三栏调试台（`Z.McpHub.Form`）完整保留为「高级工作台」，不再作为默认主界面；其窗体、控件、主题 token（`src/Z.McpHub.Theme.pas`）未删除，供试调 / 接入 / 回滚使用。旧主界面截图 `zmcphub-ui-health.png`、`zmcphub-ui-tools.png` 已由新 4 张截图替代并从仓库与站点移除。