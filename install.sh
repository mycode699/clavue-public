#!/usr/bin/env bash
# clavue-v1 installer — public GitHub first, npm fallback (no auth required)
#
# One-liner (install.sh resolves the highest v1.* on clavue-public; it never
# trusts /releases/latest, which may still be a v8 tag):
#
#   curl -fsSL https://raw.githubusercontent.com/mycode699/clavue-public/main/install.sh | bash
#
# Pin a version:
#
#   curl -fsSL https://github.com/mycode699/clavue-public/releases/download/v1.43.0/install.sh | bash -s -- 1.43.0
#
# Force npm:
#
#   CLAVUE_INSTALL_SOURCE=npm bash install.sh
#
# Env:
#   CLAVUE_INSTALL_SOURCE=github|npm   (default: github)
#   CLAVUE_PACKAGE                    (default: clavue-v1)
#   CLAVUE_VERSION / $1               (default: latest → highest public v1.*)
#
set -euo pipefail

PACKAGE="${CLAVUE_PACKAGE:-clavue-v1}"
VERSION_INPUT="${1:-${CLAVUE_VERSION:-latest}}"
PUBLIC_REPO="${CLAVUE_PUBLIC_REPO:-mycode699/clavue-public}"
PUBLIC_API="https://api.github.com/repos/${PUBLIC_REPO}/releases"
PUBLIC_DOWNLOAD_BASE="https://github.com/${PUBLIC_REPO}/releases/download"
FEED_URL="https://www.clavue.com/tui/feed.json"
INSTALL_SOURCE="${CLAVUE_INSTALL_SOURCE:-github}"

# Terminal palette (respects NO_COLOR, Apple_Terminal, and non-TTY stdout cleanly)
USE_COLOR=0
USE_TRUECOLOR=""
if [[ -t 1 && -z "${NO_COLOR:-}" && "${TERM:-}" != "dumb" ]]; then
  USE_COLOR=1
  USE_TRUECOLOR=0
  if [[ "${TERM_PROGRAM:-}" != "Apple_Terminal" ]]; then
    if [[ "${COLORTERM:-}" == *truecolor* || "${COLORTERM:-}" == *24bit* || -n "${WT_SESSION:-}" ]]; then
      USE_TRUECOLOR=1
    elif [[ "${TERM_PROGRAM:-}" == "iTerm.app" || "${TERM_PROGRAM:-}" == "WezTerm" || "${TERM_PROGRAM:-}" == "ghostty" || "${TERM_PROGRAM:-}" == "vscode" || "${TERM_PROGRAM:-}" == "WarpTerminal" || "${TERM_PROGRAM:-}" == "Alacritty" || "${TERM_PROGRAM:-}" == "Tabby" || "${TERM_PROGRAM:-}" == "Hyper" ]]; then
      USE_TRUECOLOR=1
    elif [[ "${TERM:-}" == *direct* || "${TERM:-}" == *kitty* || "${TERM:-}" == *ghostty* || "${TERM:-}" == *alacritty* || "${TERM:-}" == *wezterm* ]]; then
      USE_TRUECOLOR=1
    fi
  fi
fi

if [[ "$USE_TRUECOLOR" -eq 1 ]]; then
  C_RESET='\033[0m'
  C_BOLD='\033[1m'
  C_DIM='\033[38;2;156;166;180m'
  C_SKY='\033[1;38;2;122;180;232m'
  C_SILVER='\033[38;2;226;231;239m'
  C_GREEN='\033[38;2;78;186;101m'
  C_AMBER='\033[38;2;255;193;7m'
  C_RED='\033[38;2;255;107;128m'
  C_VIOLET='\033[38;2;177;185;249m'
elif [[ "$USE_COLOR" -eq 1 ]]; then
  C_RESET='\033[0m'
  C_BOLD='\033[1m'
  C_DIM='\033[90m'
  C_SKY='\033[1;36m'
  C_SILVER='\033[37m'
  C_GREEN='\033[32m'
  C_AMBER='\033[33m'
  C_RED='\033[31m'
  C_VIOLET='\033[35m'
else
  C_RESET=''
  C_BOLD=''
  C_DIM=''
  C_SKY=''
  C_SILVER=''
  C_GREEN=''
  C_AMBER=''
  C_RED=''
  C_VIOLET=''
fi

