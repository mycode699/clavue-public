#!/usr/bin/env bash
# clavue-v1 zero-Node pure-Go installer — public GitHub Releases + feed.json fallback
#
# One-liner (resolves the highest v1.* release; never trusts /releases/latest):
#   curl -fsSL https://raw.githubusercontent.com/mycode699/clavue-public/main/install.sh | bash
#
# Pin a version:
#   curl -fsSL https://github.com/mycode699/clavue-public/releases/download/v2.6.13/install.sh | bash -s -- 2.6.13
#
set -euo pipefail

VERSION_INPUT="${1:-${CLAVUE_VERSION:-latest}}"
PUBLIC_REPO="${CLAVUE_PUBLIC_REPO:-mycode699/clavue-public}"
PUBLIC_API="https://api.github.com/repos/${PUBLIC_REPO}/releases"
OFFICIAL_DOWNLOAD_BASE="https://www.clavue.com/tui/download"
PUBLIC_DOWNLOAD_BASE="https://github.com/${PUBLIC_REPO}/releases/download"
FEED_URL="https://www.clavue.com/tui/feed.json"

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
    fi
  fi
fi

if [[ "$USE_TRUECOLOR" -eq 1 ]]; then
  C_RESET='\033[0m'; C_BOLD='\033[1m'; C_DIM='\033[38;2;156;166;180m'
  C_SKY='\033[1;38;2;122;180;232m'; C_SILVER='\033[38;2;226;231;239m'
  C_GREEN='\033[38;2;78;186;101m'; C_AMBER='\033[38;2;255;193;7m'
  C_RED='\033[38;2;255;107;128m'; C_VIOLET='\033[38;2;177;185;249m'
elif [[ "$USE_COLOR" -eq 1 ]]; then
  C_RESET='\033[0m'; C_BOLD='\033[1m'; C_DIM='\033[90m'
  C_SKY='\033[1;36m'; C_SILVER='\033[37m'
  C_GREEN='\033[32m'; C_AMBER='\033[33m'
  C_RED='\033[31m'; C_VIOLET='\033[35m'
else
  C_RESET=''; C_BOLD=''; C_DIM=''; C_SKY=''; C_SILVER=''
  C_GREEN=''; C_AMBER=''; C_RED=''; C_VIOLET=''
fi

print_banner() {
  if [[ "${USE_TRUECOLOR:-$USE_COLOR}" -eq 1 ]]; then
    printf '\n'
    printf '  %b\n' '    \033[38;2;193;210;68m▄\033[0m\033[38;2;230;208;60;48;2;217;209;63m▀\033[0m\033[38;2;239;201;56;48;2;238;204;57m▀\033[0m\033[38;2;243;191;54;48;2;243;192;54m▀\033[0m\033[38;2;247;180;51;48;2;248;179;50m▀\033[0m\033[38;2;252;170;48;48;2;253;167;47m▀\033[0m\033[38;2;255;161;46;48;2;255;156;49m▀\033[0m\033[38;2;255;145;54m▄\033[0m'
    printf '  %b   %bclavue%b %b·%b %b克拉维%b\n' '  \033[38;2;118;214;87m▄\033[0m\033[38;2;154;212;78;48;2;130;213;84m▀\033[0m\033[38;2;174;211;73;48;2;148;212;79m▀\033[0m\033[38;2;200;210;67;48;2;174;211;73m▀\033[0m\033[38;2;234;208;59m▀\033[0m\033[38;2;242;193;54m▀\033[0m  \033[38;2;255;148;53m▀\033[0m\033[38;2;255;137;58m▀\033[0m' "$C_SKY" "$C_RESET" "$C_DIM" "$C_RESET" "$C_SILVER" "$C_RESET"
    printf '  %b   %b云起东方 · 龙行代码%b\n' '\033[38;2;90;212;121m▄\033[0m\033[38;2;101;213;105;48;2;91;212;120m▀\033[0m\033[38;2;103;213;101;48;2;91;212;118m▀\033[0m\033[38;2;107;213;95;48;2;93;212;116m▀\033[0m\033[38;2;115;214;87m▀\033[0m  \033[38;2;253;146;104m▄\033[0m\033[38;2;255;182;72;48;2;253;146;104m▀\033[0m\033[38;2;255;182;72;48;2;253;146;104m▀\033[0m\033[38;2;253;146;104m▄\033[0m ' "$C_VIOLET" "$C_RESET"
    printf '  %b   %bPure-Go Native Installer · Zero Node.js Required%b\n\n' '\033[38;2;81;211;134m▀\033[0m\033[38;2;80;210;135;48;2;70;209;150m▀\033[0m\033[38;2;79;210;137;48;2;67;209;155m▀\033[0m\033[38;2;78;210;139;48;2;63;209;160m▀\033[0m\033[38;2;58;208;169m▄\033[0m  \033[38;2;250;106;138m▀\033[0m\033[38;2;250;106;138;48;2;216;108;197m▀\033[0m\033[38;2;250;106;138;48;2;216;108;197m▀\033[0m\033[38;2;250;106;138m▀\033[0m ' "$C_DIM" "$C_RESET"
  elif [[ "$USE_COLOR" -eq 1 ]]; then
    printf '\n  %b◆ clavue · 克拉维%b — %b云起东方 · 龙行代码%b\n' "$C_SKY" "$C_RESET" "$C_VIOLET" "$C_RESET"
    printf '  %bPure-Go Native Installer · Zero Node.js Required%b\n\n' "$C_DIM" "$C_RESET"
  else
    printf 'clavue · 克拉维 — Pure-Go Native Installer (Zero Node.js)\n'
  fi
}

