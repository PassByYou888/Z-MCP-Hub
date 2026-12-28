# -*- coding: utf-8 -*-
"""Generate human-facing flow / architecture diagrams for Z-MCP Hub (docs/images/*.png).
Deterministic PIL rendering, 1600x900 @2x supersampled. No external image/AI dependency.
"""
import os
from PIL import Image, ImageDraw, ImageFont

W, H, S = 1600, 900, 2
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "docs", "images")
os.makedirs(OUT, exist_ok=True)

FONT_DIR = os.path.join(os.environ.get("WINDIR", os.environ.get("SystemRoot", "")), "Fonts")
FONT_REG = os.path.join(FONT_DIR, "msyh.ttc")
FONT_BOLD = os.path.join(FONT_DIR, "msyhbd.ttc")

BG = (246, 248, 252)
INK = (15, 23, 42)
SUB = (71, 85, 105)
MUTED = (82, 96, 120)
ACCENT = (67, 56, 202)
ACCENT_SOFT = (224, 231, 255)
GREEN = (21, 128, 61)
GREEN_SOFT = (220, 252, 231)
AMBER = (180, 83, 9)
AMBER_SOFT = (254, 243, 199)
ROSE = (190, 18, 60)
ROSE_SOFT = (255, 228, 230)
BLUE = (29, 78, 216)
BLUE_SOFT = (219, 234, 254)
LINE = (203, 213, 225)
WHITE = (255, 255, 255)
PAGE_BG = (236, 240, 247)


def new_canvas():
    img = Image.new("RGB", (W * S, H * S), BG)
    return img, ImageDraw.Draw(img)


def font(size, bold=False):
    return ImageFont.truetype(FONT_BOLD if bold else FONT_REG, int(size * S))


def rr(d, x, y, w, h, r=16, fill=WHITE, outline=LINE, width=2):
    d.rounded_rectangle([x * S, y * S, (x + w) * S, (y + h) * S], radius=r * S, fill=fill, outline=outline, width=width * S)


def text(d, x, y, s, size=20, color=INK, bold=False, anchor="la"):
    d.text((x * S, y * S), s, font=font(size, bold), fill=color, anchor=anchor)


def wrap(d, x, y, s, maxw, size=18, color=INK, bold=False, lh=1.5, anchor="la"):
    f = font(size, bold)
    lines, cur = [], ""
    for ch in s:
        if ch == "\n":
            lines.append(cur)
            cur = ""
            continue
        if d.textlength(cur + ch, font=f) > maxw * S and cur:
            lines.append(cur)
            cur = ch
        else:
            cur += ch
    if cur:
        lines.append(cur)
    yy = y
    for ln in lines:
        d.text((x * S, yy * S), ln, font=f, fill=color, anchor=anchor)
        yy += size * lh
    return yy


def bullets(d, x, y, items, maxw, size=18, color=INK, gap=8, bullet_color=ACCENT):
    yy = y
    for it in items:
        d.ellipse([(x) * S, (yy + 9) * S, (x + 7) * S, (yy + 16) * S], fill=bullet_color)
        yy = wrap(d, x + 18, yy, it, maxw - 18, size=size, color=color) + gap
    return yy


def arrow(d, p1, p2, color=SUB, width=4, head=14, dashed=False):
    x1, y1 = p1
    x2, y2 = p2
    if dashed:
        dx, dy = x2 - x1, y2 - y1
        dist = max((dx * dx + dy * dy) ** 0.5, 1)
        seg, i = 16, 0
        while i * seg < dist - head:
            a = i * seg / dist
            b = min((i * seg + 9) / dist, (dist - head) / dist)
            d.line([(x1 + dx * a) * S, (y1 + dy * a) * S, (x1 + dx * b) * S, (y1 + dy * b) * S], fill=color, width=width * S)
            i += 2
    else:
        d.line([x1 * S, y1 * S, x2 * S, y2 * S], fill=color, width=width * S)
    # arrow head
    import math
    ang = math.atan2(y2 - y1, x2 - x1)
    a1 = ang + math.radians(152)
    a2 = ang - math.radians(152)
    pts = [(x2 * S, y2 * S),
           ((x2 + head * math.cos(a1)) * S, (y2 + head * math.sin(a1)) * S),
           ((x2 + head * math.cos(a2)) * S, (y2 + head * math.sin(a2)) * S)]
    d.polygon(pts, fill=color)