print_banner() {
  if [[ "${USE_TRUECOLOR:-$USE_COLOR}" -eq 1 ]]; then
    printf '\n'
    printf '  %b\n' '    \033[38;2;193;210;68m▄\033[0m\033[38;2;230;208;60;48;2;217;209;63m▀\033[0m\033[38;2;239;201;56;48;2;238;204;57m▀\033[0m\033[38;2;243;191;54;48;2;243;192;54m▀\033[0m\033[38;2;247;180;51;48;2;248;179;50m▀\033[0m\033[38;2;252;170;48;48;2;253;167;47m▀\033[0m\033[38;2;255;161;46;48;2;255;156;49m▀\033[0m\033[38;2;255;145;54m▄\033[0m'
    printf '  %b   %bclavue%b %b·%b %b克拉维%b\n' '  \033[38;2;118;214;87m▄\033[0m\033[38;2;154;212;78;48;2;130;213;84m▀\033[0m\033[38;2;174;211;73;48;2;148;212;79m▀\033[0m\033[38;2;200;210;67;48;2;174;211;73m▀\033[0m\033[38;2;234;208;59m▀\033[0m\033[38;2;242;193;54m▀\033[0m  \033[38;2;255;148;53m▀\033[0m\033[38;2;255;137;58m▀\033[0m' "$C_SKY" "$C_RESET" "$C_DIM" "$C_RESET" "$C_SILVER" "$C_RESET"
    printf '  %b   %b云起东方 · 龙行代码%b\n' '\033[38;2;90;212;121m▄\033[0m\033[38;2;101;213;105;48;2;91;212;120m▀\033[0m\033[38;2;103;213;101;48;2;91;212;118m▀\033[0m\033[38;2;107;213;95;48;2;93;212;116m▀\033[0m\033[38;2;115;214;87m▀\033[0m  \033[38;2;253;146;104m▄\033[0m\033[38;2;255;182;72;48;2;253;146;104m▀\033[0m\033[38;2;255;182;72;48;2;253;146;104m▀\033[0m\033[38;2;253;146;104m▄\033[0m ' "$C_VIOLET" "$C_RESET"
    printf '  %b   %bExecution-first · 4-Slot AI Coding Console%b\n' '\033[38;2;81;211;134m▀\033[0m\033[38;2;80;210;135;48;2;70;209;150m▀\033[0m\033[38;2;79;210;137;48;2;67;209;155m▀\033[0m\033[38;2;78;210;139;48;2;63;209;160m▀\033[0m\033[38;2;58;208;169m▄\033[0m  \033[38;2;250;106;138m▀\033[0m\033[38;2;250;106;138;48;2;216;108;197m▀\033[0m\033[38;2;250;106;138;48;2;216;108;197m▀\033[0m\033[38;2;250;106;138m▀\033[0m ' "$C_DIM" "$C_RESET"
    printf '  %b   %bInstaller · GitHub Releases / npm%b\n' '  \033[38;2;58;207;171m▀\033[0m\033[38;2;60;205;179;48;2;63;201;195m▀\033[0m\033[38;2;62;202;191;48;2;65;197;208m▀\033[0m\033[38;2;65;197;208;48;2;68;193;225m▀\033[0m\033[38;2;72;187;248m▄\033[0m\033[38;2;76;170;251m▄\033[0m  \033[38;2;103;126;253m▄\033[0m\033[38;2;118;120;253m▄\033[0m' "$C_DIM" "$C_RESET"
    printf '  %b\n\n' '    \033[38;2;67;194;221m▀\033[0m\033[38;2;70;190;237;48;2;71;187;245m▀\033[0m\033[38;2;73;182;250;48;2;74;179;251m▀\033[0m\033[38;2;76;168;251;48;2;76;167;251m▀\033[0m\033[38;2;79;154;252;48;2;79;155;252m▀\033[0m\033[38;2;83;140;254;48;2;82;144;253m▀\033[0m\033[38;2;92;131;254;48;2;84;134;254m▀\033[0m\033[38;2;106;125;253m▀\033[0m'
  elif [[ "$USE_COLOR" -eq 1 ]]; then
    printf '\n  %b◆ clavue · 克拉维%b — %b云起东方 · 龙行代码%b\n' "$C_SKY" "$C_RESET" "$C_VIOLET" "$C_RESET"
    printf '  %bExecution-first · 4-Slot AI Coding Console%b\n\n' "$C_DIM" "$C_RESET"
  else
    printf 'clavue · 克拉维 — Execution-first · 4-Slot AI Coding Console\n'
  fi
}

log_step() {
  printf '%b▸%b %s\n' "$C_SKY" "$C_RESET" "$1"
}

log_ok() {
  printf '%b●%b %s\n' "$C_GREEN" "$C_RESET" "$1"
}

log_warn() {
  printf '%b▲%b %s\n' "$C_AMBER" "$C_RESET" "$1" >&2
}

log_err() {
  printf '%b✗%b %s\n' "$C_RED" "$C_RESET" "$1" >&2
}

need_cmd() {
  if ! command -v "$1" >/dev/null 2>&1; then
    printf 'Missing required command: %s\n' "$1" >&2
    exit 1
  fi
}

node_is_supported() {
  local bin="$1"
  [[ -x "$bin" ]] || return 1
  local ver major minor
  ver="$("$bin" -p "process.versions.node" 2>/dev/null || true)"
  [[ -n "$ver" ]] || return 1
  major="${ver%%.*}"
  minor="${ver#*.}"
  minor="${minor%%.*}"
  [[ "$major" =~ ^[0-9]+$ && "$minor" =~ ^[0-9]+$ ]] || return 1
  if [[ "$major" -gt 22 ]] || [[ "$major" -eq 22 && "$minor" -ge 18 ]]; then
    return 0
  fi
  return 1
}

