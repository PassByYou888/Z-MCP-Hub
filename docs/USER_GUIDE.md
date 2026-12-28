# Z-MCP Hub 使用指南（给第一次接触它的人）

> 看不懂 MCP、配置、stdio 这些词也没关系。这份指南先讲「它是干什么的、什么时候用得上」，再讲怎么点、怎么敲命令。

## 1. 它是干什么的：一句话 + 一个类比

**一句话：Z-MCP Hub 是你电脑里所有 MCP 服务的「总管 + 体检中心 + 接线员」。**

- **MCP 服务**可以理解成一个个「插件小助手」：Z 系工具（zsd-studio、z-iconstudio、z-fontstudio 等）都会各自带一个，告诉别人「我能做这些事、需要什么参数」。
- **Z-AgentHub** 是老板（宿主）：它雇佣这些小助手，让 AI 用它们干活。
- **Z-MCP Hub** 是人事部 + 医务室 + 接线员：
  - 把散落在各处的「小助手名单」汇总起来（发现）；
  - 挨个点名、握手、看谁没来上班（健康检查）；
  - 问每个小助手「你会干什么」（工具清单），当场让它试做一件小事看结果（试调）；
  - 要把谁正式介绍给 Z-AgentHub 时，先给你看交接单（预览），你同意才签字、签字前留复印件（备份），签错了可以撤（回滚）；
  - 还要把这份介绍写给别的老板用（导出配置片段给 LM Studio / Claude Desktop / VS Code 等）。

### 它和 Z-AgentHub 的分工

| 你关心的问题 | 该找谁 |
| --- | --- |
| 让 AI 聊天、调工具、跑任务 | **Z-AgentHub** |
| 本机到底有几个 MCP 服务？谁还活着？暴露啥工具？ | **Z-MCP Hub** |
| 想把某个服务接进 Z-AgentHub，怕改坏配置 | **Z-MCP Hub**（预览 → 备份 → 写入 → 可回滚） |
| 想把服务接到别的 MCP 客户端 | **Z-MCP Hub**（导出 mcpServers 片段） |

![Z-MCP Hub 与 Z-AgentHub 的关系](images/01-positioning-vs-agenthub.png)

## 2. 三个入口，挑一个顺手的就行

![三个入口怎么选](images/06-choose-entry.png)

| 入口 | 可执行文件 | 适合谁 |
| --- | --- | --- |
| 桌面运行呈现中心 | `zmcphub-ui.exe` | 一块显示器长跑监视服务运行状态，偶尔试调/接入 |
| 命令行 | `zmcphub-cli.exe` | 写脚本、批量体检、接自动化 |
| 自举 MCP 服务 | `zmcphub-mcp.exe` | 让 AI 在会话里自己体检 / 接入 |

三个入口用的是同一套核心逻辑和同一份数据目录，结果一致；工作台内部其实也是通过 zShell 子进程调用命令行再显示结果。

## 3. 桌面工作台怎么用（点按钮就行）

## 3. 桌面运行呈现中心怎么用（5 个按钮 + 一块监视大屏）

打开 `demos\lazarus\Binary\zmcphub-ui.exe`（解压发布包后），你会看到一块「运行呈现中心」大屏。设计意图是：**把它放到一块显示器上长期跑着看**，操作按钮很少，重点是运行状态呈现：

- **顶部**：实时时钟；状态胶囊（监测已停止 / 监测中 在线 N/N / 巡检中 N/M）；运行时长、轮次、上次巡检耗时、下次倒计时。
- **6 张 KPI**：在线服务、异常服务、平均延迟、工具总数、巡检成功率、运行时长。
- **服务运行矩阵**：每个 MCP 服务一张卡片，显示状态点、延迟、传输/来源/工具数，以及延迟小折线；点卡片（或按 ← →）选中，右侧显示详情。
- **健康分布环图**：正常 / 异常 / 待查各多少。
- **延迟趋势折线图**：最近 24 轮的平均与最大延迟。
- **选中服务详情**：传输/来源、延迟/工具数、超时/风险级别、最后检查、已接入客户端、协议版本、入口或错误原因。
- **运行事件流**：最近巡检事件与设置变更，带时间戳。

**第一次使用，按这 5 步：**

1. 打开后自动发现服务（本机实测 11 个、113 个工具），此时全部是「待查」。
2. 点 **「开始监测」（F5）**：后台逐个跟服务握手并读工具清单；一轮约 35 秒（zsd 首次加载约 20 秒），界面不会卡死，状态条显示进度。
3. 看大屏：正常服务变绿并显示延迟/工具数，环图、趋势图、事件流随之更新；每隔设定间隔自动开始下一轮。
4. 点服务卡片或按左右键切换右侧详情；红色异常服务会在详情底部给出错误原因。
5. 点 **「停止监测」（F6）** 停止周期巡检；不想现在跑也可以先看界面。

**其他 3 个按钮：**

- **「设置」（F8）**：切换「浅色 Flux Workbench」/「深色监控大屏」、巡检间隔（5–3600 秒）、启动时自动开始、启动时全屏；下方只读显示数据目录、工具套件与 Z-AgentHub 配置路径；点 **「高级工作台…」** 进入原来的三栏调试台。
- **「大屏」（F11）**：进入全屏长跑监视；按 **Esc** 退出全屏。
- **「关闭」**：退出程序（监测线程会先安全停止）。

