#!/bin/sh
# 独立的模型插件已并入 clavue-cs。这个脚本只把它卸掉。
set -eu
python3 - <<'PY'
import json, os, shutil
from pathlib import Path
home = Path.home()
roots = [
    home / ".cursor" / "extensions",
    home / ".vscode" / "extensions",
    home / "Library" / "Application Support" / "imux" / "vscode-extensions",
]
removed = 0
for root in roots:
    if not root.is_dir():
        continue
    listing = root / "extensions.json"
    if listing.is_file():
        data = json.loads(listing.read_text(encoding="utf-8"))
        if isinstance(data, list):
            kept = [item for item in data if not (isinstance(item, dict) and (item.get("identifier") or {}).get("id") == "clavue.model-switch")]
            if len(kept) != len(data):
                tmp = listing.with_name(f"{listing.name}.{os.getpid()}.tmp")
                tmp.write_text(json.dumps(kept, ensure_ascii=False), encoding="utf-8")
                tmp.replace(listing)
    for child in list(root.iterdir()):
        manifest = child / "package.json"
        if not manifest.is_file():
            continue
        try:
            pkg = json.loads(manifest.read_text(encoding="utf-8"))
        except Exception:
            continue
        if f"{pkg.get('publisher')}.{pkg.get('name')}".lower() != "clavue.model-switch":
            continue
        shutil.rmtree(child, ignore_errors=True)
        removed += 1
print(f"已卸掉 {removed} 个独立模型插件。请重载窗口，点 clavue-cs，再点「客户端」。")
PY
