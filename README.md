# CrimsonFetch iOS

A dark-luxury, multi-engine iOS download manager inspired by [BloodLust](https://github.com/yappologistic/BloodLust) — built with **SwiftUI** for sideloading (AltStore / SideStore / TrollStore).

## Features
- **All-Source Downloading:** Direct HTTP/HTTPS URLs, Magnet links, `.torrent` files, HLS streams, and a built-in `WKWebView` Browser Sniffer.
- **Dual-Engine Architecture:**
  - **Multi-Part HTTP Engine:** Splits downloads into up to 32 parallel `Range` connections with dynamic work-stealing.
  - **Background Daemon Handoff:** Hands active HTTP/HTTPS downloads to iOS `URLSessionConfiguration.background` (`nsurlsessiond`) so transfers continue even when the app is backgrounded or closed.
  - **Torrent Engine:** Protocol-driven BitTorrent layer (ready for `libtorrent` XCFramework or Rust `librqbit` UniFFI) with `.fastresume` disk checkpointing and Live Activity support.
- **BloodLust-Inspired UI:**
  - **Blood Orb Gauge** & live speed sparkline.
  - **24-Segment Radial Rose Visualizer** showing individual HTTP chunks or torrent pieces.
  - **3 Built-in Themes:** Crimson Obsidian, Midnight Slate, and Warm Parchment.
- **Apple Files.app Integration:** `UIFileSharingEnabled` + `LSSupportsOpeningDocumentsInPlace` enabled out of the box.

## Building on macOS (or GitHub Actions)
This repo uses [XcodeGen](https://github.com/yonaskolb/XcodeGen) and includes `.github/workflows/ios-build.yml` to produce an unsigned `.ipa` on GitHub's macOS runners.

```bash
brew install xcodegen
xcodegen generate
open CrimsonFetch.xcodeproj
```