log_step() { printf '%b▸%b %s\n' "$C_SKY" "$C_RESET" "$1"; }
log_ok()   { printf '%b●%b %s\n' "$C_GREEN" "$C_RESET" "$1"; }
log_warn() { printf '%b▲%b %s\n' "$C_AMBER" "$C_RESET" "$1" >&2; }
log_err()  { printf '%b✗%b %s\n' "$C_RED" "$C_RESET" "$1" >&2; }

need_cmd() {
  if ! command -v "$1" >/dev/null 2>&1; then
    log_err "Missing required command: $1"
    exit 1
  fi
}

extract_semver() {
  printf '%s\n' "$1" | sed -nE 's/.*[vV]?([0-9]+\.[0-9]+\.[0-9]+).*/\1/p' | head -n 1
}

is_html_payload() {
  local f="$1"
  local head_txt
  head_txt="$(head -c 64 "$f" 2>/dev/null | tr '[:upper:]' '[:lower:]' | sed 's/^[[:space:]]*//' || true)"
  [[ "$head_txt" == "<!doctype"* || "$head_txt" == "<html"* ]]
}

compute_sha256() {
  local f="$1"
  if command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$f" | awk '{ print tolower($1) }'
  elif command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$f" | awk '{ print tolower($1) }'
  elif command -v openssl >/dev/null 2>&1; then
    openssl dgst -sha256 "$f" | awk '{ print tolower($NF) }'
  else
    printf ''
  fi
}