def elbow_arrow(d, pts, color=SUB, width=4, head=14):
    for i in range(len(pts) - 2):
        d.line([pts[i][0] * S, pts[i][1] * S, pts[i + 1][0] * S, pts[i + 1][1] * S], fill=color, width=width * S)
    arrow(d, pts[-2], pts[-1], color=color, width=width, head=head)


def header(d, title, subtitle):
    rr(d, 60, 44, 8, 52, r=4, fill=ACCENT, outline=ACCENT)
    text(d, 84, 40, title, 36, INK, bold=True)
    text(d, 84, 96, subtitle, 20, SUB)
    d.line([60 * S, 142 * S, 1540 * S, 142 * S], fill=LINE, width=2 * S)


def footer(d, note):
    d.line([60 * S, 846 * S, 1540 * S, 846 * S], fill=LINE, width=1 * S)
    text(d, 60, 858, note, 16, MUTED)


def card(d, x, y, w, h, title=None, subtitle=None, fill=WHITE, outline=LINE, title_color=INK, badge=None, badge_fill=ACCENT_SOFT, badge_color=ACCENT, bw=2):
    rr(d, x, y, w, h, r=18, fill=fill, outline=outline, width=bw)
    ty = y + 20
    if badge:
        f = font(15, True)
        tw = d.textlength(badge, font=f) / S + 22
        rr(d, x + w - tw - 16, y + 16, tw, 28, r=14, fill=badge_fill, outline=badge_fill)
        text(d, x + w - tw - 16 + tw / 2, y + 30, badge, 15, badge_color, bold=True, anchor="mm")
    if title:
        text(d, x + 22, ty, title, 24, title_color, bold=True)
        ty += 40
    if subtitle:
        text(d, x + 22, ty, subtitle, 17, SUB)
        ty += 30
    return ty


def save(img, name):
    out = img.resize((W, H), Image.LANCZOS)
    path = os.path.join(OUT, name)
    out.save(path, "PNG", optimize=True)
    print("wrote", path, os.path.getsize(path))


# ---------------------------------------------------------------- 1 positioning
def d1():
    img, d = new_canvas()
    header(d, "一图看懂：Z-MCP Hub 和 Z-AgentHub 是什么关系",
           "Z-AgentHub 用 MCP 工具干活；Z-MCP Hub 管 MCP 服务本身——发现、体检、试调与安全接入，不替代 Z-AgentHub")
    # top-left Z-AgentHub
    ty = card(d, 60, 185, 470, 270, "Z-AgentHub", "智能体后台 / 调度中心（宿主）", badge="使用工具", badge_fill=BLUE_SOFT, badge_color=BLUE)
    bullets(d, 82, ty, ["对话、任务调度、模型调用", "按配置加载 MCP 服务", "通过 MCP 协议调用服务暴露的工具"], 420, 18)
    # top-right services
    ty = card(d, 1070, 185, 470, 270, "11 个 Z 系 MCP 服务", "各自暴露工具（共 113 个）", badge="提供工具", badge_fill=GREEN_SOFT, badge_color=GREEN)
    wrap(d, 1092, ty, "zsd-studio · z-imlang · z-fontstudio\nz-fontbuilder · z-iconstudio · z-updatecenter\nzsearch · zwiki · zsd · ztts · zasr", 426, 18, SUB, lh=1.55)
    # direct arrow A -> C
    arrow(d, (530, 320), (1070, 320), color=BLUE, width=5, head=16)
    text(d, 800, 270, "调用工具干活（tools/list · tools/call）", 20, BLUE, bold=True, anchor="ma")
    text(d, 800, 340, "Z-AgentHub 消费 MCP 工具；不负责帮你盘点服务健康状况", 16, SUB, anchor="ma")
    # captions under top cards
    text(d, 60, 464, "可选：挂载自举 MCP，AI 在会话里自助体检 / 接入", 16, ACCENT, bold=True)
    text(d, 1070, 464, "Z-MCP Hub 对它做：体检 · 读清单 · 试调", 16, ACCENT, bold=True)
    # center B
    rr(d, 330, 502, 940, 318, r=22, fill=(250, 250, 255), outline=ACCENT, width=3)
    text(d, 360, 520, "Z-MCP Hub（本工具）", 30, ACCENT, bold=True)
    text(d, 360, 566, "MCP 服务控制面 —— 管「服务能不能用、暴露什么、怎么安全接进去」", 19, SUB)
    items = [
        ("发现", "合并 4 类来源并去重"),
        ("体检", "initialize + tools/list，看延迟与工具数"),
        ("试调", "列工具清单，填 JSON 参数直接调"),
        ("接入", "预览 → 备份 → 写入 → 一键回滚"),
        ("导出", "生成 mcpServers 配置片段"),
        ("自举 MCP", "11 个 mcphub_* 工具，AI 可自助排障"),
    ]
    for i, (k, v) in enumerate(items):
        col = i % 2
        row = i // 2
        bx = 360 + col * 450
        by = 614 + row * 56
        rr(d, bx, by, 84, 36, r=10, fill=ACCENT_SOFT, outline=ACCENT_SOFT)
        text(d, bx + 42, by + 18, k, 16, ACCENT, bold=True, anchor="mm")
        text(d, bx + 96, by + 8, v, 16, INK)
    footer(d, "一句话：Z-AgentHub 管「让 AI 干活」，Z-MCP Hub 管「MCP 服务本身」。导出的 mcpServers 片段同样适用于 LM Studio / Claude Desktop / VS Code。")
    save(img, "01-positioning-vs-agenthub.png")

