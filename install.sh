#!/bin/bash

DEFAULT_PRISM_URL="https://setup.rbxcdn.com/mac/arm64/version-b1d67a8b6a484cff-RobloxPlayer.zip"
INTEL_PRISM_URL="https://github.com/nyxolz/prism-website/releases/download/y/Prism-intel.zip"
ROBLOX_ARM64_URL="https://setup.rbxcdn.com/mac/arm64/version-445548190fe44ee2-RobloxPlayer.zip"
ROBLOX_INTEL_URL="https://setup.rbxcdn.com/mac/version-445548190fe44ee2-RobloxPlayer.zip"
INTEL_SUPPORTED_VERSION="0.748.0.7481526"
ARM64_SUPPORTED_VERSION="0.749.0.7491426"
APP_NAME="Prism.app"

TEMP_DIR="/tmp/prism-installer"
ZIP_FILE="$TEMP_DIR/Prism.zip"
EXTRACT_DIR="$TEMP_DIR/extracted"
ROBLOX_ZIP="$TEMP_DIR/RobloxPlayer.zip"
ROBLOX_EXTRACT="$TEMP_DIR/roblox-extracted"
ENTITLEMENTS_FILE="$TEMP_DIR/entitlements.plist"

mkdir -p "$TEMP_DIR"

cleanup() {
    rm -rf "$TEMP_DIR"
}

trap cleanup EXIT

BLUE=$(tput setaf 4 2>/dev/null)
CYAN=$(tput setaf 6 2>/dev/null)
GREEN=$(tput setaf 2 2>/dev/null)
RED=$(tput setaf 1 2>/dev/null)
YELLOW=$(tput setaf 3 2>/dev/null)
GRAY=$(tput setaf 8 2>/dev/null)
BOLD=$(tput bold 2>/dev/null)
RESET=$(tput sgr0 2>/dev/null)

download() {
    URL="$1"
    DEST="$2"
    curl -L --fail --progress-bar "$URL" -o "$DEST" 2>/dev/tty
    if [ $? -ne 0 ] || [ ! -s "$DEST" ]; then
        return 1
    fi
    return 0
}

success() { printf "\n  ${GREEN}✓${RESET} $1\n"; }
fail()    { printf "\n  ${RED}✗${RESET} $1\n"; exit 1; }
warn()    { printf "\n  ${YELLOW}!${RESET} $1\n"; }
step()    { printf "\n${BLUE}${BOLD}[$1/$2]${RESET} $3\n\n"; }

MACOS=$(sw_vers -productVersion)

if [ "$(uname -m)" = "arm64" ]; then
    CHIP="Apple Silicon"
    SUPPORTED_VERSION="$ARM64_SUPPORTED_VERSION"
else
    CHIP="Intel"
    SUPPORTED_VERSION="$INTEL_SUPPORTED_VERSION"
fi

MODEL=$(system_profiler SPHardwareDataType 2>/dev/null | awk -F': ' '/Model Name/ {print $2}')
[ -z "$MODEL" ] && MODEL="Unknown Mac"

clear

