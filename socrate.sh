#!/bin/bash

set -u

C_RESET="\033[0m"
C_DIM="\033[2m"
C_BOLD="\033[1m"
C_GREEN="\033[32m"
C_RED="\033[31m"
C_YELLOW="\033[33m"
C_CYAN="\033[36m"
C_GRAY="\033[90m"

get_time() {
    local s=""
    local mot="Socrate"
    local couleurs=("255;235;100" "255;215;0" "255;195;0" "230;170;0" "210;140;0" "190;120;0" "170;100;0")
    for ((i=0; i<${#mot}; i++)); do
        s+="\033[38;2;${couleurs[$i]}m${mot:$i:1}"
    done
    s+="${C_RESET}"
    printf "%b" "${s}${C_GRAY}::${C_RESET}${C_GREEN}[$(date +%H:%M:%S)]${C_RESET}"
}

die() {
    spinner_stop "fail" "$1"
    exit 1
}


SPIN_FRAMES=("⣾" "⣽" "⣻" "⢿" "⡿" "⣟" "⣯" "⣷")
SPINNER_PID=""
SPINNER_MSG=""

spinner_start() {
    SPINNER_MSG="$1"
    printf "\033[?25l\033[?7l"
    (
        local i=0
        while true; do
            local frame="${SPIN_FRAMES[$((i % ${#SPIN_FRAMES[@]}))]}"
            printf "\r\033[2K%b ${C_CYAN}%s${C_RESET}  %s" "$(get_time)" "$frame" "$SPINNER_MSG"
            i=$((i+1))
            sleep 0.08
        done
    ) &
    SPINNER_PID=$!
    disown "$SPINNER_PID" 2>/dev/null || true
}

spinner_stop() {
    local status="${1:-ok}"
    local msg="${2:-$SPINNER_MSG}"
    if [[ -n "$SPINNER_PID" ]] && kill -0 "$SPINNER_PID" 2>/dev/null; then
        kill "$SPINNER_PID" 2>/dev/null
        wait "$SPINNER_PID" 2>/dev/null || true
    fi
    SPINNER_PID=""
    printf "\r\033[2K"
    case "$status" in
        ok)   printf "%b ${C_GREEN}✔${C_RESET}  %b\n" "$(get_time)" "$msg" ;;
        fail) printf "%b ${C_RED}✖${C_RESET}  %b\n"   "$(get_time)" "$msg" ;;
        warn) printf "%b ${C_YELLOW}!${C_RESET}  %b\n" "$(get_time)" "$msg" ;;
        *)    printf "%b    %b\n" "$(get_time)" "$msg" ;;
    esac
    printf "\033[?7h\033[?25h"
}

download_with_progress() {
    local url="$1"
    local out="$2"
    local label="$3"
    local bar_width=20

    local total
    total=$(curl -sIL -m 10 "$url"         | awk 'BEGIN{IGNORECASE=1} /^content-length:/ {gsub(/\r/,""); v=$2} END{print v+0}')
    [[ -z "$total" || "$total" == "0" ]] && total=0

    curl -fL -s "$url" -o "$out" &
    local pid=$!

    printf "\033[?25l\033[?7l"

    local i=0
    local min_loops=5
    while kill -0 "$pid" 2>/dev/null || (( i < min_loops )); do
        local cur=0
        [[ -f "$out" ]] && cur=$(stat -f%z "$out" 2>/dev/null || echo 0)

        local pct="0.0" filled=0
        if [[ "$total" -gt 0 ]]; then
            pct=$(awk -v c="$cur" -v t="$total" 'BEGIN{p=(c/t)*100; if(p>100)p=100; printf "%.1f", p}')
            filled=$(awk -v c="$cur" -v t="$total" -v w="$bar_width" 'BEGIN{f=int((c/t)*w); if(f>w)f=w; print f}')
        fi

        local bar=""
        for ((j=0; j<filled; j++));        do bar+="━"; done
        for ((j=filled; j<bar_width; j++)); do bar+="─"; done

        local frame="${SPIN_FRAMES[$((i % ${#SPIN_FRAMES[@]}))]}"
        printf "\r\033[2K%b ${C_CYAN}%s${C_RESET} %s ${C_GREEN}%s${C_RESET} ${C_BOLD}%5s%%${C_RESET}"             "$(get_time)" "$frame" "$label" "$bar" "$pct"
        i=$((i+1))
        sleep 0.1

        if ! kill -0 "$pid" 2>/dev/null && (( i >= min_loops )); then
            break
        fi
    done
    wait "$pid" 2>/dev/null; local rc=$?

    printf "\r\033[2K"
    if [[ $rc -eq 0 ]]; then
        local bar=""
        for ((j=0; j<bar_width; j++)); do bar+="━"; done
        printf "%b ${C_GREEN}✔${C_RESET} %s ${C_GREEN}%s${C_RESET} ${C_BOLD}100.0%%${C_RESET}\n"             "$(get_time)" "$label" "$bar"
    else
        printf "%b ${C_RED}✖${C_RESET} %s failed\n" "$(get_time)" "$label"
    fi

    printf "\033[?7h\033[?25h"
    return $rc
}

