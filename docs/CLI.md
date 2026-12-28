# Z-MCP Hub CLI 参考（`zmcphub-cli.exe` 1.0.0）

CLI 与桌面工作台、自举 MCP 服务共用服务层 `src/Z.McpHub.Service.pas`，所有命令都支持全局选项，输出默认为人类可读文本，加 `--json` 输出机器可读 JSON（单行）。

## 1. 全局选项

- `--data-dir=<dir>`：数据目录（默认 `<exe 目录>\data`，内含 `registry.json` 手工登记、`backups\`、`generated\`、`selftest\`）。
- `--suite=<dir>`：ZToolBox 套件根目录（覆盖自动探测）。
- `--agenthub-config=<file>`：Z-AgentHub 配置文件路径（覆盖环境变量与自动探测）。
- `--json`：输出 JSON。

路径解析顺序：

1. 命令行选项；
2. 环境变量：`ZTOOLBOX_ROOT`（套件目录）、`Z_AGENTHUB_CONFIG`（Z-AgentHub 配置）、`ZMCPHUB_SCAN_DIRS`（额外的 MCP 服务目录扫描列表，路径分隔符 `;`）；
3. 自动探测：可执行文件上两级目录含 `data\installed.json` → 可执行文件向上 6 级 → 各本机盘符根目录下的 `ZToolBox\data\installed.json` → 套件内 `apps\z-agenthub\z_agenthub.json` 或 `z-agenthub\z_agenthub.json`。

## 2. 命令一览

```
zmcphub-cli <command> [options]

  status                               显示 Hub 状态（版本、协议、数据目录、服务数）
  list                                 列出已发现/已登记服务
  discover                             重新扫描 ZToolBox / Z-AgentHub / 手工登记
  health [--server=id] [--timeout=sec] 对全部或单个服务执行 initialize + tools/list 体检
  tools <server_id>                    列出某服务的工具（名称 / 描述 / inputSchema）
  call <server_id> <tool> [--args={}] [--timeout=sec]
                                       试调某服务的一个工具
  config preview --server=<id> [--client=z-agenthub] [--config=path]
                                       只读预览配置变更（before/after 计数与差异）
  config apply   --server=<id> [--confirm] [--client=z-agenthub] [--config=path]
                                       备份后写入；未带 --confirm 时拒绝写入并返回错误（先 preview 再 confirm）
  config rollback [--client=z-agenthub] [--config=path]
                                       用最近一次备份逐字节还原配置文件
  config history [--client=z-agenthub] 列出备份历史
  export-snippet --server=<id>         导出可直接粘贴的 mcpServers 片段
  add --spec=<json> 或 --spec-file=<path>
                                       手工登记一个 MCP 服务（spec 含 id / command / args 等）
  remove --server=<id>                 移除手工登记的服务
  selftest                             内置自检（见第 5 节）
```

`--client` 目前仅支持默认值 `z-agenthub`（配置适配器按客户端注册，后续可扩展其他客户端）。

## 3. 常用示例

```powershell
# 发现 + 体检（全部服务，30 秒超时）
zmcphub-cli.exe discover --agenthub-config=<Z-AgentHub 配置文件>
zmcphub-cli.exe health --timeout=30 --json

# 查看单个服务工具并试调
zmcphub-cli.exe tools z-iconstudio
zmcphub-cli.exe call z-iconstudio iconstudio_selfcheck --args={}

# 接入 Z-AgentHub：预览 → 确认写入 → 回滚
zmcphub-cli.exe config preview --server=z-iconstudio
zmcphub-cli.exe config apply --server=z-iconstudio --confirm
zmcphub-cli.exe config history
zmcphub-cli.exe config rollback

# 手工登记一个外部 stdio MCP 服务（JSON 作为命令行参数在 Windows 下易被剥引号，推荐用文件）
zmcphub-cli.exe add --spec-file=<spec.json>
zmcphub-cli.exe remove --server=<id>

# 导出配置片段
zmcphub-cli.exe export-snippet --server=zsd-studio
```

`spec.json` 字段：`id`（必填，小写字母/数字/连字符）、`name`、`description`、`transport`（默认 `stdio`）、`command`（stdio 必填）、`args`（字符串数组）、`cwd`、`url`（http 传输）、`env`（对象）、`timeout_s`、`notes`、`risk`（`read` / `write`）。

## 4. 配置写入与备份

- 备份目录：`<data-dir>\backups\`，文件名含客户端名与时间戳；`config history` 列出全部备份。
- `config apply --confirm` 流程：读取原配置 → 修改 `sources.mcp_servers` 数组 → 备份原文件 → 写临时文件并替换 → 记录 `backups\history.json`。
- `config rollback`：取最近一次可用备份，把配置文件还原（脚本端会校验回滚前后哈希与备份一致）。
- 未带 `--confirm` 的 `config apply` 直接返回错误 `apply requires confirm=true (preview first, then confirm)`，不修改文件。

## 5. `selftest` 内容

1. `discover`：扫描并记录发现服务数；
2. `health`：按当前发现结果做抽样/全量体检；
3. `tools/list`：对 `zsd-studio` 拉取工具列表；
4. `tools/call`：调用 `zsd_status` 并校验返回字节数；
5. 配置适配器闭环：在临时目录生成副本配置 → `apply`（带备份）→ `rollback` → 校验哈希还原。

`selftest` 不触碰真实 Z-AgentHub 配置。

## 6. 退出码与输出

- 退出码 `0`：命令成功；非 `0`：参数错误、连接失败或操作失败。
- 文本输出适合终端阅读；`--json` 输出与自举 MCP 工具返回的 JSON 结构一致，可直接被脚本消费。
- CLI 不依赖 LCL，可在无桌面会话（服务/计划任务）下运行。