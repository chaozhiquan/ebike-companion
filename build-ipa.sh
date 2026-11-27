#!/bin/bash
set -euo pipefail
SDK_PATH=$(xcrun --sdk iphoneos --show-sdk-path)
swift build -c release --sdk "$SDK_PATH" --triple arm64-apple-ios16.0
BIN_DIR=$(swift build -c release --sdk "$SDK_PATH" --triple arm64-apple-ios16.0 --show-bin-path)
rm -rf Payload EBikeCompanion.app EBikeCompanion.ipa
mkdir -p EBikeCompanion.app
cp "$BIN_DIR/EBikeCompanion" EBikeCompanion.app/
cp Info.plist EBikeCompanion.app/
# 编译启动屏（缺了它系统会按老款小屏尺寸缩放，出现上下黑边）
if [ -f LaunchScreen.storyboard ]; then
  xcrun ibtool --errors --warnings --notices --compile EBikeCompanion.app/LaunchScreen.storyboardc LaunchScreen.storyboard
fi
# SwiftPM 资源包（如车辆图），存在时一并装入
for b in "$BIN_DIR"/*.bundle; do
  [ -e "$b" ] && cp -R "$b" EBikeCompanion.app/
done
printf 'APPL????' > EBikeCompanion.app/PkgInfo
mkdir -p Payload
cp -R EBikeCompanion.app Payload/
zip -qry EBikeCompanion.ipa Payload
ls -la EBikeCompanion.ipa