log() { printf "%b %b\n" "$(get_time)" "$1"; }

banner() {
    local line="────────────────────────────────────────────"
    echo ""
    printf "${C_GRAY}%s${C_RESET}\n" "$line"
    printf "  %b  ${C_BOLD}Installer (prov)${C_RESET}\n" "$(printf "\033[38;2;255;215;0m%s\033[0m" "Socrate")"
    printf "${C_GRAY}%s${C_RESET}\n" "$line"
    echo ""
}

detect_arch() {
    local os arch
    os=$(uname -s); arch=$(uname -m)
    if [[ "$os" == "Darwin" ]]; then
        if [[ "$(sysctl -n sysctl.proc_translated 2>/dev/null)" == "1" ]]; then
            arch="arm64"
        fi
    fi
    case "$arch" in
        arm64|aarch64) echo "arm" ;;
        x86_64|amd64)  echo "intel" ;;
        *)             echo "unknown" ;;
    esac
}

killall -9 Roblox       2>/dev/null
killall -9 RobloxPlayer 2>/dev/null
killall -9 Socrate      2>/dev/null

banner

[[ "$(uname -s)" == "Darwin" ]] || die "macOS only"

spinner_start "checking versions..."
MAC_VERSION=$(curl -fsS -m 8 -H "User-Agent: WEAO-3PService" "https://weao.xyz/api/versions/current" | jq -r '.Mac' 2>/dev/null)
UPDATED_FOR_ROBLOX_V=$(curl -fsS -m 8 "https://www.joinsocrate.com/api/version/roblox-mac" | jq -r '.Socrate.Updated_for_roblox_v' 2>/dev/null)
[[ -z "$MAC_VERSION" || "$MAC_VERSION" == "null" ]] && MAC_VERSION="unknown"
[[ -z "$UPDATED_FOR_ROBLOX_V" || "$UPDATED_FOR_ROBLOX_V" == "null" ]] && UPDATED_FOR_ROBLOX_V="unknown"
spinner_stop ok "versions fetched"

log "latest roblox version : ${C_BOLD}${MAC_VERSION}${C_RESET}"
log "socrate updated for   : ${C_BOLD}${UPDATED_FOR_ROBLOX_V}${C_RESET}"


if [[ "$MAC_VERSION" != "unknown" && "$UPDATED_FOR_ROBLOX_V" != "unknown" && "$MAC_VERSION" != "$UPDATED_FOR_ROBLOX_V" ]]; then
    echo ""
    printf "  ${C_YELLOW}⚠  Socrate is OUTDATED${C_RESET}\n"
    printf "  ${C_GRAY}Roblox is on ${MAC_VERSION} but Socrate supports ${UPDATED_FOR_ROBLOX_V}.${C_RESET}\n"
    printf "  ${C_GRAY}It may not work until an update is released.${C_RESET}\n"
    echo ""
    printf "%b " "$(get_time)"
    read -r -p "Continue anyway? [y/N]: " cont </dev/tty
    case "$cont" in
        y|Y|yes|YES) log "continuing..." ;;
        *) die "aborted by user" ;;
    esac
else
    log "${C_GREEN}socrate is up to date${C_RESET}"
fi


spinner_start "detecting architecture..."
sleep 0.4
archi=$(detect_arch)
if [[ "$archi" == "arm" ]]; then
    spinner_stop ok "detected ARM (Apple Silicon)"
elif [[ "$archi" == "intel" ]]; then
    spinner_stop ok "detected Intel"
else
    spinner_stop fail "unsupported architecture"
    exit 1
fi

if [[ "$archi" == "intel" ]]; then
    echo ""
    printf "  ${C_RED}✖  not supported${C_RESET}\n"
    printf "  ${C_GRAY}This build is Apple Silicon only.${C_RESET}\n"
    echo ""
    exit 1
fi

ZIP_URL="https://files.catbox.moe/5zg22s.zip"
ROBLOX_API="https://clientsettingscdn.roblox.com/v2/client-version/MacPlayer"
INSTALL_DIR="/Applications"
ROBLOX_APP="${INSTALL_DIR}/Roblox.app"
ROBLOX_ZIP_URL_BASE="https://setup.rbxcdn.com/mac/arm64"

WORKDIR="$(mktemp -d -t nyxolz)"
ZIP_PATH="${WORKDIR}/app.zip"