print_banner() {
    local W=45

    local -a L=(
        "                                           "
        "             %%%            *+             "
        "          %%%%                  -          "
        "       *####       +++******######%-       "
        "      #####     ++       +++******###      "
        "    %#****   =               +++++*****    "
        "   %%#**+  =                   ====+++++   "
        "  %%##**+.        %%@%%@@        ----====  "
        "  ###**+-       ++***#%@@@.       #:-----  "
        "  ******+.     @%.::=+#%%@-:.-     ##------"
        " ++++**+      %%#*.     %#-.:      ##----= "
        " ====-*+     #@%##       ##*.-     **---== "
        " %---:++      @%%%%     @##*+      ***-=== "
        " %%::::++     @@@@@@@  %@@#*+     ****==== "
        "  %%=::.:       =-:.. #%@@%       ++++===  "
        "  %%%##:..         :+*#%         ++++====  "
        "   #####***-                   *++===-==   "
        "    ******++++               *+=====-==    "
        "      +++++++++===       ++++========      "
        "       +++++============+++-======:=       "
        "          ===============-=======          "
        "             -====---:-=======             "
    )

    local -a R=(
        "${BOLD}${BLUE}Prism Installer${RESET}"
        "${GRAY}macOS Roblox External${RESET}"
        ""
        "${BOLD}Developed by:${RESET}"
        "${CYAN}•${RESET} kysonlol      github.com/kysonlol"
        "${CYAN}•${RESET} nyxolz        github.com/nyxolz"
        "${CYAN}•${RESET} sk            github.com/skdidit"
        "${CYAN}•${RESET} Armorix Team  github.com/armorixteam"
        ""
        "${BOLD}Contributors:${RESET}"
        "${CYAN}•${RESET} imeowforcash  github.com/imeowforcash"
        ""
        "${BOLD}Prism:${RESET}"
        "${CYAN}•${RESET} v4.5 Public Beta"
        ""
        "${BOLD}System:${RESET}"
        "${CYAN}•${RESET} macOS $MACOS"
        "${CYAN}•${RESET} $CHIP"
        "${CYAN}•${RESET} $MODEL"
        ""
        "${BOLD}Discord:${RESET}"
        "${CYAN}•${RESET} discord.gg/prismmacos"
    )

    local total=${#L[@]}
    [ ${#R[@]} -gt $total ] && total=${#R[@]}

    for (( i=0; i<total; i++ )); do
        local left="${L[$i]:-}"
        local right="${R[$i]:-}"
        printf "%s  " "$left"
        printf "%b\n" "$right"
    done
}

print_banner

echo ""
printf "${GRAY}────────────────────────────────────────${RESET}\n"

remove_path() {
    TARGET="$1"
    if [ ! -e "$TARGET" ] && [ ! -L "$TARGET" ]; then return 0; fi
    rm -rf "$TARGET" 2>/dev/null || sudo rm -rf "$TARGET" || fail "Could not remove $TARGET"
    success "Removed $TARGET"
}

app_version() {
    defaults read "$1/Contents/Info" CFBundleShortVersionString 2>/dev/null
}

stop_roblox() {
    pkill -9 -f '/Roblox.app/Contents/MacOS/' 2>/dev/null || true
    pkill -9 -f '/RobloxPlayer.app/Contents/MacOS/' 2>/dev/null || true
    pkill -9 -f '/RobloxMenuBar.app/Contents/' 2>/dev/null || true
    defaults delete com.roblox.RobloxPlayerChannel www.roblox.com 2>/dev/null || true
}

remove_old_prism() {
    FOUND=0
    for DIR in "/Applications" "$HOME/Applications"; do
        for TARGET in "$DIR/$APP_NAME" "$DIR/prism.app"; do
            if [ -e "$TARGET" ] || [ -L "$TARGET" ]; then
                remove_path "$TARGET"
                FOUND=1
            fi
        done
    done
    [ "$FOUND" -eq 0 ] && printf "  ${GRAY}No previous Prism installs found${RESET}\n"
}

clean_old_roblox() {
    ROBLOX_APP_PATH=""
    STOPPED=0

    for APP in "/Applications/Roblox.app" "$HOME/Applications/Roblox.app"; do
        [ -d "$APP" ] || continue
        VER=$(app_version "$APP")
        if [ "$VER" = "$SUPPORTED_VERSION" ] && [ -z "$ROBLOX_APP_PATH" ]; then
            ROBLOX_APP_PATH="$APP"
            continue
        fi
        if [ "$STOPPED" -eq 0 ]; then stop_roblox; STOPPED=1; fi
        [ -n "$VER" ] \
            && printf "  ${GRAY}Old version found ($VER) at $APP${RESET}\n" \
            || printf "  ${GRAY}Unrecognized Roblox install at $APP${RESET}\n"
        remove_path "$APP"
    done

    for APP in "/Applications/RobloxPlayer.app" "$HOME/Applications/RobloxPlayer.app"; do
        if [ -d "$APP" ]; then
            if [ "$STOPPED" -eq 0 ]; then stop_roblox; STOPPED=1; fi
            remove_path "$APP"
        fi
    done
}

install_roblox() {
    ROBLOX_URL_TO_USE="$1"
    ROBLOX_DEST="/Applications"

    printf "  ${GRAY}Downloading Roblox $SUPPORTED_VERSION${RESET}\n\n"
    download "$ROBLOX_URL_TO_USE" "$ROBLOX_ZIP" || fail "Failed to download Roblox"
    success "Roblox download complete"

    rm -rf "$ROBLOX_EXTRACT"
    mkdir -p "$ROBLOX_EXTRACT"

    ditto -x -k "$ROBLOX_ZIP" "$ROBLOX_EXTRACT" || fail "Could not extract Roblox zip"

    ROBLOX_SRC=$(find "$ROBLOX_EXTRACT" -name "RobloxPlayer.app" -type d -print -quit)
    [ -z "$ROBLOX_SRC" ] && ROBLOX_SRC=$(find "$ROBLOX_EXTRACT" -name "Roblox.app" -type d -print -quit)
    [ -z "$ROBLOX_SRC" ] && fail "Roblox.app not found in archive"

    success "Extraction complete"

    cp -R "$ROBLOX_SRC" "$ROBLOX_DEST/Roblox.app" 2>/dev/null
    if [ $? -ne 0 ]; then
        sudo cp -R "$ROBLOX_SRC" "$ROBLOX_DEST/Roblox.app" || fail "Failed to install Roblox"
    fi

    [ -d "$ROBLOX_DEST/Roblox.app/Contents/MacOS/RobloxMenuBar.app" ] && \
        remove_path "$ROBLOX_DEST/Roblox.app/Contents/MacOS/RobloxMenuBar.app"

    INSTALLED_VERSION=$(app_version "$ROBLOX_DEST/Roblox.app")
    [ -z "$INSTALLED_VERSION" ] && fail "Could not verify installed Roblox version"

    success "Roblox $INSTALLED_VERSION installed to $ROBLOX_DEST"
    ROBLOX_APP_PATH="$ROBLOX_DEST/Roblox.app"
}

sign_roblox() {
    cat > "$ENTITLEMENTS_FILE" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>com.apple.security.cs.debugger</key>
    <true/>
    <key>com.apple.security.get-task-allow</key>
    <true/>
    <key>com.apple.security.cs.disable-executable-page-protection</key>
    <true/>
</dict>
</plist>
PLIST

    [ -z "$ROBLOX_APP_PATH" ] && fail "Roblox.app not found for signing"
    printf "  ${CYAN}Signing:${RESET} $ROBLOX_APP_PATH\n"

    codesign --force --deep --sign - --entitlements "$ENTITLEMENTS_FILE" "$ROBLOX_APP_PATH" 2>/dev/null \
        || sudo codesign --force --deep --sign - --entitlements "$ENTITLEMENTS_FILE" "$ROBLOX_APP_PATH" \
        || fail "Failed to sign Roblox"

    codesign --verify --deep --strict "$ROBLOX_APP_PATH" 2>/dev/null \
        || sudo codesign --verify --deep --strict "$ROBLOX_APP_PATH" \
        || fail "Failed to verify Roblox signature"

    success "Roblox signed"
}

find_app_bundle() {
    local search_dir="$1"
    local found

    found=$(find "$search_dir" -maxdepth 1 -iname "*.app" -type d \
        ! -path "*/__MACOSX/*" -print -quit 2>/dev/null)
    [ -n "$found" ] && { echo "$found"; return 0; }

    found=$(find "$search_dir" -maxdepth 6 -iname "*.app" -type d \
        ! -path "*/__MACOSX/*" -print -quit 2>/dev/null)
    [ -n "$found" ] && { echo "$found"; return 0; }

    local inner_zip
    inner_zip=$(find "$search_dir" -maxdepth 4 -iname "*.zip" \
        ! -path "*/__MACOSX/*" -print -quit 2>/dev/null)
    if [ -n "$inner_zip" ]; then
        local inner_dir="$search_dir/inner_extracted"
        mkdir -p "$inner_dir"
        ditto -x -k "$inner_zip" "$inner_dir" 2>/dev/null
        found=$(find "$inner_dir" -maxdepth 1 -iname "*.app" -type d \
            ! -path "*/__MACOSX/*" -print -quit 2>/dev/null)
        [ -n "$found" ] && { echo "$found"; return 0; }
        found=$(find "$inner_dir" -maxdepth 6 -iname "*.app" -type d \
            ! -path "*/__MACOSX/*" -print -quit 2>/dev/null)
        [ -n "$found" ] && { echo "$found"; return 0; }
    fi

    local raw_bin
    raw_bin=$(find "$search_dir" -maxdepth 2 -type f \
        ! -path "*/__MACOSX/*" \
        ! -path "*/*.app/*" \
        ! -iname "*.xml" ! -iname "*.plist" ! -iname "*.zip" \
        ! -iname "*.png" ! -iname "*.icns" ! -iname "*.txt" \
        -print -quit 2>/dev/null)
    if [ -n "$raw_bin" ]; then
        local stub="$search_dir/$APP_NAME"
        mkdir -p "$stub/Contents/MacOS"
        cp "$raw_bin" "$stub/Contents/MacOS/Prism"
        chmod +x "$stub/Contents/MacOS/Prism"
        cat > "$stub/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>Prism</string>
    <key>CFBundleIdentifier</key><string>com.prism.macos</string>
    <key>CFBundleName</key><string>Prism</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>4.5</string>
</dict>
</plist>
PLIST
        echo "$stub"
        return 0
    fi

    return 1
}

do_install_prism() {
    INSTALL_DIR="/Applications"

    if [ "$CHIP" = "Apple Silicon" ]; then
        PRISM_URL="$DEFAULT_PRISM_URL"
        ROBLOX_URL="$ROBLOX_ARM64_URL"
    else
        PRISM_URL="$INTEL_PRISM_URL"
        ROBLOX_URL="$ROBLOX_INTEL_URL"
    fi

    step 1 6 "Removing old Prism installs"
    remove_old_prism

    step 2 6 "Checking Roblox $SUPPORTED_VERSION"
    clean_old_roblox

    if [ -n "$ROBLOX_APP_PATH" ]; then
        success "Roblox $SUPPORTED_VERSION already installed"
    else
        warn "No matching Roblox found, installing $SUPPORTED_VERSION"
        install_roblox "$ROBLOX_URL"
    fi

    step 3 6 "Downloading Prism"
    download "$PRISM_URL" "$ZIP_FILE" || fail "Download failed"
    success "Download complete"

    step 4 6 "Extracting Prism"
    mkdir -p "$EXTRACT_DIR"
    ditto -x -k "$ZIP_FILE" "$EXTRACT_DIR" || fail "Could not unzip archive"
    success "Extraction complete"

    step 5 6 "Installing Prism"
    APP_PATH=$(find_app_bundle "$EXTRACT_DIR")

    if [ -z "$APP_PATH" ]; then
        printf "\n  ${RED}✗${RESET} Could not locate app bundle. Archive contents:\n"
        find "$EXTRACT_DIR" -maxdepth 5 ! -path "*/__MACOSX/*" | head -40
        fail "Prism.app not found"
    fi

    printf "  ${GRAY}Found: $APP_PATH${RESET}\n"
    mkdir -p "$INSTALL_DIR"
    chown -R "$(whoami)" "$APP_PATH"

    cp -R "$APP_PATH" "$INSTALL_DIR/$APP_NAME" 2>/dev/null
    if [ $? -ne 0 ]; then
        sudo cp -R "$APP_PATH" "$INSTALL_DIR/$APP_NAME" || fail "Installation failed"
    fi

    success "Prism installed to $INSTALL_DIR"

    step 6 6 "Signing Roblox and clearing quarantine"
    sign_roblox
    xattr -cr "$INSTALL_DIR/$APP_NAME" 2>/dev/null || sudo xattr -cr "$INSTALL_DIR/$APP_NAME"
    success "Quarantine cleared"

    echo ""
    printf "${GREEN}${BOLD}✓ Prism is ready!${RESET}\n"
    printf "${GRAY}Open Prism from Applications.${RESET}\n"
    echo ""
}

do_uninstall_prism() {
    printf "\n${BLUE}${BOLD}[!]${RESET} Uninstalling Prism\n\n"
    REMOVED=0

    for TARGET in "/Applications/$APP_NAME" "$HOME/Applications/$APP_NAME"; do
        if [ -e "$TARGET" ]; then
            remove_path "$TARGET"
            REMOVED=1
        fi
    done

    if [ "$REMOVED" -eq 0 ]; then
        warn "Prism is not installed"
    else
        echo ""
        printf "${GREEN}${BOLD}✓ Prism has been uninstalled.${RESET}\n"
    fi
    echo ""
}

printf "\n${BOLD}What would you like to do?${RESET}\n\n"
printf "  ${CYAN}[1]${RESET} Install Prism\n"
printf "  ${CYAN}[2]${RESET} Uninstall Prism\n"
printf "  ${CYAN}[3]${RESET} Exit Installer\n"
printf "\n  ${GRAY}Enter option:${RESET} "

read -r MAIN_CHOICE < /dev/tty

case "$MAIN_CHOICE" in
    1)
        printf "\n${GRAY}────────────────────────────────────────${RESET}\n"
        do_install_prism
        ;;
    2)
        printf "\n${GRAY}────────────────────────────────────────${RESET}\n"
        do_uninstall_prism
        ;;
    3)
        echo ""
        printf "${GRAY}Exiting installer.${RESET}\n"
        echo ""
        exit 0
        ;;
    *)
        fail "Invalid option"
        ;;
esac