SHADOWED_OLD_NODE=""

find_supported_node_bin() {
  local cand
  if [[ -n "${CLAVUE_NODE_BIN:-}" ]] && node_is_supported "$CLAVUE_NODE_BIN"; then
    printf '%s\n' "$CLAVUE_NODE_BIN"
    return 0
  fi
  local -a candidates=()
  local IFS=':'
  local dir
  for dir in $PATH; do
    [[ -n "$dir" && -x "${dir}/node" ]] && candidates+=("${dir}/node")
  done
  unset IFS
  local nvm_dir="${NVM_DIR:-$HOME/.nvm}"
  local fnm_dir="${FNM_DIR:-$HOME/.fnm}"
  local volta_home="${VOLTA_HOME:-$HOME/.volta}"
  local asdf_dir="${ASDF_DATA_DIR:-$HOME/.asdf}"
  local -a version_globs=(
    "${nvm_dir}"/versions/node/v*/bin/node
    "${fnm_dir}"/node-versions/v*/installation/bin/node
    "${HOME}/Library/Application Support/fnm"/node-versions/v*/installation/bin/node
    "${HOME}/.local/share/fnm"/node-versions/v*/installation/bin/node
    "${volta_home}"/tools/image/node/*/bin/node
    "${asdf_dir}"/installs/nodejs/*/bin/node
    "${HOME}/.local/share/mise/installs/node"/*/bin/node
    "${HOME}/.local/share/rtx/installs/node"/*/bin/node
  )
  # Sort version-manager candidates newest-first via version sort if available
  local sorted_vm
  sorted_vm="$(for p in "${version_globs[@]}"; do [[ -x "$p" ]] && printf '%s\n' "$p"; done | sort -rV 2>/dev/null || for p in "${version_globs[@]}"; do [[ -x "$p" ]] && printf '%s\n' "$p"; done | sort -r)"
  if [[ -n "$sorted_vm" ]]; then
    while IFS= read -r cand; do
      [[ -n "$cand" ]] && candidates+=("$cand")
    done <<<"$sorted_vm"
  fi
  candidates+=(
    /opt/homebrew/opt/node@24/bin/node
    /opt/homebrew/opt/node@22/bin/node
    /opt/homebrew/bin/node
    /usr/local/opt/node@24/bin/node
    /usr/local/opt/node@22/bin/node
    /usr/local/bin/node
    /usr/bin/node
  )
  for cand in "${candidates[@]}"; do
    if node_is_supported "$cand" && [[ -x "$(dirname "$cand")/npm" ]]; then
      printf '%s\n' "$cand"
      return 0
    fi
  done
  return 1
}

check_node() {
  local current_node=""
  current_node="$(command -v node 2>/dev/null || true)"
  if [[ -n "$current_node" ]] && node_is_supported "$current_node"; then
    return 0
  fi
  local current_ver=""
  [[ -n "$current_node" ]] && current_ver="$("$current_node" -v 2>/dev/null || true)"
  local good_node=""
  good_node="$(find_supported_node_bin || true)"
  if [[ -n "$good_node" ]]; then
    local good_dir
    good_dir="$(dirname "$good_node")"
    export PATH="${good_dir}:${PATH}"
    if [[ -n "$current_node" ]]; then
      SHADOWED_OLD_NODE="${current_node} (${current_ver:-old})"
      log_warn "Default PATH node is ${SHADOWED_OLD_NODE}; auto-switched installer to $(node -v) at ${good_node}"
    else
      log_ok "Found Node $(node -v) at ${good_node}"
    fi
    return 0
  fi
  if [[ -n "$current_node" ]]; then
    printf 'clavue-v1 requires Node.js 22.18 or newer. Found: %s (%s)\n' "${current_ver:-unknown}" "$current_node" >&2
  else
    printf 'clavue-v1 requires Node.js 22.18 or newer, and no compatible node was found.\n' >&2
  fi
  exit 1
}

