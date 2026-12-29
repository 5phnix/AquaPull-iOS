# TideFetch iOS

![iOS 17+](https://img.shields.io/badge/iOS-17.0%2B-0284c7?style=flat-square&logo=apple)
![SwiftUI](https://img.shields.io/badge/SwiftUI-5.10-06b6d4?style=flat-square&logo=swift)
![Build](https://img.shields.io/github/actions/workflow/status/5phnix/CrimsonFetch-iOS/ios-build.yml?style=flat-square&label=IPA%20Build)

A **Living Water-Flow** multi-engine iOS download manager built with **SwiftUI** — designed for sideloading via **AltStore**, **SideStore**, or **TrollStore**.

## Key Features
- **Living Water-Flow Interface:** Every download card acts as a translucent glass vessel that visibly fills with rippling water and streaming droplets as data arrives, calming to stillness when paused.
- **All-Source Downloading:** Direct HTTP/HTTPS URLs, Magnet links, `.torrent` files, HLS streams, and a built-in `WKWebView` Browser Sniffer.
- **Dual-Engine Architecture:**
  - **Multi-Part HTTP Engine:** Splits downloads into up to 32 parallel `Range` streams with dynamic work-stealing.
  - **Background Daemon Handoff:** Hands active HTTP/HTTPS transfers to iOS `URLSessionConfiguration.background` (`nsurlsessiond`) so downloads continue in the background and even when the app is closed.
  - **Torrent Engine:** Protocol-driven BitTorrent layer (ready for `libtorrent` XCFramework or Rust `librqbit` via UniFFI) with `.fastresume` disk checkpointing.
- **3 Aquatic Themes:** **Deep Abyss**, **Glacier Glass**, and **Biolume**.
- **Apple Files.app Integration:** `UIFileSharingEnabled` + `LSSupportsOpeningDocumentsInPlace` enabled out of the box.

## Architecture
```mermaid
flowchart TD
    A["Input: Direct URL / Magnet / .torrent / Browser Sniffer"] --> B["DownloadCoordinator"]
    B -->|"HTTP / HTTPS"| C["MultiPartHTTPDownloader (Range Streams)"]
    C -->|"Background / Closed"| D["BackgroundURLSessionManager (nsurlsessiond)"]
    B -->|"Magnet / .torrent"| E["TorrentEngineProtocol + FastResumeStore"]
    C & D & E --> F["Files.app Synced Vault"]
```

## Building & Sideloading
1. **GitHub Actions (No Mac Required):** Every push to `main` triggers `.github/workflows/ios-build.yml` on a macOS runner and outputs `CrimsonFetch-unsigned.ipa` as a downloadable workflow artifact.
2. **Sideload on iPhone:** Download the `.ipa` artifact from the **Actions** tab and install/sign it using **AltStore**, **SideStore**, or **TrollStore**.
3. **Local Xcode Build (macOS):**
   ```bash
   brew install xcodegen
   xcodegen generate
   open CrimsonFetch.xcodeproj
   ```
