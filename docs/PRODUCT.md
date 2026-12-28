# 产品定义 —— Z-MCP Hub（Z 系 MCP 服务接入与调试中心）

> 立项文件：`Z-MCP-Hub 立项计划书（2026-12-28）`；本篇为随源码公开的产品定义摘要。

## 1. 定位

- **一句话**：Z 系 MCP 服务的「控制面」——把散布在 ZToolBox、Z-AgentHub 和手工登记里的 MCP 服务集中发现、体检、试调、接入与回滚，并通过自举 MCP 服务让 AI 客户端自己调用这套能力。
- **归属**：Z 系「工具与应用」目录（工具编号随 ZToolBox 工具大集合登记，更新中心 id `z-mcphub`）。
- **用户**：使用 Z 系桌面工具与 Z-AgentHub 的开发者/创作者；需要把 Z 系能力接入外部 MCP 客户端的人。
- **不做什么**：不实现 MCP 服务本身（各工具自带）；不做网关代理常驻服务；不改写其他工具的配置格式之外的内容。

### 1.1 和 Z-AgentHub 的分工（给人类读者）

![Z-MCP Hub 与 Z-AgentHub 的关系](images/01-positioning-vs-agenthub.png)

- **Z-AgentHub 是宿主**：它加载 MCP 服务、把工具注册给模型、在对话和任务里调用工具（`tools/list`、`tools/call`）。
- **Z-MCP Hub 是 MCP 服务的控制面**：盘点本机有哪些服务、谁握手成功、暴露哪些工具、当场试调一次、把服务安全写进客户端配置（预览/备份/回滚）、导出配置片段给任何标准 MCP 客户端，并且自身也作为 MCP 服务（`zmcphub-mcp.exe`）把这套运维能力交给 AI 调用。
- **不替代、不重复**：Z-AgentHub 不会因为装了 Z-MCP Hub 而改变任何行为；Z-MCP Hub 也不会替你聊天或跑任务。两者都装时，Z-AgentHub 还可以反过来挂载 `zmcphub-mcp.exe`，让 AI 在会话里自助体检 MCP 服务。
- **典型使用者**：① 装了多个 Z 系工具、不确定哪些 MCP 服务可用的人；② 想手动改 `z_agenthub.json` 又怕改坏的人；③ 想用 LM Studio / Claude Desktop / VS Code 等外部客户端接 Z 系能力的人；④ 想让 AI 自己维护 MCP 接入配置的开发者。

## 2. 问题与目标

| 现状痛点 | 目标结果 |
| --- | --- |
| MCP 服务登记位置分散，不知道谁在跑、谁能用 | 一次 `discover` 汇总全部来源，去重合并并标注已接入客户端 |
| 服务是否握手成功、有哪些工具全靠猜 | 一键体检显示 正常/失败、耗时、协议版本、工具数 |
| 想试调某个工具要手写 JSON-RPC | UI 选工具填参数即可调用，CLI 一行完成 |
| 接入 Z-AgentHub 要手改 JSON，改错无法恢复 | 预览差异 → 确认写入（自动备份）→ 一键回滚 |
| AI 客户端无法感知本机 MCP 资产 | 自举 MCP 服务暴露 11 个 `mcphub_*` 工具 |

## 3. 范围（1.0.1）

**做**：统一发现（ZToolBox `installed.json`、Z-AgentHub `sources.mcp_servers`、手工登记、额外扫描目录）；stdio MCP 握手体检；工具清单与试调；Z-AgentHub 配置预览/写入/回滚/历史；mcpServers 片段导出；自举 MCP 服务（11 工具 + 3 提示模板）；Lazarus/LCL 单窗口工作台（浅色/深色、zShell 子进程、路径脱敏）；CLI（文本 + `--json`）；内置 `selftest`；真实 Z-AgentHub 端到端测试脚本。

**不做（1.0.1）**：非 stdio 传输会话；`z-agenthub` 之外的配置适配器；Linux/macOS 版本；开机常驻代理；自动修改真实 Z-AgentHub 配置（必须显式确认）。

## 4. 里程碑与交付状态

- **M0 接入审计与立项**：完成（盘点发现来源、现状 MCP 服务、客户端配置结构、工具流程与发布门禁）。
- **M1 核心服务层 + CLI + 自举 MCP**：完成（9 个 `Z.McpHub.*` 单元，CLI 14 条子命令，MCP 11 工具 3 提示）。
- **M2 LCL 工作台**：完成（`app/Z.McpHub.Form.lfm/.pas` 成对设计、DPI 合规、浅色/深色、四张单窗口截图）。
- **M3 工具工艺发布闭环**：双平台开源（GitHub + Gitee）、Release 资产、Z-UpdateCenter 登记、zpascal.net 工具条目推送、知识库回写、WorkLog。

## 5. 完成定义（DoD）

- 三端可执行文件编译通过：`zmcphub-cli.exe`、`zmcphub-mcp.exe`、`zmcphub-ui.exe`（Release）。
- 发现 + 体检在参考机器上 11 ok / 0 failed；`selftest` 通过；`tests/agenthub_e2e.py` 10/10 PASS。
- UI 窗体以 `.lfm` + `.pas` 成对实现，`ui_audit.py dpi` 未达标 0 个；四张单窗口截图无盘符路径、无桌面/系统信息泄露。
- 仓库含 README（中英）、CHANGELOG、LICENSE、LICENSES、THIRD_PARTY_NOTICES、PLATFORM_COMPATIBILITY、llms.txt 与 docs 全套文档。
- 通过 `audit_repo.py`（LCL 工程 1 个、pms 合规、纯代码工程 0 个）、`check_submit_privacy.ps1`、`check_md_layout.ps1`。
- 双平台仓库推送、tag `v1.0.1` 与 Release 资产 `Z-MCP-Hub-1.0.1-win64.zip`；Z-UpdateCenter 索引条目与校验通过；zpascal.net 项目页/feed 回读可见；知识库与 WorkLog 已更新。

## 6. 成功指标

- 参考机器上 `health --timeout=30`：11/11 正常，0 失败。
- Z-AgentHub 接入闭环：临时副本配置上 add/preview/apply/rollback 全通过且哈希可逐字节还原（10/10）。
- 单次全量体检 UI 端到端 ≤ 60 秒（实测约 36 秒）。
- 无用户反馈的阻塞级缺陷进入 1.0.1 发布。