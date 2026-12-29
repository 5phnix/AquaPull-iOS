#!/usr/bin/env bash
set -euo pipefail

# Builds a native Rust librqbit XCFramework for iOS (arm64 + Simulator) using UniFFI.
# Run on macOS with Xcode + Rustup installed:
#   rustup target add aarch64-apple-ios aarch64-apple-ios-sim

echo "1. Clone or update librqbit-ios wrapper..."
echo "2. cargo build --release --target aarch64-apple-ios"
echo "3. cargo build --release --target aarch64-apple-ios-sim"
echo "4. xcodebuild -create-xcframework ... -output Frameworks/LibrqbitFFI.xcframework"
