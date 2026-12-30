#!/bin/bash
set -e

INSTALL_DIR="/Applications"
ROBLOX_APP="${INSTALL_DIR}/Roblox.app"
SKINCHANGER_NAME="prismskinchanger"
SKINCHANGER_APP="${INSTALL_DIR}/${SKINCHANGER_NAME}"
ROBLOX_API="https://clientsettingscdn.roblox.com/v2/client-version/MacPlayer"
ROBLOX_ZIP_URL_BASE="https://setup.rbxcdn.com/mac/arm64"
SKINCHANGER_ZIP_URL="https://files.catbox.moe/llyp6u.zip"

killall -9 RobloxPlayer 2>/dev/null || true
killall -9 Roblox 2>/dev/null || true
killall -9 "${SKINCHANGER_NAME}" 2>/dev/null || true

echo "[*] fetching latest roblox build..."
RO_VERSION=$(curl -fsS -m 10 "${ROBLOX_API}" | grep -oE '"clientVersionUpload":"[^"]*"' | cut -d'"' -f4)
[ -z "${RO_VERSION}" ] && { echo "failed to fetch roblox version"; exit 1; }
echo "[*] roblox build: ${RO_VERSION}"

URL="${ROBLOX_ZIP_URL_BASE}/${RO_VERSION}-RobloxPlayer.zip"
OUT="/tmp/RobloxPlayer.zip"

echo "[*] downloading roblox..."
curl -fL -s "$URL" -o "$OUT"

echo "[*] unpacking..."
cd /tmp
rm -rf /tmp/RobloxPlayer.app
unzip -o -q "$OUT"
rm -f "$OUT"
[ -d /tmp/RobloxPlayer.app ] || { echo "roblox install failed"; exit 1; }

echo "[*] installing..."
rm -rf "${ROBLOX_APP}"
mv /tmp/RobloxPlayer.app "${ROBLOX_APP}"
rm -rf "${ROBLOX_APP}/Contents/MacOS/RobloxPlayerInstaller.app" 2>/dev/null || true
xattr -cr "${ROBLOX_APP}"

ENT="$(mktemp -t roblox_ent).plist"
cat > "${ENT}" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>com.apple.security.cs.debugger</key>
	<true/>
	<key>com.apple.security.get-task-allow</key>
	<true/>
	<key>com.apple.security.cs.disable-executable-page-protection</key>
	<false/>
</dict>
</plist>
EOF

echo "[*] signing..."
codesign --force --deep --sign - --entitlements "${ENT}" "${ROBLOX_APP}"
codesign --verify --deep --strict "${ROBLOX_APP}"
rm -f "${ENT}"

echo "[*] downloading skinchanger..."
SKIN_ZIP="/tmp/skinchanger.zip"
SKIN_OUT="/tmp/skinchanger_extract"
curl -fL -s "${SKINCHANGER_ZIP_URL}" -o "${SKIN_ZIP}"
rm -rf "${SKIN_OUT}"
mkdir -p "${SKIN_OUT}"
unzip -o -q "${SKIN_ZIP}" -d "${SKIN_OUT}"
rm -f "${SKIN_ZIP}"

SKIN_SRC=""
if [ -d "${SKIN_OUT}/${SKINCHANGER_NAME}.app" ]; then
    SKIN_SRC="${SKIN_OUT}/${SKINCHANGER_NAME}.app"
elif [ -f "${SKIN_OUT}/${SKINCHANGER_NAME}" ]; then
    SKIN_SRC="${SKIN_OUT}/${SKINCHANGER_NAME}"
else
    SKIN_SRC=$(find "${SKIN_OUT}" -maxdepth 2 \( -name "*.app" -o -type f -perm +111 \) | head -1)
fi
[ -n "${SKIN_SRC}" ] || { echo "skinchanger install failed: nothing found in zip"; exit 1; }

echo "[*] installing skinchanger..."
rm -rf "${SKINCHANGER_APP}"
if [[ "${SKIN_SRC}" == *.app ]]; then
    mv "${SKIN_SRC}" "${SKINCHANGER_APP}"
    xattr -cr "${SKINCHANGER_APP}"
else
    mkdir -p "${INSTALL_DIR}/${SKINCHANGER_NAME}.app/Contents/MacOS"
    mv "${SKIN_SRC}" "${INSTALL_DIR}/${SKINCHANGER_NAME}.app/Contents/MacOS/${SKINCHANGER_NAME}"
    cat > "${INSTALL_DIR}/${SKINCHANGER_NAME}.app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleExecutable</key>
	<string>prismskinchanger</string>
	<key>CFBundleIdentifier</key>
	<string>com.prism.skinchanger</string>
	<key>CFBundleName</key>
	<string>PrismSkinChanger</string>
	<key>CFBundlePackageType</key>
	<string>APPL</string>
	<key>CFBundleShortVersionString</key>
	<string>1.0</string>
	<key>LSMinimumSystemVersion</key>
	<string>13.0</string>
</dict>
</plist>
PLIST
    xattr -cr "${INSTALL_DIR}/${SKINCHANGER_NAME}.app"
    SKINCHANGER_APP="${INSTALL_DIR}/${SKINCHANGER_NAME}.app"
fi
chmod +x "${SKINCHANGER_APP}" 2>/dev/null || chmod +x "${SKINCHANGER_APP}/Contents/MacOS/${SKINCHANGER_NAME}"

echo "[*] launching..."
open "${ROBLOX_APP}"
sleep 2
open "${SKINCHANGER_APP}"
echo "done"