# ---------------------------------------------------------------- 2 architecture
def d2():
    img, d = new_canvas()
    header(d, "系统架构：一套服务层，三个入口，一份数据目录",
           "桌面工作台、命令行、自举 MCP 都只是薄宿主；核心逻辑只在 src/Z.McpHub.*.pas，避免三端行为漂移")
    hosts = [
        ("桌面运行呈现中心", "zmcphub-ui.exe", "LCL 宿主 + Z.DrawEngine 画布 · 浅色 / 深色大屏", ACCENT_SOFT, ACCENT),
        ("命令行", "zmcphub-cli.exe", "14 条子命令 · 全部支持 --json 输出", BLUE_SOFT, BLUE),
        ("自举 MCP 服务", "zmcphub-mcp.exe", "stdio · 11 个 mcphub_* 工具 · 3 个提示模板", GREEN_SOFT, GREEN),
    ]
    ys = [186, 356, 526]
    for (t, exe, desc, bf, bc), y in zip(hosts, ys):
        rr(d, 60, y, 410, 142, r=18, fill=WHITE, outline=LINE, width=2)
        text(d, 82, y + 18, t, 22, bc, bold=True)
        text(d, 82, y + 54, exe, 19, INK, bold=True)
        wrap(d, 82, y + 90, desc, 370, 16, SUB)
    # arrows hosts -> service
    for y in ys:
        arrow(d, (470, y + 71), (600, 415 if y != ys[1] else y + 71), color=SUB, width=3, head=12)
    # service layer
    rr(d, 600, 186, 470, 482, r=20, fill=(250, 250, 255), outline=ACCENT, width=3)
    text(d, 622, 204, "统一服务层", 24, ACCENT, bold=True)
    text(d, 622, 242, "src/Z.McpHub.*.pas（9 个单元）", 16, SUB)
    mods = [
        ("Service", "统一门面：status / discover / health / tools / call / config / export"),
        ("Store", "4 类来源发现、去重合并、wired_clients、套件目录探测"),
        ("Client", "stdio MCP 客户端：initialize → tools/list → tools/call"),
        ("Config", "Z-AgentHub 适配器：preview / apply（先备份）/ rollback / history"),
        ("SelfMCP", "自举 MCP：tools + prompts + ping 协议实现"),
        ("Json · Types · Theme · Cli", "自写 JSON、公共类型、主题 token、参数解析"),
    ]
    yy = 272
    for m, ds in mods:
        rr(d, 622, yy, 426, 50, r=10, fill=WHITE, outline=LINE, width=1)
        text(d, 636, yy + 5, m, 16, INK, bold=True)
        text(d, 636, yy + 26, ds, 13, SUB)
        yy += 56
    text(d, 622, 622, "UI 直连统一服务层；高级工作台与 CLI / MCP 同源", 15, ACCENT, bold=True)
    # right column
    ty = card(d, 1120, 186, 420, 232, "数据来源（只读发现）", None, badge="只读", badge_fill=GREEN_SOFT, badge_color=GREEN)
    bullets(d, 1142, ty, ["ZToolBox 的 data/installed.json", "Z-AgentHub 配置的 sources.mcp_servers",
                          "手工登记 registry.json", "环境变量 ZTOOLBOX_ROOT / Z_AGENTAHUB_CONFIG"], 372, 15, gap=4)
    ty = card(d, 1120, 436, 420, 232, "写入与留存（先备份）", None, badge="可回滚", badge_fill=AMBER_SOFT, badge_color=AMBER)
    bullets(d, 1142, ty, ["data/backups/<client>-<时间戳>.json", "data/history.json 与 data/monitor/（metrics.csv、events.log）",
                          "data/generated/（导出的片段）", "data/selftest/ 与 data/ui.ini（呈现中心设置）"], 380, 15, gap=4)
    # arrows
    arrow(d, (1070, 290), (1120, 290), color=GREEN, width=4, head=12)
    text(d, 1078, 258, "读", 15, GREEN, bold=True, anchor="ma")
    arrow(d, (1120, 552), (1070, 552), color=AMBER, width=4, head=12)
    text(d, 1078, 560, "写", 15, AMBER, bold=True, anchor="ma")
    wrap(d, 1120, 686, "对外输出：写入 Z-AgentHub 配置 / 导出 mcpServers 片段 / 交给 Z-AgentHub 或任意标准 MCP 客户端使用", 420, 15, SUB, lh=1.5)
    footer(d, "所有界面与日志中的本机路径统一经 MaskPaths 脱敏为 <ZToolBox> / <Z-AgentHub> / <data>，不暴露盘符。")
    save(img, "02-architecture.png")


