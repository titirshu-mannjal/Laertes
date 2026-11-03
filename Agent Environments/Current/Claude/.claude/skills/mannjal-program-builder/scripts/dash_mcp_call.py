#!/usr/bin/env python3
"""Call one Dash MCP tool over HTTP and print its result (stdlib only).

Usage:
  dash_mcp_call.py TOOL '<json args>' [@key=path ...] [--files path[:filename] ...]

  @key=path        put the text of `path` into args[key] (for example @source=udc.exs for put_udc_source)
  --files p[:name] set args["source_files"] = [{filename, source}] from p (put_role, put_action, put_meta_flow)

Environment: DASH_MCP_URL (default https://dash.mannjal.com/mcp) and DASH_MCP_TOKEN (required; never stored here).
Use it to upload large configuration files from disk instead of copying them into a tool call. Reads before writes
and expected_updated_at still apply; the classifier and user approvals still govern writes to shared instances.
Proven during the DA program build (lessons-from-da-program.md section 4).
"""
import json, os, sys, urllib.request

URL = os.environ.get("DASH_MCP_URL", "https://dash.mannjal.com/mcp")


def rpc(method, params, sid=None, id_=1):
    headers = {"Authorization": "Bearer " + os.environ["DASH_MCP_TOKEN"],
               "Content-Type": "application/json", "Accept": "application/json, text/event-stream"}
    if sid:
        headers["Mcp-Session-Id"] = sid
    body = {"jsonrpc": "2.0", "method": method, "params": params}
    if id_ is not None:
        body["id"] = id_
    resp = urllib.request.urlopen(urllib.request.Request(URL, json.dumps(body).encode(), headers), timeout=600)
    raw = resp.read().decode()
    sid = resp.headers.get("Mcp-Session-Id") or sid
    if "data:" in raw:
        raw = [line[5:].strip() for line in raw.splitlines() if line.startswith("data:")][-1]
    return (json.loads(raw) if raw.strip() else None), sid


def call(tool, args):
    _, sid = rpc("initialize", {"protocolVersion": "2025-03-26", "capabilities": {}, "clientInfo": {"name": "dash-mcp-call", "version": "1"}})
    rpc("notifications/initialized", {}, sid, None)
    res, _ = rpc("tools/call", {"name": "dash_tool_call", "arguments": {"name": tool, "arguments": args}}, sid, 2)
    return res


def main(argv):
    tool, args = argv[1], json.loads(argv[2] if len(argv) > 2 and not argv[2].startswith(("@", "--")) else "{}")
    rest = argv[3:] if len(argv) > 2 and not argv[2].startswith(("@", "--")) else argv[2:]
    i = 0
    while i < len(rest):
        a = rest[i]
        if a == "--files":
            path, _, name = rest[i + 1].partition(":")
            args.setdefault("source_files", []).append({"filename": name or os.path.basename(path), "source": open(path).read()})
            i += 2
        elif a.startswith("@"):
            key, path = a[1:].split("=", 1)
            args[key] = open(path).read()
            i += 1
        else:
            raise SystemExit(f"unknown argument {a!r}")
    res = call(tool, args)
    out = res.get("result", res) if isinstance(res, dict) else res
    if isinstance(out, dict) and "content" in out:
        out = "\n".join(c.get("text", "") for c in out["content"])
    print(out if isinstance(out, str) else json.dumps(out, indent=1))


if __name__ == "__main__":
    main(sys.argv)