MOUNT_PATH=""
SUDO_KEEPALIVE_PID=""

cleanup() {
    [[ -n "$SPINNER_PID" ]] && kill "$SPINNER_PID" 2>/dev/null
    printf "\033[?7h\033[?25h"
    [ -n "${MOUNT_PATH}" ] && [ -d "${MOUNT_PATH}" ] && hdiutil detach "${MOUNT_PATH}" -quiet 2>/dev/null
    [ -n "${SUDO_KEEPALIVE_PID}" ] && kill "${SUDO_KEEPALIVE_PID}" 2>/dev/null
    rm -rf "${WORKDIR}"
}
trap cleanup EXIT INT TERM

echo ""
log "${C_CYAN}admin access required${C_RESET} — enter your mac password if asked"
sudo -v || die "admin permission denied"
(
    while true; do
        sudo -n true
        sleep 30
        kill -0 "$$" 2>/dev/null || exit
    done
) &
SUDO_KEEPALIVE_PID=$!
disown "$SUDO_KEEPALIVE_PID" 2>/dev/null || true
log "${C_GREEN}admin granted${C_RESET}"

spinner_start "removing old roblox..."
sudo -n killall -9 Roblox 2>/dev/null
sudo -n rm -rf "/Applications/Roblox.app"
sudo -n rm -rf "/Applications/RobloxPlayer.app"
sudo -n rm -rf "/Applications/Socrate.app"
spinner_stop ok "old installs removed"

download_with_progress "${ZIP_URL}" "${ZIP_PATH}" "downloading app" || die "failed downloading app"
[ -f "${ZIP_PATH}" ] || die "missing zip"

spinner_start "unpacking app..."
unzip -o -q "${ZIP_PATH}" -d "${WORKDIR}/extract" </dev/null || { spinner_stop fail "unzip failed"; exit 1; }
APP_SRC="$(find "${WORKDIR}/extract" -path '*__MACOSX*' -prune -o -name '*.app' -type d -print | head -n 1)"
[ -n "${APP_SRC}" ] || die "no app found in zip"
APP_NAME="$(basename "${APP_SRC}")"
TARGET_PATH="${INSTALL_DIR}/${APP_NAME}"
spinner_stop ok "app unpacked"

spinner_start "installing ${APP_NAME}..."
sudo -n rm -rf "${TARGET_PATH}"
sudo -n cp -R "${APP_SRC}" "${INSTALL_DIR}/" || { spinner_stop fail "install failed"; exit 1; }
spinner_stop ok "${APP_NAME} installed"

spinner_start "removing quarantine..."
sudo -n xattr -rd com.apple.quarantine "${TARGET_PATH}" 2>/dev/null || true
sudo -n xattr -cr "${TARGET_PATH}"
spinner_stop ok "quarantine removed"

spinner_start "launching ${APP_NAME}..."
sleep 1
open "${TARGET_PATH}"
spinner_stop ok "${APP_NAME} launched"

spinner_start "fetching roblox build info..."
RO_VERSION=$(curl -fsS -m 10 "${ROBLOX_API}" | grep -oE '"clientVersionUpload":"[^"]*"' | cut -d'"' -f4)
[[ -z "$RO_VERSION" ]] && { spinner_stop fail "could not fetch roblox version"; exit 1; }
spinner_stop ok "roblox build : ${RO_VERSION}"

URL="${ROBLOX_ZIP_URL_BASE}/${RO_VERSION}-RobloxPlayer.zip"
OUT="/tmp/RobloxPlayer.zip"
download_with_progress "$URL" "$OUT" "downloading roblox " || die "failed downloading roblox"

spinner_start "unpacking roblox..."
cd /tmp || die "cannot cd /tmp"
unzip -o -q "$OUT" </dev/null || { spinner_stop fail "unzip failed"; exit 1; }
mv "/tmp/RobloxPlayer.app" "/Applications/Roblox.app"
rm -f "$OUT"
[ -d "${ROBLOX_APP}" ] || { spinner_stop fail "roblox install failed"; exit 1; }

sudo -n rm -rf "${ROBLOX_APP}/Contents/MacOS/RobloxPlayerInstaller.app" 2>/dev/null || true

spinner_stop ok "roblox installed"

spinner_start "preparing roblox..."
sudo -n xattr -cr "${ROBLOX_APP}" || true
sudo -n codesign --force --deep --sign - "${ROBLOX_APP}" 2>/dev/null || true
spinner_stop ok "roblox prepared"

spinner_start "launching roblox..."
open "/Applications/Roblox.app"
sleep 5
spinner_stop ok "roblox launched"

echo ""
printf "  ${C_GREEN}✔  All done — cracked by nyxolz${C_RESET}\n"
echo ""