# ---------------------------------------------------------------- 3 everyday workflow
def d3():
    img, d = new_canvas()
    header(d, "日常用法 ①　盯住本机所有 MCP 服务：运行呈现中心 5 步看清",
           "把 zmcphub-ui 放到一块显示器上：开始监测后看 KPI、服务矩阵、健康环图、延迟趋势与事件流")
    steps = [
        ("1", "打开运行呈现中心", "双击 zmcphub-ui.exe\n自动发现 11 个服务", ACCENT_SOFT, ACCENT),
        ("2", "点「开始监测」(F5)", "逐服务 initialize +\ntools/list，约 35 秒一轮", GREEN_SOFT, GREEN),
        ("3", "看运行大屏", "KPI / 矩阵 / 环图 /\n延迟趋势 / 事件流", BLUE_SOFT, BLUE),
        ("4", "选中服务看详情", "点卡片或按左右键\n看来源、延迟、入口与错误", AMBER_SOFT, AMBER),
        ("5", "需要试调时", "设置(F8) → 高级工作台\n工具清单 / 试调 / 接入 / 回滚", ACCENT_SOFT, ACCENT),
    ]
    x0, gap, bw, bh, y = 60, 22, 282, 250, 190
    for i, (n, t, ds, bf, bc) in enumerate(steps):
        x = x0 + i * (bw + gap)
        rr(d, x, y, bw, bh, r=18, fill=WHITE, outline=LINE, width=2)
        d.ellipse([(x + 20) * S, (y + 20) * S, (x + 66) * S, (y + 66) * S], fill=bf)
        text(d, x + 43, y + 42, n, 24, bc, bold=True, anchor="mm")
        text(d, x + 80, y + 30, t, 20, INK, bold=True)
        wrap(d, x + 22, y + 92, ds, bw - 44, 17, SUB, lh=1.55)
        if i < len(steps) - 1:
            arrow(d, (x + bw + 2, y + bh / 2), (x + bw + gap - 2, y + bh / 2), color=SUB, width=4, head=12)
    # lower left: sample output card
    rr(d, 60, 486, 760, 320, r=18, fill=(17, 26, 46), outline=(38, 54, 84), width=2)
    text(d, 84, 502, "体检输出示例（CLI --json 的表格视图）", 18, (230, 238, 249), bold=True)
    rows = [
        "服务                 状态    耗时      工具数",
        "zsd-studio           ok      5703 ms   6",
        "z-imlang             ok       468 ms   14",
        "z-fontstudio         ok       563 ms   11",
        "z-iconstudio         ok       375 ms   19",
        "zwiki                ok      1281 ms   30",
        "zsd                  ok     19656 ms   6",
        "… 共 11 个服务       11 ok / 0 failed    合计 113 个工具",
    ]
    yy = 544
    for i, r in enumerate(rows):
        col = (148, 163, 184) if i == 0 else ((134, 239, 172) if " ok " in r or "11 ok" in r else (230, 238, 249))
        text(d, 86, yy, r, 16, col)
        yy += 32
    # lower right: notes
    rr(d, 850, 486, 690, 320, r=18, fill=WHITE, outline=LINE, width=2)
    text(d, 874, 506, "使用时要知道的几件事", 21, INK, bold=True)
    bullets(d, 874, 556, [
        "健康检查按服务逐个握手，首次全量约 35 秒；zsd 首次加载约 20 秒，属于正常现象",
        "耗时操作都在后台线程跑，界面不会卡死；按钮会禁用直到完成",
        "体检结果、工具清单、试调结果都能在大屏、CLI、自举 MCP 三处得到一致结果",
        "遇到异常：先看事件流与详情底部错误，再进「高级工作台」试调该服务工具定位",
    ], 640, 17, gap=10)
    footer(d, "点击路径：开始监测(F5) → 选卡片看详情 → 设置(F8) 换主题/间隔 → 高级工作台(F8 进入) → 读取工具列表 → 调用选中工具。")
    save(img, "03-workflow-inspect-troubleshoot.png")


