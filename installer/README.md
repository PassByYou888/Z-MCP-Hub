# Z-MCP Hub 安装说明

## 方式一：解压即用（便携）

1. 下载 `Z-MCP-Hub-1.0.0-win64.zip` 并解压到任意可写目录；
2. 直接运行 `demos\lazarus\Binary\zmcphub-ui.exe`（工作台）或 `zmcphub-cli.exe`（命令行）；
3. `bin\` 下是同三个可执行文件的副本，供安装脚本使用。

首次运行时数据目录（`demos\lazarus\Binary\data\`）会自动创建：`backups\`（配置备份）、`generated\`（导出的配置片段）、`selftest\`（自检临时目录）。

## 方式二：安装到 Z 系套件

以管理员/普通 PowerShell 执行：

```powershell
powershell -File installer\install.ps1 -SuiteRoot "<ZToolBox 套件根目录>"
```

脚本会：

1. 把 `zmcphub-cli.exe`、`zmcphub-mcp.exe`、`zmcphub-ui.exe` 复制到 `<SuiteRoot>\tools\z-mcphub\bin\`；
2. 复制文档与 `docs\`；
3. 调用 `installer\register_tool.ps1` 把 `z-mcphub` 1.0.0 写入 `<SuiteRoot>\data\installed.json`，之后可由 Z-UpdateCenter 统一检查更新。

## 接入 Z-AgentHub

安装后有两种方式接入：

- 图形界面：打开 `zmcphub-ui.exe`，在列表选中 `z-mcphub`（或任意服务），点「接入选中服务到 Z-AgentHub（备份 → 写入）」；
- 命令行：

```powershell
<SuiteRoot>\tools\z-mcphub\bin\zmcphub-cli.exe config preview --server=z-mcphub
<SuiteRoot>\tools\z-mcphub\bin\zmcphub-cli.exe config apply --server=z-mcphub --confirm
```

写入前会自动备份原配置到数据目录 `backups\`；需要撤销时执行 `config rollback`。

## 卸载

1. 若已写入 Z-AgentHub：先执行 `zmcphub-cli.exe config rollback`（或手工从配置移除 `mcpServers`/`sources.mcp_servers` 中的 `z-mcphub` 条目）；
2. 删除 `<SuiteRoot>\tools\z-mcphub\`；
3. 在 `<SuiteRoot>\data\installed.json` 中移除 `z-mcphub` 工具条目（或由 Z-UpdateCenter 卸载时自动处理）。