#!/usr/bin/env bash
set -euo pipefail

APP_NAME="WhereAmIP"
BUNDLE_ID="com.whereamip.app"

resolve_version() {
    local raw_version="${VERSION:-}"

    if [ -z "${raw_version}" ]; then
        raw_version="$(git describe --tags --exact-match 2>/dev/null || true)"
    fi

    raw_version="${raw_version#v}"

    if [ -z "${raw_version}" ]; then
        echo "❌ 错误: 未指定 VERSION，且当前提交未指向精确的 Git Tag。" >&2
        echo "用法: VERSION=<semver> ./scripts/build_app.sh (例如: VERSION=1.1.0 ./scripts/build_app.sh)" >&2
        echo "或在精确的语义化版本 Tag 提交上运行 (例如: git checkout v1.1.0)" >&2
        exit 1
    fi

    if [[ ! "${raw_version}" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z-]+(\.[0-9A-Za-z-]+)*)?(\+[0-9A-Za-z-]+(\.[0-9A-Za-z-]+)*)?$ ]]; then
        echo "❌ 错误: 无效的 VERSION 值 '${raw_version}'。必须为有效的语义化版本号 (例如: 1.1.0 或 1.1.0-rc.1)。" >&2
        exit 1
    fi

    printf '%s' "${raw_version}"
}

VERSION="$(resolve_version)"
DIST_DIR="dist"
BUILD_DIR="${DIST_DIR}/${APP_NAME}.app"
DMG_STAGING="${DIST_DIR}/dmg_staging"
DMG_FILENAME="${APP_NAME}-v${VERSION}.dmg"
DMG_PATH="${DIST_DIR}/${DMG_FILENAME}"
CHECKSUMS_PATH="${DIST_DIR}/SHA256SUMS"
CODESIGN_ID="${CODESIGN_IDENTITY:--}"

if [ ! -f "Resources/AppIcon.icns" ]; then
    echo "🎨 [0/5] 正在生成 macOS 应用图标 (Resources/AppIcon.icns)..."
    swift scripts/generate_icon.swift
fi

echo "🔨 [1/5] 正在编译 Release 版本 v${VERSION} (支持 Apple Silicon + Intel 通用二进制)..."
if swift build -c release --arch arm64 --arch x86_64 2>/dev/null; then
    BIN_DIR="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path 2>/dev/null)"
    BIN_PATH="${BIN_DIR}/${APP_NAME}"
    echo "   ✅ 已生成通用二进制 (Universal Binary: arm64 + x86_64)"
else
    swift build -c release
    BIN_DIR="$(swift build -c release --show-bin-path)"
    BIN_PATH="${BIN_DIR}/${APP_NAME}"
    echo "   ✅ 已生成当前架构 Release 二进制"
fi

echo "📦 [2/5] 正在组装 macOS 应用程序包 (${BUILD_DIR})..."
rm -rf "${BUILD_DIR}"
mkdir -p "${BUILD_DIR}/Contents/MacOS"
mkdir -p "${BUILD_DIR}/Contents/Resources"

cp "${BIN_PATH}" "${BUILD_DIR}/Contents/MacOS/${APP_NAME}"
chmod +x "${BUILD_DIR}/Contents/MacOS/${APP_NAME}"

if [ -f "Resources/AppIcon.icns" ]; then
    cp "Resources/AppIcon.icns" "${BUILD_DIR}/Contents/Resources/AppIcon.icns"
fi

cat > "${BUILD_DIR}/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>${APP_NAME}</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleDisplayName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIconName</key>
    <string>AppIcon</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSUserNotificationAlertStyle</key>
    <string>alert</string>
</dict>
</plist>
EOF

echo "🔏 [3/5] 正在对 ${APP_NAME}.app 执行 Ad-hoc 本地代码签名..."
codesign --force --deep --sign "${CODESIGN_ID}" "${BUILD_DIR}"

echo "💿 [4/5] 正在生成 DMG 拖拽安装镜像 (${DMG_PATH})..."
rm -rf "${DMG_STAGING}" "${DMG_PATH}"
mkdir -p "${DMG_STAGING}"
cp -R "${BUILD_DIR}" "${DMG_STAGING}/"
if [ -f "Resources/AppIcon.icns" ]; then
    cp "Resources/AppIcon.icns" "${DMG_STAGING}/.VolumeIcon.icns"
fi
ln -s /Applications "${DMG_STAGING}/Applications"
hdiutil create -volname "${APP_NAME}" -srcfolder "${DMG_STAGING}" -ov -format UDZO "${DMG_PATH}" >/dev/null
rm -rf "${DMG_STAGING}"

echo "🔐 [5/5] 正在生成 SHA-256 校验文件 (${CHECKSUMS_PATH})..."
(cd "${DIST_DIR}" && shasum -a 256 "${DMG_FILENAME}" > SHA256SUMS)

echo ""
echo "🎉 构建与打包完成！产出物列表："
echo "   1. 应用本体     : ${BUILD_DIR}"
echo "   2. DMG 镜像     : ${DMG_PATH}"
echo "   3. SHA-256 校验 : ${CHECKSUMS_PATH}"