**需要试调、接入或回滚时：** 点「设置」→「高级工作台…」，打开旧三栏调试台：

1. 左栏服务表格（服务 / 传输 / 健康 / 工具数），点 **「重新发现」** 可重新扫描；
2. 点 **「健康检查全部服务」** 再看详情；
3. 点 **「读取工具列表」**，填 JSON 参数后点 **「调用选中工具」** 试调；
4. 点 **「接入选中服务到 Z-AgentHub（备份 → 写入）」**：先只读预览，你确认后才写入并自动备份到 `data\backups\`；点 **「回滚最近一次接入」** 逐字节还原；点 **「导出 mcpServers 片段」** 给其他客户端用。

> 运行数据保存在数据目录：`ui.ini`（呈现中心设置）、`monitor\metrics.csv`（每轮统计）、`monitor\events.log`（事件）；下次启动会自动回放最近 24 轮趋势与最近 30 条事件。高级工作台里仍会把本机路径脱敏成 `<ZToolBox>`、`<Z-AgentHub>`、`<data>`。

![运行呈现中心：巡检数据怎么流到大屏](images/07-runtime-presentation-center.png)

![巡检与排障流程](images/03-workflow-inspect-troubleshoot.png)

![安全接入流程](images/04-workflow-safe-wiring.png)

## 4. 命令行怎么用（照抄即可）

在解压目录的 `demos\lazarus\Binary\` 下打开 PowerShell：

```powershell
# 1) 看看现在发现了什么
.\zmcphub-cli.exe status
.\zmcphub-cli.exe discover

# 2) 体检全部服务（约 30–40 秒），加 --json 方便给脚本读
.\zmcphub-cli.exe health --timeout=30

# 3) 看某个服务有什么工具，并试调其中一个
.\zmcphub-cli.exe tools z-iconstudio
.\zmcphub-cli.exe call z-iconstudio iconstudio_selfcheck --args={}

# 4) 安全接入：先预览（只读），确认后才写，后悔可回滚
.\zmcphub-cli.exe config preview --server=z-iconstudio
.\zmcphub-cli.exe config apply --server=z-iconstudio --confirm
.\zmcphub-cli.exe config rollback

# 5) 导出给别的 MCP 客户端用的配置片段
.\zmcphub-cli.exe export-snippet --server=z-iconstudio
```

安全底线：`config apply` 不带 `--confirm` 会直接报错拒绝，什么也不写。

## 5. 让 AI 自己在会话里用（自举 MCP）

把 `zmcphub-mcp.exe` 配进任意标准 MCP 客户端（Z-AgentHub、LM Studio、Claude Desktop、VS Code 等）：

```json
{
  "mcpServers": {
    "z-mcphub": {
      "command": "<解压目录>/demos/lazarus/Binary/zmcphub-mcp.exe",
      "args": []
    }
  }
}
```

AI 就能在对话里调用 `mcphub_status`、`mcphub_discover`、`mcphub_health_check`、`mcphub_list_tools`、`mcphub_call_tool`、`mcphub_config_preview`、`mcphub_config_apply`、`mcphub_config_rollback` 等 11 个工具，替你做体检和接入。

## 6. 数据放在哪、会不会改坏东西

![数据来源与数据目录](images/05-data-sources-and-storage.png)

- **发现**阶段只读：只读 ZToolBox 的 `data/installed.json`、Z-AgentHub 的 `z_agenthub.json`、手工登记 `registry.json` 和可选扫描目录，不改任何文件。
- **写入**只有一种情况：你在工作台点「接入」或命令行带 `--confirm` 执行 `config apply`；写入前一定先备份，写入用临时文件原子替换。
- 数据目录默认在可执行文件旁的 `data\`：`ui.ini`（呈现中心设置）、`monitor\metrics.csv`（每轮统计）、`monitor\events.log`（运行事件）、`backups\`（备份）、`generated\`（导出片段）、`history.json`（操作记录）、`selftest\`（自检报告）。
- 本工具不会替你改 `z_agenthub.json`，除非你明确点了接入或执行了带 `--confirm` 的命令。

## 7. 常见问题

- **为什么体检要等 30 多秒？** 每个服务都是独立进程，要启动 → 握手 → 列工具再退出；zsd 首次加载模型/索引约 20 秒，属正常。
- **为什么界面只有 5 个按钮？** v1.1.0 把主界面定位为运行状态呈现中心：启动、停止、设置、全屏、关闭；试调/接入/回滚在「设置 → 高级工作台」。
- **某个服务失败了怎么办？** 看表格里的失败原因 → 选中它点「读取工具列表」→ 用「调用选中工具」试一下 → 日志区有完整记录；也可以发给 AI，让它用 `mcphub_health_check` 复查。
- **改完配置 Z-AgentHub 没反应？** 让 Z-AgentHub 重新加载配置（或重启），再试。
- **能接非 Z 系的服务吗？** 可以，用 `add --spec-file=<json>` 手工登记一个标准 stdio MCP 服务即可。
- **支持 Linux/macOS 吗？** 1.x 只发布并实测 Windows x64；源码是纯 Pascal/LCL，其他平台需要自行编译验证。

返回 [README](../README.md) ｜ 命令参数 [CLI.md](CLI.md) ｜ 自举 MCP 工具清单 [MCP_API.md](MCP_API.md) ｜ 架构 [architecture.md](architecture.md)