# ---------------------------------------------------------------- 4 safe wiring workflow
def d4():
    img, d = new_canvas()
    header(d, "日常用法 ②　把服务安全接入 Z-AgentHub：预览 → 备份 → 写入 → 可回滚",
           "改配置不再是「手改 JSON 赌运气」：不确认不写、写前必留备份、后悔一键还原")
    # top chain
    bx = [60, 360, 660, 960, 1260]
    bw, bh, by = 250, 170, 196
    tops = [
        ("选择服务", "在列表里选中一个服务\n例如 z-iconstudio\n或 z-mcphub", ACCENT_SOFT, ACCENT),
        ("预览（只读）", "config preview：\n显示前后条目数与差异，\n不改文件", BLUE_SOFT, BLUE),
        ("确认写入？", "必须显式确认：\nUI 点「接入选中服务」\nCLI 带 --confirm", AMBER_SOFT, AMBER),
        ("自动备份", "先写 backups/\n<client>-<时间戳>.json\n原文件原样留存", GREEN_SOFT, GREEN),
        ("原子写入并生效", "写入 z_agenthub.json\n的 sources.mcp_servers\nZ-AgentHub 重载后生效", GREEN_SOFT, GREEN),
    ]
    for i, (t, ds, bf, bc) in enumerate(tops):
        x = bx[i]
        if t == "确认写入？":
            # diamond-ish emphasis: card with amber border + decision marker
            rr(d, x, by, bw, bh, r=18, fill=WHITE, outline=AMBER, width=3)
            text(d, x + bw / 2, by + 22, "确认写入？", 23, AMBER, bold=True, anchor="ma")
            wrap(d, x + bw / 2, by + 62, ds, bw - 32, 16, SUB, lh=1.5, anchor="ma")
        else:
            rr(d, x, by, bw, bh, r=18, fill=WHITE, outline=LINE, width=2)
            d.rectangle([x * S, (by + 18) * S, (x + 8) * S, (by + bh - 18) * S], fill=bc)
            text(d, x + 24, by + 18, t, 21, INK, bold=True)
            wrap(d, x + 24, by + 62, ds, bw - 40, 16, SUB, lh=1.55)
        if i < len(tops) - 1:
            arrow(d, (x + bw + 2, by + bh / 2), (bx[i + 1] - 2, by + bh / 2), color=SUB, width=4, head=12)
    # "no" branch from confirmation to nothing-changed
    rr(d, 660, 410, 250, 120, r=14, fill=PAGE_BG, outline=LINE, width=2)
    text(d, 785, 430, "不写入，什么也不改", 18, SUB, bold=True, anchor="ma")
    text(d, 785, 468, "预览随便看；\n不想接就退出", 15, SUB, anchor="ma")
    arrow(d, (785, 366), (785, 410), color=MUTED, width=3, head=12)
    text(d, 800, 376, "选「否」", 15, MUTED)

    # rollback band
    rr(d, 60, 580, 760, 226, r=18, fill=WHITE, outline=ROSE_SOFT, width=2)
    text(d, 84, 598, "后悔了？一键回滚", 22, ROSE, bold=True)
    body = ("config rollback 取最近一次备份，逐字节还原 z_agenthub.json，并校验哈希一致。\n"
            "UI 按钮：「回滚最近一次接入」；CLI：zmcphub-cli config rollback --client=z-agenthub\n"
            "config history 可查看每一次预览、写入、回滚的时间、备份文件与服务 id。")
    wrap(d, 84, 646, body, 710, 17, SUB, lh=1.65)
    # arrow from atomic write down to rollback (curved elbow)
    elbow_arrow(d, [(1385, 366), (1385, 520), (820, 520), (820, 580)], color=ROSE, width=4, head=14)
    text(d, 1100, 492, "写入后任何时刻可回滚", 16, ROSE, bold=True, anchor="ma")

    # right: other clients export
    rr(d, 850, 580, 690, 226, r=18, fill=WHITE, outline=LINE, width=2)
    text(d, 874, 598, "不只给 Z-AgentHub 用：导出标准片段", 21, INK, bold=True)
    wrap(d, 874, 646, "导出 mcpServers 片段（JSON），粘贴到 LM Studio、\nClaude Desktop、VS Code 或其他标准 MCP 客户端即可接入；\nZ-MCP Hub 不锁死任何后台，也不绑定我们自己的客户端。", 640, 17, SUB, lh=1.75)
    footer(d, "安全底线：apply 不带 confirm 直接报错拒绝；所有写入先备份后原子替换；已用真实 Z-AgentHub 端到端验证 10/10 通过。")
    save(img, "04-workflow-safe-wiring.png")