# stdin: releases JSON array. stdout: version<TAB>tag<TAB>tgz_url
pick_highest_v1() {
  if command -v python3 >/dev/null 2>&1; then
    python3 -c '
import json, re, sys
tag_re = re.compile(r"^v((?:[1-7]|[1-9]\d+)\.\d+\.\d+(?:[.-][0-9A-Za-z.-]+)?)$")
tgz_re = re.compile(r"^clavue-v1-((?:[1-7]|[1-9]\d+)\.\d+\.\d+(?:[.-][0-9A-Za-z.-]+)?)\.tgz$")

def semver_key(v):
    out = []
    for p in re.split(r"[.+-]", v):
        try: out.append(int(p))
        except ValueError: out.append(0)
    return out

raw = sys.stdin.read().strip()
if not raw: sys.exit(1)
raw = raw.replace("][", ",")
try: releases = json.loads(raw)
except Exception: sys.exit(1)
if not isinstance(releases, list): sys.exit(1)
best = None
for rel in releases:
    if not isinstance(rel, dict) or rel.get("draft") or rel.get("prerelease"):
        continue
    tag = rel.get("tag_name") or ""
    m = tag_re.match(tag)
    if not m: continue
    version = m.group(1)
    tgz_url = None
    for asset in rel.get("assets") or []:
        name = (asset or {}).get("name") or ""
        tm = tgz_re.match(name)
        if tm and tm.group(1) == version:
            tgz_url = asset.get("browser_download_url")
            break
    if not tgz_url: continue
    cand = (semver_key(version), version, tag, tgz_url)
    if best is None or cand[0] > best[0]:
        best = cand
if best is None: sys.exit(1)
_, version, tag, url = best
print("%s\t%s\t%s" % (version, tag, url))
'
    return $?
  fi
  node -e '
const fs = require("fs");
let raw = fs.readFileSync(0, "utf8").trim();
if (!raw) process.exit(1);
raw = raw.replace("][", ",");
let releases; try { releases = JSON.parse(raw); } catch { process.exit(1); }
if (!Array.isArray(releases)) process.exit(1);
const tagRe = /^v((?:[1-7]|[1-9]\d+)\.\d+\.\d+(?:[.-][0-9A-Za-z.-]+)?)$/;
const tgzRe = /^clavue-v1-((?:[1-7]|[1-9]\d+)\.\d+\.\d+(?:[.-][0-9A-Za-z.-]+)?)\.tgz$/;
const key = (v) => v.split(/[.+-]/).map((p) => parseInt(p, 10) || 0);
const cmp = (a, b) => { for (let i = 0; i < Math.max(a.length, b.length); i++) { const da = a[i] || 0, db = b[i] || 0; if (da !== db) return da - db; } return 0; };
let best = null;
for (const rel of releases) {
  if (!rel || rel.draft || rel.prerelease) continue;
  const tm = String(rel.tag_name || "").match(tagRe);
  if (!tm) continue;
  const version = tm[1];
  let tgzUrl = null;
  for (const asset of rel.assets || []) {
    const am = String(asset.name || "").match(tgzRe);
    if (am && am[1] === version) { tgzUrl = asset.browser_download_url; break; }
  }
  if (!tgzUrl) continue;
  const cand = { k: key(version), version, tag: rel.tag_name, url: tgzUrl };
  if (!best || cmp(cand.k, best.k) > 0) best = cand;
}
if (!best) process.exit(1);
process.stdout.write(best.version + "\t" + best.tag + "\t" + best.url + "\n");
'
}

resolve_latest_v1_from_github() {
  need_cmd curl
  local page payload
  local all=""
  local first=1
  for page in 1 2 3 4 5; do
    payload="$(curl -fsSL --max-time 8 \
      -H "Accept: application/vnd.github+json" \
      -H "User-Agent: clavue-v1-installer" \
      "${PUBLIC_API}?per_page=30&page=${page}" 2>/dev/null || true)"
    if [[ -z "$payload" || "$payload" == "[]" ]]; then
      break
    fi
    local inner="${payload#\[}"
    inner="${inner%\]}"
    if [[ -z "$inner" ]]; then
      break
    fi
    if [[ "$first" -eq 1 ]]; then
      all="[${inner}"
      first=0
    else
      all="${all},${inner}"
    fi
    if printf "%s" "$payload" | grep -qE '"tag_name":[[:space:]]*"v([1-7]|[1-9][0-9]+)\.'; then
      break
    fi
    local count
    count="$(printf "%s" "$payload" | grep -c '"tag_name"' || true)"
    if [[ "${count:-0}" -lt 30 ]]; then
      break
    fi
  done
  if [[ "$first" -eq 1 ]]; then
    return 1
  fi
  all="${all}]"
  printf "%s" "$all" | pick_highest_v1
}

extract_semver() {
  printf '%s' "${1:-}" | sed -nE 's/.*[vV]?([0-9]+\.[0-9]+\.[0-9]+).*/\1/p' | head -n 1
}

semver_gt() {
  local a b
  a="$(extract_semver "${1:-}")"
  b="$(extract_semver "${2:-}")"
  [[ -n "$a" && -n "$b" ]] || return 1
  awk -v a="$a" -v b="$b" 'BEGIN {
    split(a, pa, "."); split(b, pb, ".");
    for (i = 1; i <= 3; i++) {
      va = pa[i] + 0; vb = pb[i] + 0;
      if (va > vb) exit 0;
      if (va < vb) exit 1;
    }
    exit 1;
  }'
}