resolve_version() {
  local raw="${VERSION_INPUT#v}"
  raw="${raw#V}"
  if [[ -n "$raw" && "$raw" != "latest" ]]; then
    printf '%s\n' "$raw"
    return 0
  fi

  local feed_json="" feed_ver=""
  feed_json="$(curl -fsSL --connect-timeout 10 --max-time 12 "$FEED_URL" 2>/dev/null || true)"
  if [[ -n "$feed_json" ]]; then
    if command -v python3 >/dev/null 2>&1; then
      feed_ver="$(printf '%s' "$feed_json" | python3 -c '
import json, sys
try: d = json.load(sys.stdin)
except Exception: sys.exit(0)
v = str(((d or {}).get("latest") or {}).get("version") or "").lstrip("vV").strip()
if v: print(v)
' 2>/dev/null || true)"
    fi
    if [[ -z "$feed_ver" ]]; then
      feed_ver="$(printf '%s' "$feed_json" | grep -oE '"version"[[:space:]]*:[[:space:]]*"[0-9]+\.[0-9]+\.[0-9]+"' | head -n 1 | sed -E 's/.*"([0-9]+\.[0-9]+\.[0-9]+)".*/\1/' || true)"
    fi
  fi
  if [[ -n "$feed_ver" ]]; then
    printf '%s\n' "$feed_ver"
    return 0
  fi

  local rel_json="" api_ver=""
  rel_json="$(curl -fsSL --connect-timeout 10 --max-time 12 "${PUBLIC_API}?per_page=20" 2>/dev/null || true)"
  if [[ -n "$rel_json" ]]; then
    if command -v python3 >/dev/null 2>&1; then
      api_ver="$(printf '%s' "$rel_json" | python3 -c '
import json, re, sys
tag_re = re.compile(r"^v((?:[1-7]|[1-9]\d+)\.\d+\.\d+)$")
try: rels = json.load(sys.stdin)
except Exception: sys.exit(0)
best = None
for r in (rels if isinstance(rels, list) else []):
    if not isinstance(r, dict) or r.get("draft") or r.get("prerelease"): continue
    m = tag_re.match(str(r.get("tag_name") or ""))
    if not m: continue
    v = m.group(1)
    k = tuple(int(p) for p in v.split("."))
    if best is None or k > best[0]:
        best = (k, v)
if best: print(best[1])
' 2>/dev/null || true)"
    fi
    if [[ -z "$api_ver" ]]; then
      api_ver="$(printf '%s' "$rel_json" | grep -oE '"tag_name"[[:space:]]*:[[:space:]]*"v([1-7]|[1-9][0-9]+)\.[0-9]+\.[0-9]+"' | sed -E 's/.*"v([^"]+)".*/\1/' | sort -t. -k1,1n -k2,2n -k3,3n | tail -n 1 || true)"
    fi
  fi
  if [[ -n "$api_ver" ]]; then
    printf '%s\n' "$api_ver"
    return 0
  fi
  return 1
}

heal_shadowing_aliases() {
  local target_bin="$1"
  local os_type="$2"
  local found_clavue=""
  found_clavue="$(command -v clavue 2>/dev/null || true)"
  if [[ -z "$found_clavue" ]]; then
    return 0
  fi
  local resolved=""
  if command -v readlink >/dev/null 2>&1; then
    resolved="$(readlink "$found_clavue" 2>/dev/null || true)"
  fi
  if [[ "$resolved" == *"clavue-go"* || "$found_clavue" == "$target_bin" ]]; then
    return 0
  fi
  local shadow_dir
  shadow_dir="$(dirname "$found_clavue")"
  if [[ "$os_type" != "windows" && -w "$shadow_dir" ]]; then
    if "$target_bin" install-links --dir "$shadow_dir" --target "$target_bin" >/dev/null 2>&1; then
      log_ok "Replaced legacy wrapper in ${shadow_dir} with native clavue-go links"
      return 0
    fi
  fi
  log_warn "Legacy npm entry detected at ${found_clavue}; remove it with: npm uninstall -g clavue-v1"
}

main() {
  print_banner
  need_cmd curl

  local os_raw arch_raw go_os go_arch bin_ext=""
  os_raw="$(uname -s 2>/dev/null || true)"
  arch_raw="$(uname -m 2>/dev/null || true)"
  case "$os_raw" in
    Darwin) go_os="darwin" ;;
    Linux) go_os="linux" ;;
    MINGW*|MSYS*|CYGWIN*|Windows_NT) go_os="windows"; bin_ext=".exe" ;;
    *) log_err "Unsupported OS: ${os_raw}"; exit 1 ;;
  esac
  case "$arch_raw" in
    arm64|aarch64) go_arch="arm64" ;;
    x86_64|amd64) go_arch="amd64" ;;
    *) log_err "Unsupported architecture: ${arch_raw}"; exit 1 ;;
  esac

  local version
  if ! version="$(resolve_version)"; then
    log_err "Unable to resolve clavue-go release version from ${FEED_URL} or GitHub."
    exit 1
  fi
  local tag="v${version}"
  local asset="clavue-go-${go_os}-${go_arch}${bin_ext}"
  local custom_base="${CLAVUE_GO_RELEASE_BASE:-}"
  custom_base="${custom_base%/}"
  local official_base="${OFFICIAL_DOWNLOAD_BASE}/${tag}"
  local github_base="${PUBLIC_DOWNLOAD_BASE}/${tag}"

  local tmp_dir
  tmp_dir="$(mktemp -d)"
  # shellcheck disable=SC2064
  trap "rm -rf \"$tmp_dir\"" EXIT
  local staged="${tmp_dir}/${asset}"
  local sums_file="${tmp_dir}/SHA256SUMS.txt"

  log_step "Downloading native clavue-go ${version} (${go_os}/${go_arch})…"
  local expected=""
  local downloaded=0
  local feed_json="" feed_url="" feed_sha=""
  if [[ -z "$custom_base" ]]; then
    feed_json="$(curl -fsSL --connect-timeout 10 --max-time 10 "$FEED_URL" 2>/dev/null || true)"
    if [[ -n "$feed_json" ]] && command -v python3 >/dev/null 2>&1; then
      read -r feed_url feed_sha < <(printf '%s' "$feed_json" | python3 -c '
import json, sys
try: data = json.load(sys.stdin)
except Exception: sys.exit(0)
latest_ver = str(((data or {}).get("latest") or {}).get("version") or "").lstrip("vV").strip()
if latest_ver != sys.argv[2]: sys.exit(0)
os_name, _, arch_name = sys.argv[1].partition("-")
for item in (data or {}).get("targets") or []:
    if isinstance(item, dict) and item.get("os") == os_name and item.get("arch") == arch_name:
        print(item.get("url") or "", item.get("sha256") or "")
        break
' "${go_os}-${go_arch}" "$version" 2>/dev/null || true)
    fi
  fi

  local candidate_urls=()
  if [[ -n "$custom_base" ]]; then
    candidate_urls+=("${custom_base}/${asset}")
  else
    candidate_urls+=("${official_base}/${asset}")
    if [[ -n "${feed_url:-}" && "$feed_url" != "${official_base}/${asset}" ]]; then
      candidate_urls+=("$feed_url")
    fi
    if [[ "${github_base}/${asset}" != "${feed_url:-}" ]]; then
      candidate_urls+=("${github_base}/${asset}")
    fi
  fi

  local cand_url=""
  for cand_url in "${candidate_urls[@]}"; do
    rm -f "$staged"
    if curl -fsSL --connect-timeout 10 --max-time 60 -o "$staged" "$cand_url" 2>/dev/null; then
      local file_bytes
      file_bytes="$(wc -c < "$staged" | tr -d '[:space:]')"
      if [[ "${file_bytes:-0}" -ge 1024 ]] && ! is_html_payload "$staged"; then
        downloaded=1
        if [[ -n "${feed_sha:-}" && "$cand_url" == "${feed_url:-}" ]]; then
          expected="$feed_sha"
        fi
        break
      fi
    fi
  done

  if [[ "$downloaded" -ne 1 ]]; then
    log_err "Failed to download valid ${asset} from ${candidate_urls[*]}"
    exit 1
  fi

  if [[ -z "$expected" ]]; then
    local sums_candidates=()
    if [[ -n "$custom_base" ]]; then
      sums_candidates+=("${custom_base}/SHA256SUMS.txt")
    else
      sums_candidates+=("${official_base}/SHA256SUMS.txt" "${github_base}/SHA256SUMS.txt")
    fi
    local s_url=""
    for s_url in "${sums_candidates[@]}"; do
      if curl -fsSL --connect-timeout 10 --max-time 25 -o "$sums_file" "$s_url" 2>/dev/null; then
        expected="$(awk -v f="$asset" '$2 == f || $2 == ("*" f) { print tolower($1); exit }' "$sums_file")"
        if [[ -n "$expected" ]]; then
          break
        fi
      fi
    done
  fi
  if [[ -z "$expected" && -z "$custom_base" && -n "${feed_sha:-}" ]]; then
    expected="$feed_sha"
  fi

  if [[ -z "$expected" && "${CLAVUE_INSTALL_REQUIRE_CHECKSUM:-1}" != "0" ]]; then
    log_err "Checksum verification required for ${asset} (set CLAVUE_INSTALL_REQUIRE_CHECKSUM=0 to bypass)"
    exit 1
  fi
  if [[ -n "$expected" ]]; then
    local actual
    actual="$(compute_sha256 "$staged")"
    if [[ -n "$actual" && "$actual" != "$expected" ]]; then
      log_err "SHA-256 mismatch for ${asset} (expected ${expected}, got ${actual})"
      exit 1
    fi
    [[ -n "$actual" ]] && log_ok "Verified SHA-256 checksum (${actual})"
  fi

  local clavue_home="${CLAVUE_HOME:-$HOME/.clavue}"
  local clavue_bin_dir="${clavue_home}/bin"
  local local_bin_dir="${CLAVUE_BIN_DIR:-$HOME/.local/bin}"
  local target_bin="${clavue_bin_dir}/clavue-go${bin_ext}"

  mkdir -p "$clavue_bin_dir" "$local_bin_dir"
  if [[ -f "$target_bin" ]]; then
    local old_ver="" backup_dir="${clavue_home}/backups"
    old_ver="$(extract_semver "$("$target_bin" --version 2>/dev/null || true)")"
    mkdir -p "$backup_dir"
    cp -f "$target_bin" "${backup_dir}/clavue-go-${old_ver:-prev}-go-$(date +%s)${bin_ext}" 2>/dev/null || true
    local _bk _idx=0
    for _bk in $(ls -1t "${backup_dir}"/clavue-go-* 2>/dev/null || true); do
      _idx=$((_idx + 1))
      if [[ "$_idx" -gt 3 ]]; then rm -f "$_bk" 2>/dev/null || true; fi
    done
  fi

  chmod 0755 "$staged" 2>/dev/null || true
  mv -f "$staged" "${target_bin}.tmp"
  mv -f "${target_bin}.tmp" "$target_bin"
  printf '%s\n' "$version" > "${clavue_bin_dir}/.clavue-go-version"
  rm -f "${clavue_bin_dir}/.clavue-go-pinned"

  "$target_bin" install-links --dir "$clavue_bin_dir" --target "$target_bin" >/dev/null 2>&1 || true
  if [[ "$go_os" != "windows" ]]; then
    "$target_bin" install-links --dir "$local_bin_dir" --target "$target_bin" >/dev/null 2>&1 || true
  fi
  heal_shadowing_aliases "$target_bin" "$go_os"

  log_ok "Installed native clavue-go ${version} → ${target_bin}"
  printf '\n%b●%b Available commands after install: cla, clavue, clavue-v1, agent, bot, si, ai\n' "$C_GREEN" "$C_RESET"
  "$target_bin" --version || true
  clavue --version || true
  clavue-v1 --version || true

  if [[ "$go_os" != "windows" ]]; then
    case ":${PATH}:" in
      *":${local_bin_dir}:"*|*":${clavue_bin_dir}:"*) ;;
      *)
        printf '\n%bAdd clavue-go to your PATH:%b\n' "$C_AMBER" "$C_RESET"
        printf '  export PATH="%s:%s:$PATH"\n' "$local_bin_dir" "$clavue_bin_dir"
        ;;
    esac
  fi

  printf '\n%bNext step:%b\n' "$C_SKY" "$C_RESET"
  printf '  %b❯%b %bRun: clavue%b  (aliases: cla, clavue-v1, clavue-go, agent, bot, si, ai)\n' "$C_VIOLET" "$C_RESET" "$C_BOLD" "$C_RESET"
  printf '  %bFirst launch opens API setup (API URL, key, and optional model slots — e.g. 自定义 API 配置).%b\n' "$C_DIM" "$C_RESET"
  printf '  %bReconfigure later: clavue-v1 provider  ·  Upgrade later: clavue update%b\n\n' "$C_DIM" "$C_RESET"
}

main "$@"