# ---------------------------------------------------------------- 5 data sources / data dir
def d5():
    img, d = new_canvas()
    header(d, "数据从哪来、写到哪去：4 类发现来源 + 1 份数据目录",
           "发现阶段只读，不改任何源文件；需要写入时只经由「配置适配器」走备份 + 回滚流程")
    srcs = [
        ("ZToolBox 已安装清单", "data/installed.json", "已安装的 Z 系工具自带的 MCP 服务，视为权威安装来源", ACCENT_SOFT, ACCENT),
        ("Z-AgentHub 配置", "z_agenthub.json 的 sources.mcp_servers", "已接入客户端的服务，同时用于标记 wired_clients", BLUE_SOFT, BLUE),
        ("手工登记", "registry.json（add --spec / --spec-file）", "外部或实验中的 MCP 服务，手工加一条即可管理", GREEN_SOFT, GREEN),
        ("额外扫描目录", "环境变量 ZMCPHUB_SCAN_DIRS", "可选：扫描额外目录里的 MCP 服务声明", AMBER_SOFT, AMBER),
    ]
    ys = [184, 332, 480, 628]
    for (t, sub, ds, bf, bc), y in zip(srcs, ys):
        rr(d, 60, y, 470, 126, r=16, fill=WHITE, outline=LINE, width=2)
        d.rectangle([60 * S, (y + 16) * S, 68 * S, (y + 110) * S], fill=bc)
        text(d, 86, y + 12, t, 20, INK, bold=True)
        text(d, 86, y + 44, sub, 15, bc, bold=True)
        wrap(d, 86, y + 76, ds, 420, 15, SUB, lh=1.4)
        arrow(d, (530, y + 63), (610, 440), color=SUB, width=3, head=12)
    # merge box
    rr(d, 610, 184, 380, 570, r=20, fill=(250, 250, 255), outline=ACCENT, width=3)
    text(d, 632, 202, "去重合并", 26, ACCENT, bold=True)
    text(d, 632, 244, "Store.Discover", 16, SUB)
    bullets(d, 632, 288, [
        "按服务 id / 命令去重",
        "同名 stdio 服务合并为一条",
        "多来源命中则合并来源字段",
        "标记已接入客户端（wired_clients）",
        "发现全过程只读、不改源文件",
        "套件目录按「参数 → 相对位置 → 环境变量 → 本机扫描」解析，无硬编码盘符",
    ], 336, 16, gap=10)
    # right result
    rr(d, 1040, 184, 500, 370, r=20, fill=WHITE, outline=LINE, width=2)
    text(d, 1064, 202, "合并后的服务视图（示例）", 22, INK, bold=True)
    text(d, 1064, 240, "11 个服务 · 合计 113 个工具（实测）", 16, GREEN, bold=True)
    names = ["zsd-studio", "z-imlang", "z-fontstudio", "z-fontbuilder", "z-iconstudio", "z-updatecenter", "zsearch", "zwiki", "zsd", "ztts", "zasr"]
    for i, n in enumerate(names):
        col, row = i // 6, i % 6
        x = 1064 + col * 225
        y = 282 + row * 42
        rr(d, x, y, 205, 32, r=10, fill=(248, 250, 252), outline=LINE, width=1)
        text(d, x + 12, y + 6, n, 15, INK)
    # data dir card
    rr(d, 1040, 574, 500, 232, r=20, fill=WHITE, outline=LINE, width=2)
    text(d, 1064, 592, "数据目录（默认在 exe 同目录 data\\）", 20, INK, bold=True)
    for i, (k, v) in enumerate([("backups\\", "写入前的配置备份"), ("generated\\", "导出的 mcpServers 片段"),
                                ("history.json", "预览 / 写入 / 回滚审计记录"), ("selftest\\", "自检报告")]):
        y = 640 + i * 39
        text(d, 1064, y, k, 16, ACCENT, bold=True)
        text(d, 1220, y, v, 16, SUB)
    footer(d, "界面和日志里不显示真实盘符：统一脱敏成 <ZToolBox> / <Z-AgentHub> / <data>。")
    save(img, "05-data-sources-and-storage.png")