detect_installed_version() {
  local best="" cand_ver=""
  local user_go="${CLAVUE_HOME:-$HOME/.clavue}/bin/clavue-go"
  local user_go_exe="${CLAVUE_HOME:-$HOME/.clavue}/bin/clavue-go.exe"
  if [[ -x "$user_go" ]]; then
    cand_ver="$(extract_semver "$("$user_go" --version 2>/dev/null || true)")"
    if [[ -n "$cand_ver" ]] && { [[ -z "$best" ]] || semver_gt "$cand_ver" "$best"; }; then
      best="$cand_ver"
    fi
  fi
  if [[ -x "$user_go_exe" ]]; then
    cand_ver="$(extract_semver "$("$user_go_exe" --version 2>/dev/null || true)")"
    if [[ -n "$cand_ver" ]] && { [[ -z "$best" ]] || semver_gt "$cand_ver" "$best"; }; then
      best="$cand_ver"
    fi
  fi
  if command -v clavue >/dev/null 2>&1; then
    cand_ver="$(extract_semver "$(clavue --version 2>/dev/null || true)")"
    if [[ -n "$cand_ver" ]] && { [[ -z "$best" ]] || semver_gt "$cand_ver" "$best"; }; then
      best="$cand_ver"
    fi
  fi
  printf '%s\n' "$best"
}

resolve_latest_from_feed() {
  need_cmd curl
  local payload version=""
  payload="$(curl -fsSL --max-time 6 "$FEED_URL" 2>/dev/null || true)"
  [[ -n "$payload" ]] || return 1
  if command -v python3 >/dev/null 2>&1; then
    version="$(printf '%s' "$payload" | python3 -c '
import json, re, sys
try: data = json.load(sys.stdin)
except Exception: sys.exit(1)
v = str(((data or {}).get("latest") or {}).get("version") or "").lstrip("vV").strip()
if not re.match(r"^\d+\.\d+\.\d+$", v): sys.exit(1)
print(v)
' 2>/dev/null || true)"
  elif command -v node >/dev/null 2>&1; then
    version="$(printf '%s' "$payload" | node -e '
const fs = require("fs");
try {
  const data = JSON.parse(fs.readFileSync(0, "utf8"));
  const v = String((data && data.latest && data.latest.version) || "").replace(/^v/i, "").trim();
  if (!/^\d+\.\d+\.\d+$/.test(v)) process.exit(1);
  process.stdout.write(v);
} catch { process.exit(1); }
' 2>/dev/null || true)"
  fi
  [[ -n "$version" ]] || return 1
  local tag="v${version}"
  local url="${PUBLIC_DOWNLOAD_BASE}/${tag}/clavue-v1-${version}.tgz"
  printf '%s\t%s\t%s\n' "$version" "$tag" "$url"
}

resolve_version_and_url() {
  if [[ "$VERSION_INPUT" != "latest" ]]; then
    local version="${VERSION_INPUT#v}"
    local tag="v${version}"
    local url="${PUBLIC_DOWNLOAD_BASE}/${tag}/clavue-v1-${version}.tgz"
    printf "%s\t%s\t%s\n" "$version" "$tag" "$url"
    return 0
  fi
  local gh_resolved="" feed_resolved=""
  gh_resolved="$(resolve_latest_v1_from_github 2>/dev/null || true)"
  feed_resolved="$(resolve_latest_from_feed 2>/dev/null || true)"
  if [[ -n "$gh_resolved" && -n "$feed_resolved" ]]; then
    local gh_ver feed_ver
    IFS=$'\t' read -r gh_ver _ <<<"$gh_resolved"
    IFS=$'\t' read -r feed_ver _ <<<"$feed_resolved"
    if semver_gt "$feed_ver" "$gh_ver"; then
      printf '%s\n' "$feed_resolved"
    else
      printf '%s\n' "$gh_resolved"
    fi
    return 0
  elif [[ -n "$gh_resolved" ]]; then
    printf '%s\n' "$gh_resolved"
    return 0
  elif [[ -n "$feed_resolved" ]]; then
    printf '%s\n' "$feed_resolved"
    return 0
  fi
  return 1
}

