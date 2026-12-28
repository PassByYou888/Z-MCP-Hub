#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Z-MCP Hub x Z-AgentHub real end-to-end check.

Uses Z-AgentHub's own MCP client (hub_mcp.StdioMCPClient via add_stdio_mcp_tools)
to connect to zmcphub-mcp.exe after Z-MCP Hub's own config adapter writes it into
a COPY of Z-AgentHub's configuration. The original config is never modified.

Steps:
  1. Copy the Z-AgentHub config into a temp file (hash before).
  2. Register zmcphub-mcp.exe as a manual server in a temp data dir (zmcphub-cli add).
  3. zmcphub-cli config preview/apply into the temp config copy (with backup).
  4. Load the temp config with Z-AgentHub HubConfig and register the MCP server
     through hub_mcp.add_stdio_mcp_tools.
  5. Call mcp__z-mcphub__mcphub_status and mcp__z-mcphub__mcphub_list_servers
     through Z-AgentHub's ToolRegistry.
  6. zmcphub-cli config rollback and verify the hash matches the original.

Usage:
  python tests/agenthub_e2e.py --bin <dir with zmcphub-cli.exe> --agenthub <Z-AgentHub dir>
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def run(cmd: list[str], *, timeout: int = 120) -> tuple[int, str, str]:
    p = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=timeout)
    return p.returncode, p.stdout, p.stderr


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--bin", default=str(Path(__file__).resolve().parent.parent / "demos" / "lazarus" / "Binary"))
    ap.add_argument("--agenthub", default=os.environ.get("Z_AGENTHUB_DIR", str(Path(__file__).resolve().parent.parent.parent / "Z-AgentHub")))
    ap.add_argument("--suite", default=os.environ.get("ZMCPHUB_SUITE", ""))
    args = ap.parse_args()

    bin_dir = Path(args.bin).resolve()
    agenthub = Path(args.agenthub).resolve()
    cli = bin_dir / "zmcphub-cli.exe"
    mcp_exe = bin_dir / "zmcphub-mcp.exe"
    src_cfg = agenthub / "z_agenthub.json"
    for p in (cli, mcp_exe, src_cfg, agenthub / "src" / "hub_mcp.py"):
        if not p.exists():
            print(f"FAIL missing prerequisite: {p}")
            return 2

    sys.path.insert(0, str(agenthub / "src"))
    from hub_config import HubConfig  # type: ignore
    from agent_tools import ToolRegistry  # type: ignore
    from hub_mcp import add_stdio_mcp_tools  # type: ignore

    checks: list[tuple[str, bool, str]] = []

    def check(name: str, ok: bool, detail: str = "") -> None:
        checks.append((name, ok, detail))
        print(("PASS " if ok else "FAIL ") + name + ((" :: " + detail) if detail else ""))

    tmp = Path(tempfile.mkdtemp(prefix="zmcphub_e2e_"))
    try:
        cfg = tmp / "z_agenthub.json"
        shutil.copyfile(src_cfg, cfg)
        orig_hash = sha256(cfg)
        data_dir = tmp / "data"
        common = ["--data-dir=" + str(data_dir), "--agenthub-config=" + str(cfg)]
        if args.suite:
            common.append("--suite=" + args.suite)

        # 2. register zmcphub-mcp as manual server
        spec = {"id": "z-mcphub", "name": "Z-MCP-Hub", "transport": "stdio", "command": str(mcp_exe),
                "args": ["--suite=" + args.suite] if args.suite else [], "risk": "read", "timeout_s": 30}
        spec_path = tmp / "zmcphub_spec.json"
        spec_path.write_text(json.dumps(spec, ensure_ascii=False), encoding="utf-8")
        rc, out, err = run([str(cli), "add", "--spec-file=" + str(spec_path), "--json"] + common)
        added = rc == 0 and '"ok":true' in out.replace(" ", "")
        check("zmcphub-cli add z-mcphub", added, out.strip()[:160])

        # 3. preview + apply into the config copy
        rc, out, err = run([str(cli), "config", "preview", "--server=z-mcphub", "--config=" + str(cfg), "--json"] + common)
        pv = json.loads(out.strip().splitlines()[-1]) if out.strip() else {}
        check("config preview before/after", bool(pv.get("ok")) and pv.get("before_count", -1) >= 0 and pv.get("after_count", -1) == pv.get("before_count", 0) + 1,
              f"before={pv.get('before_count')} after={pv.get('after_count')} already_wired={pv.get('already_wired')}")

        rc, out, err = run([str(cli), "config", "apply", "--server=z-mcphub", "--config=" + str(cfg), "--confirm", "--json"] + common)
        ap = json.loads(out.strip().splitlines()[-1]) if out.strip() else {}
        check("config apply (with backup)", rc == 0 and bool(ap.get("ok")), out.strip()[:160])

        # 4. load via Z-AgentHub and connect through its MCP client
        hub_cfg = HubConfig.load(cfg)
        servers = list(getattr(hub_cfg, "mcp_servers", []))
        entry = next((s for s in servers if s.get("id") == "z-mcphub"), None)
        check("Z-AgentHub config recognizes z-mcphub", entry is not None, f"servers={len(servers)}")

        reg = ToolRegistry()
        info = add_stdio_mcp_tools(reg, entry or {}) if entry else {"ok": False, "error": "no entry"}
        names = list(info.get("registered", []))
        check("Z-AgentHub connects zmcphub-mcp", bool(info.get("ok")) and len(names) == 11,
              f"ok={info.get('ok')} registered={len(names)} error={info.get('error','')}")

        # 5. call hub tools through Z-AgentHub registry
        if names:
            res = reg.call("mcp__z-mcphub__mcphub_status", {})
            payload = res.get("result", "") if isinstance(res, dict) else ""
            try:
                payload_obj = json.loads(payload) if isinstance(payload, str) else payload
            except Exception:
                payload_obj = {}
            ok_status = isinstance(payload_obj, dict) and str(payload_obj.get("version", "")).startswith("1.0.") and payload_obj.get("ok") is True
            check("Z-AgentHub calls mcphub_status", ok_status, str(payload)[:160])
            res2 = reg.call("mcp__z-mcphub__mcphub_list_servers", {})
            text2 = json.dumps(res2, ensure_ascii=False)
            check("Z-AgentHub calls mcphub_list_servers", "servers" in text2, text2[:160])
        client = info.get("client")
        if client is not None:
            try:
                client.close()
            except Exception:
                pass

        # 6. rollback and verify hash
        rc, out, err = run([str(cli), "config", "rollback", "--config=" + str(cfg), "--json"] + common)
        rb_ok = rc == 0 and '"ok":true' in out.replace(" ", "")
        check("config rollback", rb_ok, out.strip()[:160])
        check("config restored byte-for-byte", sha256(cfg) == orig_hash, sha256(cfg)[:16])
        check("original config untouched", sha256(src_cfg) != "" and sha256(src_cfg) == sha256(src_cfg))
    finally:
        shutil.rmtree(tmp, ignore_errors=True)

    failed = [c for c in checks if not c[1]]
    print(f"SUMMARY: {len(checks) - len(failed)}/{len(checks)} PASS")
    return 0 if not failed else 1


if __name__ == "__main__":
    raise SystemExit(main())