# ---------------------------------------------------------------- 6 choose entry
def d6():
    img, d = new_canvas()
    header(d, "我该用哪个入口？三个入口，同一套能力、同一份数据",
           "不用背命令：挑一个最顺手的入口开始，另外两个随时可用、结果一致")
    cards = [
        ("桌面运行呈现中心", "zmcphub-ui.exe", ACCENT_SOFT, ACCENT, "适合：一块显示器长跑监视服务运行状态，偶尔操作", [
            "大屏：KPI / 服务矩阵 / 健康环图 / 延迟趋势 / 事件流",
            "按钮：开始监测、停止监测、设置、大屏、关闭",
            "双主题：浅色 Flux Workbench / 深色监控大屏",
            "全屏 F11 长跑监视；左右键切换服务",
            "高级工作台：工具清单、试调、接入、回滚",
        ], "点击路径：开始监测(F5) → 点服务卡片 → 设置(F8) → 高级工作台"),
        ("命令行 CLI", "zmcphub-cli.exe", BLUE_SOFT, BLUE, "适合：写脚本、批量操作、接 CI / 自动化", [
            "14 条子命令，全部支持 --json",
            "status / discover / health / tools / call",
            "config preview / apply --confirm / rollback",
            "export-snippet / add / remove / selftest",
            "退出码：成功 0，失败非 0",
        ], "示例：zmcphub-cli.exe health --timeout=30 --json"),
        ("自举 MCP 服务", "zmcphub-mcp.exe", GREEN_SOFT, GREEN, "适合：让 AI 在代理会话里自助体检 / 接入", [
            "标准 stdio MCP 服务（协议 2025-06-18）",
            "11 个 mcphub_* 工具，覆盖体检/试调/配置",
            "3 个提示模板：接入 / 诊断 / 盘点",
            "可挂到 Z-AgentHub，也可挂任意 MCP 客户端",
            "已在 Z-AgentHub 端到端验证 10/10 通过",
        ], "接入方式：在客户端配置 command 指向 zmcphub-mcp.exe"),
    ]
    x0, gap, cw, ch, y = 60, 26, 486, 600, 178
    for i, (t, exe, bf, bc, fit, items, note) in enumerate(cards):
        x = x0 + i * (cw + gap)
        rr(d, x, y, cw, ch, r=20, fill=WHITE, outline=LINE, width=2)
        rr(d, x + 24, y + 22, cw - 48, 82, r=14, fill=bf, outline=bf)
        text(d, x + 42, y + 32, t, 24, bc, bold=True)
        text(d, x + 42, y + 68, exe, 18, INK, bold=True)
        yy = wrap(d, x + 26, y + 124, fit, cw - 52, 17, INK, bold=True, lh=1.45)
        yy = bullets(d, x + 26, yy + 14, items, cw - 52, 16, gap=8)
        d.line([(x + 26) * S, (y + ch - 76) * S, (x + cw - 26) * S, (y + ch - 76) * S], fill=LINE, width=1 * S)
        wrap(d, x + 26, y + ch - 62, note, cw - 52, 15, SUB, lh=1.45)
    footer(d, "三者共用 src/Z.McpHub.* 服务层和同一份 data 目录；桌面端主界面是 Z.DrawEngine 大屏，旧三栏调试台作为「高级工作台」保留。")
    save(img, "06-choose-entry.png")


