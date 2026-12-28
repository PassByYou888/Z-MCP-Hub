# Z.ImLang 图示字库

`docs/diagrams/08..11` 四张结构与流程图由 **Z.ImLang 图片描述语言**（`*.ims`）生成，中文文字使用由 Z-FontStudio 构建的 `Microsoft_YaHei_UI_28(CORE).zFont`。

字库文件体积较大（约 6.4 MB），不纳入版本库；运行下面的脚本时如果字库缺失会自动生成：

```powershell
$env:ZIMLANG_CLI = '<path-to-_337_ImLangCLI.exe>'
$env:ZFONTSTUDIO_CLI = '<path-to-zfontstudio-cli.exe>'
pwsh scripts/render_imlang_diagrams.ps1
```

字库构建参数：`zfontstudio-cli build "Microsoft YaHei UI" --preset=core-sharp-28 --out=docs/diagrams/fonts --overwrite --json`。

- `08-presentation-center-architecture.png`：主界面六区块信息架构与 5 个操作按钮
- `09-requirement-shift-to-presentation-center.png`：从接入调试台到运行状态呈现中心的需求重定位
- `10-runtime-state-machine.png`：运行状态机、首轮单点语义与数据文件落盘
- `11-center-tool-design-checklist.png`：中心性工具设计 10 问检查单（可复用）