heal_shadowing_binaries() {
  local target_ver
  target_ver="$(extract_semver "${1:-}")"
  [[ -n "$target_ver" ]] || return 0
  local npm_prefix npm_bin_dir user_go_bin user_go_dir
  npm_prefix="$(npm prefix -g 2>/dev/null || true)"
  npm_bin_dir="${npm_prefix:+${npm_prefix}/bin}"
  user_go_dir="${CLAVUE_HOME:-$HOME/.clavue}/bin"
  user_go_bin="${user_go_dir}/clavue-go"

  local -a check_dirs=()
  [[ -d "$HOME/.local/bin" ]] && check_dirs+=("$HOME/.local/bin")
  local IFS=':'
  local dir
  for dir in $PATH; do
    [[ -n "$dir" && -d "$dir" ]] && check_dirs+=("$dir")
  done
  unset IFS

  local seen_dirs="|"
  local cand name cand_ver dest
  for dir in "${check_dirs[@]}"; do
    case "$seen_dirs" in
      *"|${dir}|"*) continue ;;
    esac
    seen_dirs="${seen_dirs}${dir}|"
    [[ "$dir" == "$user_go_dir" ]] && continue
    [[ -w "$dir" ]] || continue

    if [[ -e "${dir}/clavue-go" || -L "${dir}/clavue-go" ]]; then
      if [[ -x "$user_go_bin" ]]; then
        cand="${dir}/clavue-go"
        if [[ ! -e "$cand" ]]; then
          ln -sfn "$user_go_bin" "$cand" && log_ok "Repaired broken symlink ${cand} → ${user_go_bin}" || true
        else
          cand_ver="$(extract_semver "$("$cand" --version 2>/dev/null || true)")"
          if [[ -z "$cand_ver" ]] || semver_gt "$target_ver" "$cand_ver"; then
            ln -sfn "$user_go_bin" "$cand" && log_ok "Updated shadowing ${cand} (${cand_ver:-unknown}) → ${user_go_bin}" || true
          fi
        fi
      fi
    fi

    [[ -n "$npm_bin_dir" && "$dir" == "$npm_bin_dir" ]] && continue
    for name in clavue clavue-v1 cla agent bot si ai; do
      cand="${dir}/${name}"
      [[ -e "$cand" || -L "$cand" ]] || continue
      dest=""
      if [[ -n "$npm_bin_dir" && -x "${npm_bin_dir}/${name}" ]]; then
        dest="${npm_bin_dir}/${name}"
      elif [[ -x "$user_go_bin" ]]; then
        dest="$user_go_bin"
      fi
      [[ -n "$dest" ]] || continue
      if [[ ! -e "$cand" ]]; then
        ln -sfn "$dest" "$cand" && log_ok "Repaired broken symlink ${cand} → ${dest}" || true
        continue
      fi
      cand_ver="$(extract_semver "$("$cand" --version 2>/dev/null || true)")"
      if [[ -z "$cand_ver" ]] || semver_gt "$target_ver" "$cand_ver"; then
        ln -sfn "$dest" "$cand" && log_ok "Updated shadowing ${cand} (${cand_ver:-unknown}) → ${dest}" || true
      fi
    done
  done
}

install_from_github() {
  local version tag url tmp tgz resolved
  resolved="$(resolve_version_and_url)" || return 1
  IFS=$'\t' read -r version tag url <<<"$resolved"
  if [[ -z "${version:-}" || -z "${url:-}" ]]; then
    return 1
  fi
  if [[ "$VERSION_INPUT" == "latest" ]]; then
    local installed_ver
    installed_ver="$(detect_installed_version)"
    if [[ -n "$installed_ver" ]] && semver_gt "$installed_ver" "$version"; then
      log_warn "Already at newer version ${installed_ver} (resolved ${version}); skipping downgrade."
      heal_shadowing_binaries "$installed_ver"
      return 0
    fi
  fi

  log_step "Installing ${PACKAGE}@${version} from GitHub (${PUBLIC_REPO})…"
  tmp="$(mktemp -d)"
  # shellcheck disable=SC2064
  trap "rm -rf \"$tmp\"" RETURN
  tgz="${tmp}/clavue-v1-${version}.tgz"
  if ! curl -fsSL --max-time 180 -o "$tgz" "$url"; then
    log_err "Failed to download ${url}"
    return 1
  fi
  local sums_url="${PUBLIC_DOWNLOAD_BASE}/${tag}/SHA256SUMS"
  local sums_file="${tmp}/SHA256SUMS"
  if curl -fsSL --max-time 30 -o "$sums_file" "$sums_url" 2>/dev/null; then
    local expected actual
    expected="$(awk -v f="clavue-v1-${version}.tgz" '$2 == f || $2 == ("*" f) { print $1; exit }' "$sums_file")"
    if [[ -n "$expected" ]]; then
      if command -v shasum >/dev/null 2>&1; then
        actual="$(shasum -a 256 "$tgz" | awk '{ print $1 }')"
      elif command -v sha256sum >/dev/null 2>&1; then
        actual="$(sha256sum "$tgz" | awk '{ print $1 }')"
      fi
      if [[ -n "${actual:-}" && "$actual" != "$expected" ]]; then
        log_err "SHA256 checksum mismatch for clavue-v1-${version}.tgz (expected ${expected}, got ${actual})"
        return 1
      fi
      [[ -n "${actual:-}" ]] && log_ok "Verified SHA256 checksum for clavue-v1-${version}.tgz"
    fi
  elif [[ "${CLAVUE_INSTALL_REQUIRE_CHECKSUM:-0}" == "1" ]]; then
    log_err "Checksum verification required (CLAVUE_INSTALL_REQUIRE_CHECKSUM=1) but ${sums_url} is unavailable"
    return 1
  fi
  npm install -g "$tgz"
  log_ok "Installed ${PACKAGE}@${version} from GitHub"
  install_go_binary "$version" "$tag" || log_warn "Native clavue-go download skipped; launcher will auto-fetch on first run"
  heal_shadowing_binaries "$version"
  return 0
}

