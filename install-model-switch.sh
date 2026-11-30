#!/bin/sh
# 把 clavue.model-switch 装进当前用户的 Cursor、VS Code 和 imux。
# 只下载 https，核对 SHA-256，已经有更高版本时不动。
set -eu
FEED="${MODEL_SWITCH_FEED:-https://raw.githubusercontent.com/mycode699/clavue-public/main/model-switch-feed.json}"
case "$FEED" in
  https://*) ;;
  *) echo "版本清单必须是 https" >&2; exit 1 ;;
esac
export MODEL_SWITCH_FEED="$FEED"
exec python3 - <<'PY'
import hashlib, json, os, shutil, ssl, tempfile, urllib.request, zipfile
from pathlib import Path

feed_url = os.environ["MODEL_SWITCH_FEED"]
home = Path.home()
ctx = ssl.create_default_context()

def fetch(url):
    if not url.startswith("https://"):
        raise SystemExit("只允许 https：" + url)
    req = urllib.request.Request(url, headers={"User-Agent": "clavue-model-switch"})
    with urllib.request.urlopen(req, timeout=30, context=ctx) as resp:
        final = resp.geturl()
        if not final.startswith("https://"):
            raise SystemExit("重定向不是 https")
        data = resp.read(8 * 1024 * 1024 + 1)
    if len(data) > 8 * 1024 * 1024:
        raise SystemExit("文件过大")
    return data

feed = json.loads(fetch(feed_url))
if feed.get("schemaVersion") != 1 or feed.get("extensionId") != "clavue.model-switch":
    raise SystemExit("版本清单不是模型插件")
latest = feed.get("latest") or {}
version = str(latest.get("version") or "")
sha = str(latest.get("sha256") or "").lower()
urls = [latest.get("vsixUrl")] + list(latest.get("mirrorUrls") or [])
if not version or len(sha) != 64:
    raise SystemExit("版本清单缺少版本或校验和")

body = None
for url in urls:
    if not isinstance(url, str) or not url.startswith("https://"):
        continue
    try:
        got = fetch(url)
    except Exception as exc:
        print("下载失败", url, exc)
        continue
    actual = hashlib.sha256(got).hexdigest()
    if actual != sha:
        raise SystemExit("校验和不符")
    body = got
    break
if body is None:
    raise SystemExit("没有下载到安装包")

def parts(text):
    nums = str(text).split(".")
    if len(nums) != 3 or not all(part.isdigit() for part in nums):
        return None
    return tuple(int(part) for part in nums)

want = parts(version)
if want is None:
    raise SystemExit("版本号无法比较")

tmp = Path(tempfile.mkdtemp(prefix="model-switch-"))
try:
    vsix = tmp / "ext.vsix"
    vsix.write_bytes(body)
    unpacked = tmp / "unpacked"
    with zipfile.ZipFile(vsix) as archive:
        archive.extractall(unpacked)
    src = unpacked / "extension"
    if not (src / "package.json").is_file():
        src = unpacked
    pkg = json.loads((src / "package.json").read_text(encoding="utf-8"))
    ident = f"{pkg.get('publisher')}.{pkg.get('name')}".lower()
    if ident != "clavue.model-switch" or str(pkg.get("version")) != version:
        raise SystemExit("安装包内容和清单不一致")

    roots = []
    if os.environ.get("MODEL_SWITCH_INSTALL_ALL") == "1" or (home / "Library" / "Application Support" / "imux").is_dir():
        roots.append(home / "Library" / "Application Support" / "imux" / "vscode-extensions")
    if os.environ.get("MODEL_SWITCH_INSTALL_ALL") == "1" or (home / ".cursor").is_dir():
        roots.append(home / ".cursor" / "extensions")
    if os.environ.get("MODEL_SWITCH_INSTALL_ALL") == "1" or (home / ".vscode").is_dir():
        roots.append(home / ".vscode" / "extensions")
    if not roots:
        raise SystemExit("没有找到 Cursor、VS Code 或 imux")

    def highest(root: Path):
        best = None
        if not root.is_dir():
            return best
        for child in root.iterdir():
            manifest = child / "package.json"
            if not manifest.is_file():
                continue
            try:
                item = json.loads(manifest.read_text(encoding="utf-8"))
            except Exception:
                continue
            if f"{item.get('publisher')}.{item.get('name')}".lower() != "clavue.model-switch":
                continue
            got = parts(item.get("version"))
            if got and (best is None or got > best):
                best = got
        return best

    def remember(root: Path, folder: Path):
        listing = root / "extensions.json"
        if root.name != "extensions":
            return
        data = []
        if listing.exists():
            data = json.loads(listing.read_text(encoding="utf-8"))
            if not isinstance(data, list):
                raise SystemExit(f"{listing} 不是数组，拒绝改写")
        kept = []
        for item in data:
            ident_item = item.get("identifier") if isinstance(item, dict) else None
            if isinstance(ident_item, dict) and ident_item.get("id") == "clavue.model-switch":
                continue
            kept.append(item)
        kept.append({
            "identifier": {"id": "clavue.model-switch"},
            "version": version,
            "location": {"$mid": 1, "path": str(folder), "scheme": "file"},
            "relativeLocation": folder.name,
            "metadata": {"source": "vsix", "pinned": False},
        })
        tmp_list = listing.with_name(f"{listing.name}.{os.getpid()}.tmp")
        with tmp_list.open("w", encoding="utf-8") as handle:
            handle.write(json.dumps(kept, ensure_ascii=False))
            handle.flush()
            os.fsync(handle.fileno())
        tmp_list.replace(listing)

    for root in roots:
        root.mkdir(parents=True, exist_ok=True)
        have = highest(root)
        if have is not None and have >= want:
            print(f"SKIP {root} 已有 {'.'.join(map(str, have))}")
            continue
        dest = root / f"clavue.model-switch-{version}"
        staging = root / f".staging-model-switch-{os.getpid()}"
        backup = root / f".backup-model-switch-{os.getpid()}"
        moved = False
        try:
            if staging.exists():
                shutil.rmtree(staging)
            shutil.copytree(src, staging)
            if dest.exists():
                if backup.exists():
                    shutil.rmtree(backup)
                dest.rename(backup)
                moved = True
            staging.rename(dest)
            moved = False
            remember(root, dest)
            print(f"INSTALLED {dest}")
        finally:
            if staging.exists():
                shutil.rmtree(staging, ignore_errors=True)
            if moved and backup.exists() and not dest.exists():
                backup.rename(dest)
            elif backup.exists():
                shutil.rmtree(backup, ignore_errors=True)
    print(f"OK {version}")
finally:
    shutil.rmtree(tmp, ignore_errors=True)
PY
