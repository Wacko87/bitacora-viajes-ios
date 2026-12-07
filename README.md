<div align="center">
  <img src="BitacoraViajes/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png" width="112" height="112" alt="Bitácora de Viajes App Icon" />
  <h1>Bitácora de Viajes</h1>
  <p><strong>Offline-first native iOS expedition journal, 3D numismatic cabinet, and multicurrency expense splitter for couples.</strong></p>

  <p>
    <img src="https://img.shields.io/badge/Swift-6.0-F05138?style=for-the-badge&logo=swift&logoColor=white" alt="Swift 6.0" />
    <img src="https://img.shields.io/badge/iOS-17.0%2B-007AFF?style=for-the-badge&logo=apple&logoColor=white" alt="iOS 17+" />
    <img src="https://img.shields.io/badge/SwiftData-Offline--First-5856D6?style=for-the-badge" alt="SwiftData Offline-First" />
    <img src="https://img.shields.io/badge/AppSec-Hardened-10B981?style=for-the-badge" alt="AppSec Hardened" />
    <img src="https://img.shields.io/badge/Tests-14%20Passing-22C55E?style=for-the-badge" alt="14 Tests Passing" />
    <img src="https://img.shields.io/badge/License-MIT-64748B?style=for-the-badge" alt="MIT License" />
  </p>

  <p>
    <a href="https://wacko87.github.io/bitacora-viajes-ios/">Live Showcase (GitHub Pages)</a> •
    <a href="#visual-preview">Preview</a> •
    <a href="#key-features">Features</a> •
    <a href="#security--privacy">Security</a> •
    <a href="#architecture">Architecture</a> •
    <a href="#getting-started">Getting Started</a>
  </p>
</div>

---

## Visual Preview

<div align="center">
  <table>
    <tr>
      <th align="center">Expeditions &amp; Dual-Voice Journal</th>
      <th align="center">3D Numismatic Cabinet</th>
    </tr>
    <tr>
      <td align="center">
        <img src="assets/screenshots/expeditions_preview.png" width="300" alt="Expediciones y Crónica" />
      </td>
      <td align="center">
        <img src="assets/screenshots/cabinet_preview.png" width="300" alt="Gabinete Numismático 3D" />
      </td>
    </tr>
  </table>
  <sub>All screenshots use built-in demo data generated on first launch.</sub>
</div>

---

## Key Features

| Module | Highlights |
| :--- | :--- |
| **Dual-Voice Chronicles** | Side-by-side daily journaling from two traveler viewpoints, chronological timeline, and historical/forecast weather via Open-Meteo (`archive` + `forecast` fallback). |
| **3D Numismatic Cabinet** | 180° interactive coin and banknote flip cards with Metal-backed rendering (120Hz ProMotion) and `Vision` + `CoreImage` circular coin isolation. |
| **Expense Splitter & Charts** | Multicurrency expenses with custom EUR exchange rates, automated 50/50 or 100% settlement, and interactive `Swift Charts` donut analytics. |
| **Editorial PDF Export** | Generates printable travel books (`PDFKit`) combining chronicles, weather summaries, and numismatic highlights. |
| **Live Activities & Intents** | Lock Screen & Dynamic Island journey tracking (`ActivityKit`) and Siri Shortcuts (`AppIntents`). |
| **Encrypted Vault Backup** | Export trips, chronicles, artifacts, and expenses as plain JSON or password-protected **AES-256-GCM (HKDF-SHA256)** archives. |

---

## Security & Privacy

Built with a strict **Zero-Telemetry, Offline-First** architecture:

- **Hardware Keychain Storage:** API tokens and biometric lock state stored with `kSecAttrAccessibleWhenUnlockedThisDeviceOnly` (no unencrypted `UserDefaults` flags).
- **Biometric Lockout & Privacy Curtain:** Face ID / Touch ID / Optic ID (`LocalAuthentication`) with progressive cooldown after 3+ failed attempts and an automatic **App Switcher privacy curtain** on `.inactive`.
- **Hardened Networking:** Strict ATS (`NSAllowsArbitraryLoads = false`), HTTPS-only enforcement, loopback/link-local host blocking, rate limiting, and `URLSessionConfiguration.ephemeral` (zero disk cache/cookies).
- **Memory & Payload Guards:** `ImageIO` downsampling (`CGImageSourceCreateThumbnailAtIndex`) with a strict 30 MB raw payload limit and `NSCache` UI decoding.
- **Privacy Manifest:** [`PrivacyInfo.xcprivacy`](BitacoraViajes/Resources/PrivacyInfo.xcprivacy) declaring `NSPrivacyTracking = false` and `CA92.1`.

---

## Architecture

```mermaid
flowchart LR
  Views["SwiftUI Views"] --> VMs["@Observable @MainActor ViewModels"]
  VMs --> Models["SwiftData (@Model) Offline-First"]
  VMs --> Services["Services (Keychain, Biometrics, ImageCache, CryptoKit Backup)"]
  VMs --> Network["WeatherService / APISyncService (HTTPS + Ephemeral)"]
```

<details>
<summary><strong>Project Directory Layout</strong></summary>

```text
bitacora-viajes-ios/
├── BitacoraViajes/
│   ├── BitacoraViajesApp.swift       # App entry point, SwiftData local container & safe fallback
│   ├── Intents/                      # AppIntents & Siri Shortcuts entities
│   ├── LiveActivities/               # ActivityKit attributes & OSLog manager
│   ├── Models/                       # Trip, TripLog, Artifact, TripPhoto, TripExpense, CountryCatalog
│   ├── Resources/                    # Assets, Info.plist, PrivacyInfo.xcprivacy, Localizable.xcstrings
│   ├── Services/                     # Keychain, Biometrics, ImageCache, ImageOptimizer, CoinScanner, VaultBackup, Weather, PDF
│   ├── ViewModels/                   # @Observable @MainActor state management
│   ├── Views/                        # Modular SwiftUI views (Trips, Numismatics, Vitrina, Passport, Settings)
│   └── Widgets/                      # WidgetKit definitions
├── BitacoraViajesTests/              # Swift Testing suite (14 unit & security tests)
├── docs/                             # Architecture, App Store readiness & GitHub Pages site
├── assets/screenshots/               # Demo visual previews
├── project.yml                       # XcodeGen single source of truth
├── PRIVACY.md                        # On-device privacy policy
└── .github/workflows/ci.yml          # GitHub Actions macOS build & test workflow
```

</details>

---

## Getting Started

### Prerequisites
- macOS 14.0+ & Xcode 16.0+ (Swift 6.0)
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`)

### Build & Run Locally

```bash
git clone https://github.com/Wacko87/bitacora-viajes-ios.git
cd bitacora-viajes-ios
xcodegen generate
open BitacoraViajes.xcodeproj
```

### Run Test Suite

```bash
xcodebuild test \
  -project BitacoraViajes.xcodeproj \
  -scheme BitacoraViajes \
  -destination "platform=iOS Simulator,name=iPhone 18 Pro"
```

---

## License

Released under the [MIT License](LICENSE).