install_go_binary() {
  local version="${1#v}"
  local tag="${2:-v${version}}"
  local os_raw arch_raw go_os go_arch bin_ext=""
  os_raw="$(uname -s 2>/dev/null || true)"
  arch_raw="$(uname -m 2>/dev/null || true)"
  case "$os_raw" in
    Darwin) go_os="darwin" ;;
    Linux) go_os="linux" ;;
    MINGW*|MSYS*|CYGWIN*|Windows_NT) go_os="windows"; bin_ext=".exe" ;;
    *) return 0 ;;
  esac
  case "$arch_raw" in
    arm64|aarch64) go_arch="arm64" ;;
    x86_64|amd64) go_arch="amd64" ;;
    *) return 0 ;;
  esac

  local clavue_home="${CLAVUE_HOME:-$HOME/.clavue}"
  local bin_dir="${clavue_home}/bin"
  local target_bin="${bin_dir}/clavue-go${bin_ext}"
  local stamp_file="${bin_dir}/.clavue-go-version"
  local asset="clavue-go-${go_os}-${go_arch}${bin_ext}"
  local base_url="${CLAVUE_GO_RELEASE_BASE:-${PUBLIC_DOWNLOAD_BASE}/${tag}}"
  local dl_url="${base_url}/${asset}"
  local sums_url="${base_url}/SHA256SUMS.txt"

  local tmp_go
  tmp_go="$(mktemp -d)"
  # shellcheck disable=SC2064
  trap "rm -rf \"$tmp_go\"" RETURN
  local staged="${tmp_go}/${asset}"
  local sums_file="${tmp_go}/SHA256SUMS.txt"

  log_step "Fetching native clavue-go ${version} (${go_os}/${go_arch})…"
  local expected=""
  if ! curl -fsSL --max-time 60 -o "$staged" "$dl_url"; then
    if [[ -z "${CLAVUE_GO_RELEASE_BASE:-}" ]]; then
      local feed_json="" feed_url="" feed_sha=""
      feed_json="$(curl -fsSL --max-time 6 "$FEED_URL" 2>/dev/null || true)"
      if [[ -n "$feed_json" ]] && command -v python3 >/dev/null 2>&1; then
        read -r feed_url feed_sha < <(printf '%s' "$feed_json" | python3 -c '
import json, sys
try: data = json.load(sys.stdin)
except Exception: sys.exit(0)
os_name, _, arch_name = sys.argv[1].partition("-")
for item in (data or {}).get("targets") or []:
    if isinstance(item, dict) and item.get("os") == os_name and item.get("arch") == arch_name:
        print(item.get("url") or "", item.get("sha256") or "")
        break
' "${go_os}-${go_arch}" 2>/dev/null || true)
      elif [[ -n "$feed_json" ]] && command -v node >/dev/null 2>&1; then
        read -r feed_url feed_sha < <(printf '%s' "$feed_json" | node -e '
const fs = require("fs");
try {
  const data = JSON.parse(fs.readFileSync(0, "utf8"));
  const [osName, archName] = process.argv[1].split("-");
  const hit = (Array.isArray(data.targets) ? data.targets : []).find((t) => t && t.os === osName && t.arch === archName);
  if (hit && hit.url) process.stdout.write(String(hit.url) + " " + String(hit.sha256 || ""));
} catch {}
' "${go_os}-${go_arch}" 2>/dev/null || true)
      fi
      if [[ -n "${feed_url:-}" ]] && curl -fsSL --max-time 60 -o "$staged" "$feed_url"; then
        expected="${feed_sha:-}"
      else
        return 1
      fi
    else
      return 1
    fi
  fi
  if [[ -z "$expected" ]] && curl -fsSL --max-time 15 -o "$sums_file" "$sums_url" 2>/dev/null; then
    expected="$(awk -v f="$asset" '$2 == f || $2 == ("*" f) { print $1; exit }' "$sums_file")"
  fi
  if [[ -z "$expected" && "${CLAVUE_INSTALL_REQUIRE_CHECKSUM:-1}" != "0" ]]; then
    log_err "Checksum verification required for ${asset} (set CLAVUE_INSTALL_REQUIRE_CHECKSUM=0 to bypass)"
    return 1
  fi
  if [[ -n "$expected" ]]; then
    local actual=""
    if command -v shasum >/dev/null 2>&1; then
      actual="$(shasum -a 256 "$staged" | awk '{ print $1 }')"
    elif command -v sha256sum >/dev/null 2>&1; then
      actual="$(sha256sum "$staged" | awk '{ print $1 }')"
    fi
    if [[ -n "${actual:-}" && "$actual" != "$expected" ]]; then
      log_err "SHA256 checksum mismatch for ${asset}"
      return 1
    fi
  fi
  mkdir -p "$bin_dir"
  if [[ -f "$target_bin" ]]; then
    local old_ver="" backup_dir="${clavue_home}/backups"
    old_ver="$(extract_semver "$("$target_bin" --version 2>/dev/null || true)")"
    mkdir -p "$backup_dir"
    cp -f "$target_bin" "${backup_dir}/clavue-go-${old_ver:-prev}-go-$(date +%s)" 2>/dev/null || true
    # Keep at most 3 newest binary backups
    local _bk _idx=0
    for _bk in $(ls -1t "${backup_dir}"/clavue-go-* 2>/dev/null || true); do
      _idx=$((_idx + 1))
      if [[ "$_idx" -gt 3 ]]; then rm -f "$_bk" 2>/dev/null || true; fi
    done
  fi
  chmod 0755 "$staged" 2>/dev/null || true
  mv -f "$staged" "${target_bin}.tmp"
  mv -f "${target_bin}.tmp" "$target_bin"
  printf '%s\n' "$version" > "$stamp_file"
  rm -f "${bin_dir}/.clavue-go-pinned"
  log_ok "Installed native clavue-go ${version} → ${target_bin}"
  return 0
}

install_from_npm() {
  local version="" npm_ver="" feed_meta="" feed_ver=""
  if [[ "$VERSION_INPUT" != "latest" ]]; then
    version="${VERSION_INPUT#v}"
  else
    npm_ver="$(npm view "$PACKAGE" version 2>/dev/null || true)"
    feed_meta="$(resolve_latest_from_feed 2>/dev/null || true)"
    if [[ -n "$feed_meta" ]]; then
      IFS=$'\t' read -r feed_ver _ <<<"$feed_meta"
    fi
    if [[ -n "$feed_ver" ]] && { [[ -z "$npm_ver" ]] || semver_gt "$feed_ver" "$npm_ver"; }; then
      version="$feed_ver"
    else
      version="$npm_ver"
    fi
  fi
  if [[ -z "$version" ]]; then
    log_err "Unable to determine the latest ${PACKAGE} version from npm."
    return 1
  fi
  if [[ "$VERSION_INPUT" == "latest" ]]; then
    local installed_ver
    installed_ver="$(detect_installed_version)"
    if [[ -n "$installed_ver" ]] && semver_gt "$installed_ver" "$version"; then
      log_warn "Already at newer version ${installed_ver} (npm/feed resolved ${version}); skipping downgrade."
      heal_shadowing_binaries "$installed_ver"
      return 0
    fi
  fi
  log_step "Installing ${PACKAGE}@${version} globally from npm…"
  printf '  %bFor one-shot use without a global install, run: npx -y %s@%s%b\n' "$C_DIM" "$PACKAGE" "$version" "$C_RESET"
  if ! npm install -g "${PACKAGE}@${version}"; then
    if [[ -n "$npm_ver" && "$npm_ver" != "$version" ]]; then
      local installed_ver
      installed_ver="$(detect_installed_version)"
      if [[ -n "$installed_ver" ]] && semver_gt "$installed_ver" "$npm_ver"; then
        log_warn "npm mirror version ${npm_ver} is older than installed ${installed_ver}; skipping downgrade."
        heal_shadowing_binaries "$installed_ver"
        return 0
      fi
      version="$npm_ver"
      npm install -g "${PACKAGE}@${version}" || return 1
    else
      return 1
    fi
  fi
  log_ok "Installed ${PACKAGE}@${version} globally"
  install_go_binary "$version" "v${version}" || log_warn "Native clavue-go download skipped; launcher will auto-fetch on first run"
  heal_shadowing_binaries "$version"
}

main() {
  print_banner
  need_cmd curl
  check_node
  need_cmd npm

  local ok=0
  if [[ "$INSTALL_SOURCE" != "npm" ]]; then
    if install_from_github; then
      ok=1
    else
      log_warn "GitHub install unavailable; falling back to npm…"
    fi
  fi
  if [[ "$ok" -ne 1 ]]; then
    install_from_npm || exit 1
  fi

  hash -r 2>/dev/null || true
  printf '\n%b●%b Available commands after install: cla, clavue, clavue-v1, agent, bot, si, ai\n' "$C_GREEN" "$C_RESET"
  clavue --version || true
  clavue-v1 --version || true
  if [[ -n "$SHADOWED_OLD_NODE" ]]; then
    log_warn "Note: ${SHADOWED_OLD_NODE} appears earlier in your default PATH. clavue now auto-switches to $(node -v), or put $(dirname "$(command -v node)") earlier in PATH."
  fi

  printf '\n%bNext step:%b\n' "$C_SKY" "$C_RESET"
  printf '  %b❯%b %bRun: clavue%b\n' "$C_VIOLET" "$C_RESET" "$C_BOLD" "$C_RESET"
  printf '  %bThe same CLI is also: cla, clavue-v1, agent, bot, si, ai%b\n' "$C_DIM" "$C_RESET"
  printf '  First launch opens API setup. Choose %b用克拉维账号开始%b, or %b我有自己的 Key%b. Later, /provider still offers %b自定义 API 配置%b for an API URL, key, and optional model slots.\n' "$C_SKY" "$C_RESET" "$C_AMBER" "$C_RESET" "$C_VIOLET" "$C_RESET"
  printf '  %bYou can reopen setup any time with: clavue provider   (or clavue-v1 provider)%b\n' "$C_DIM" "$C_RESET"
  printf '  %bUpgrade later with: clavue update   (or clavue-v1 update, or re-run this install.sh)%b\n\n' "$C_DIM" "$C_RESET"
}

main "$@"
