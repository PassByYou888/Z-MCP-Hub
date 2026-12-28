# 自举 MCP 服务 API（`zmcphub-mcp.exe`）

`zmcphub-mcp.exe` 是一个标准的 stdio MCP 服务（换行分隔的 JSON-RPC 2.0，MCP 协议版本 `2025-06-18`），把 Z-MCP Hub 的全部能力暴露给任意 MCP 客户端。它自身不依赖 UI，可直接由 Z-AgentHub、Claude Desktop 或其它 MCP 客户端以子进程方式启动。

## 1. 启动参数

```
zmcphub-mcp.exe [--data-dir=<dir>] [--suite=<dir>] [--agenthub-config=<file>]
```

未传参数时与 CLI 使用同一套自动解析逻辑（见 [CLI.md](CLI.md) 第 1 节）。

## 2. 协议方法

- `initialize` → 返回 `protocolVersion: 2025-06-18`、`serverInfo: { name: "z-mcphub-mcp", version: "1.0.1" }`、`capabilities: { tools, prompts, resources }`。
- `notifications/initialized`：接受并忽略。
- `ping`：返回空对象。
- `tools/list`：返回 11 个 `mcphub_*` 工具及其 inputSchema。
- `tools/call`：调用指定工具；工具业务失败时返回 `isError: true` 的 content 文本（JSON-RPC 层仍为成功响应）。
- `prompts/list`、`prompts/get`：3 个内置提示模板。
- `resources/list`：当前为空数组（保留位）。

## 3. 工具清单（11 个）

| 工具 | 参数 | 返回 | 说明 |
| --- | --- | --- | --- |
| `mcphub_status` | 无 | JSON | Hub 版本、协议、数据目录、服务数量、时间 |
| `mcphub_list_servers` | 无 | JSON | 全部已发现/已登记服务及健康状态 |
| `mcphub_discover` | 无 | JSON | 重新扫描 ZToolBox / Z-AgentHub / 手工登记 |
| `mcphub_health_check` | `server_id?`、`timeout_s?` | JSON | 全部或单服务握手体检（initialize + tools/list） |
| `mcphub_list_tools` | `server_id`（必填） | JSON | 某服务工具清单（名称、描述、inputSchema） |
| `mcphub_call_tool` | `server_id`、`tool`、`arguments?`、`timeout_s?` | JSON | 试调工具，`arguments` 为 JSON 对象 |
| `mcphub_get_log` | 无 | JSON | 返回 Hub 最近的内存操作日志 |
| `mcphub_config_preview` | `server_id`、`client?`、`config_path?` | JSON | 只读预览客户端配置变更（before/after 与差异） |
| `mcphub_config_apply` | `server_id`、`confirm`、`client?`、`config_path?` | JSON | 备份后写入配置；`confirm` 必须为 `true` |
| `mcphub_config_rollback` | `client?`、`config_path?` | JSON | 用最近备份还原配置 |
| `mcphub_export_snippet` | `server_id`（必填） | JSON | 生成标准 mcpServers 片段并写入 `<data>/generated` |

`client` 缺省为 `z-agenthub`；`config_path` 缺省走路径解析（`--agenthub-config` / `Z_AGENTHUB_CONFIG` / 套件内约定位置）。

### 3.1 典型调用

```json
{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"mcphub_status","arguments":{}}}
{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"mcphub_health_check","arguments":{"server_id":"z-iconstudio","timeout_s":15}}}
{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"mcphub_config_preview","arguments":{"server_id":"z-iconstudio"}}}
{"jsonrpc":"2.0","id":4,"method":"tools/call","params":{"name":"mcphub_config_apply","arguments":{"server_id":"z-iconstudio","confirm":true}}}
```

## 4. 提示模板（prompts）

- `wire_new_server`：引导把一个新发现的 MCP 服务接入客户端（预览 → 确认 → 验证 → 可回滚）。
- `diagnose_server`：针对某服务做体检并给出失败诊断步骤。
- `inventory`：汇总本机全部 MCP 服务与工具清单。

## 5. 在 Z-AgentHub 中使用

1. 把 `zmcphub-mcp.exe` 作为 stdio 服务写入 Z-AgentHub 配置（可用 `zmcphub-cli config apply --server=z-mcphub --confirm`，前提是先把 z-mcphub 登记进 Hub）；
2. Z-AgentHub 启动时通过自身 `hub_mcp.add_stdio_mcp_tools` 连接本服务，并以 `mcp__z-mcphub__<tool>` 名称注册 11 个工具；
3. 之后即可在 Z-AgentHub 会话里让模型直接调用 `mcphub_health_check`、`mcphub_list_tools`、`mcphub_call_tool` 等完成跨服务体检与试调。

端到端验证记录见 [verification.md](verification.md)。