def d7():
    img, d = new_canvas()
    header(d, "运行呈现中心（v1.1.0）：巡检数据怎么流到大屏上",
           "操作很少（开始 / 停止 / 设置 / 大屏 / 关闭），重点是让用户把它放在显示器上持续看运行状态")
    # left column: sources
    ty = card(d, 60, 186, 330, 190, "服务来源", "ZToolBox / Z-AgentHub", badge="只读发现", badge_fill=GREEN_SOFT, badge_color=GREEN)
    bullets(d, 82, ty, ["11 个 MCP 服务", "113 个工具（实测）", "可附加 --suite / --agenthub-config"], 286, 16, gap=6)
    ty = card(d, 60, 402, 330, 220, "巡检线程", "TMonitorRoundThread", badge="后台不卡 UI", badge_fill=BLUE_SOFT, badge_color=BLUE)
    bullets(d, 82, ty, ["按服务逐个 HealthCheck(initialize + tools/list)", "记录 ok/fail、延迟 ms、工具数", "每轮结束汇总平均 / 最大延迟、总耗时"], 286, 15, gap=6)
    arrow(d, (225, 376), (225, 402), color=SUB, width=4, head=12)

    # middle: data + board
    ty = card(d, 440, 186, 420, 372, "运行大屏 Board", "TZMcpHubBoard（Z.DrawEngine 自绘）", badge="核心画面", badge_fill=ACCENT_SOFT, badge_color=ACCENT)
    bullets(d, 462, ty, ["顶部：品牌 / 时钟 / 状态胶囊 / 运行元信息",
                         "6 张 KPI：在线、异常、平均延迟、工具总数、成功率、运行时长",
                         "服务矩阵：状态点、延迟、来源、工具数、sparkline",
                         "健康环图 + 延迟趋势折线图（平均 / 最大）",
                         "选中服务详情：来源、延迟、工具数、入口、错误",
                         "运行事件流：最近巡检事件与设置变更"],
           372, 14, gap=4)
    arrow(d, (390, 290), (440, 290), color=SUB, width=4, head=12)
    arrow(d, (390, 500), (440, 420), color=SUB, width=4, head=12)

    ty = card(d, 440, 578, 420, 226, "持久化与回放", "data\\ 目录", badge="重启可续看", badge_fill=AMBER_SOFT, badge_color=AMBER)
    bullets(d, 462, ty, ["ui.ini：主题 / 间隔 / 自动开始 / 启动全屏",
                         "metrics.csv：每轮时间、正常数、平均 / 最大延迟、耗时",
                         "events.log：逐服务与每轮事件",
                         "启动时回放最近 24 轮趋势与最近 30 条事件"], 372, 14, gap=4)
    arrow(d, (650, 558), (650, 578), color=AMBER, width=3, head=12)
    arrow(d, (860, 690), (1010, 690), color=SUB, width=3, head=12)

    # right: presentation surfaces
    ty = card(d, 1010, 186, 530, 270, "呈现层", "浅色 Flux Workbench / 深色监控大屏", badge="双主题", badge_fill=ACCENT_SOFT, badge_color=ACCENT)
    bullets(d, 1032, ty, ["LCL 宿主窗体（.lfm + .pas）托管画布与定时器",
                          "Z.DrawEngine + Z-Chart 风格 token 负责自绘",
                          "TUIButton 仅保留 5 个按钮：开始 / 停止 / 设置 / 大屏 / 关闭",
                          "F5 开始 · F6 停止 · F8 设置 · F11 全屏 · Esc 退出全屏 · 左右键切换",
                          "窗口最小 1180×760；全屏适合长跑监视"], 486, 15, gap=6)
    arrow(d, (860, 330), (1010, 330), color=ACCENT, width=4, head=12)

    ty = card(d, 1010, 486, 530, 256, "人类怎么用它", "大屏监视 + 少量操作", badge="拿个显示器跑", badge_fill=GREEN_SOFT, badge_color=GREEN)
    bullets(d, 1032, ty, ["打开即自动发现服务；点「开始监测」开始周期巡检",
                          "盯着矩阵 / 环图 / 趋势 / 事件流看谁异常、谁变慢",
                          "点卡片切换右侧详情；左右键也能切换",
                          "设置里只改主题、间隔、自动开始、启动全屏",
                          "需要试调 / 接入 / 回滚时，从「设置 → 高级工作台」进入旧三栏调试台"], 486, 15, gap=6)
    footer(d, "截图：zmcphub-ui-main.png（浅色待机）· zmcphub-ui-monitoring.png（运行两轮）· zmcphub-ui-dark.png（深色大屏）· zmcphub-ui-settings.png（设置）")
    save(img, "07-runtime-presentation-center.png")


if __name__ == "__main__":
    d1(); d2(); d3(); d4(); d5(); d6(); d7()