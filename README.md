<p align="center">
  <img src="screenshots/banner.png" alt="TonerMenuBar: Printer toner, trays and page counts in the menu bar." width="100%">
</p>

<p align="center">
  <a href="https://github.com/baldwinsung/toner-menubar/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/baldwinsung/toner-menubar?color=2ea043"></a>
  <a href="https://github.com/baldwinsung/toner-menubar/actions/workflows/build.yml"><img alt="CI" src="https://github.com/baldwinsung/toner-menubar/actions/workflows/build.yml/badge.svg"></a>
  <img alt="macOS" src="https://img.shields.io/badge/macOS-000000?logo=apple">
  <img alt="Swift" src="https://img.shields.io/badge/Swift-native-F05138?logo=swift&logoColor=white">
  <img alt="SNMP" src="https://img.shields.io/badge/SNMP-555555">
  <a href="LICENSE"><img alt="MIT License" src="https://img.shields.io/badge/license-MIT-8957e5"></a>
</p>

```bash
curl -fsSL https://raw.githubusercontent.com/baldwinsung/toner-menubar/main/install.sh | bash
```

Installs as `/Applications/TonerMenuBar.app` (called MacTonerMenuBar before
2026-12-28, and SimpleTonerBar before that; the installer removes old copies,
settings carry over).

A lightweight macOS menu bar utility that auto-discovers network printers and displays toner levels, paper tray status, and page counts via SNMP.

> ⚠️ **Disclaimer:** This software is provided "as is", without warranty of any kind. The author(s) are not liable for any damages or issues arising from the use of this software. Use at your own risk. See [LICENSE](LICENSE) for full details.

> 🤖 **AI Disclosure:** This project was created with assistance from [Claude](https://claude.ai) by Anthropic.
<img src="screenshots/toner-menubar.png" width="460" alt="Mock-up of the menu: toner levels, trays, page count, poll status (made-up values)">

## Menu Bar

The menu bar shows a compact, color-coded summary of toner levels with colored circles matching each supply:

`🖨️ ●78 ●64 ●59 ●61`

Hover over the icon for a tooltip with printer IP, page count, and last update time.

## Dropdown Menu

Click the menu bar icon to see:

- **Toner details** — full supply name, percentage, and raw level/capacity (e.g., `Black: 78% (156/200)`) with colored indicators
- **Paper tray status** — tray name, percentage, and level/capacity
- **Page count** — total pages printed
- **Last polled** — relative and absolute timestamp of the last poll

## Features

- **Auto-discovery** — automatically finds printers on your network, no manual IP configuration needed
- **SNMP monitoring** — uses SNMPv2c (RFC 3805 Printer MIB) to read toner levels, paper trays, and page counts
- **Color-coded display** — colored circles for Black, Cyan, Magenta, and Yellow in both the menu bar and dropdown
- **Configurable poll schedule** — choose from Twice Daily (10am & 7pm), Every Hour, Every 6 Hours, or Once Daily (10am)
- **Low toner warnings** — when a printer stops giving a percentage near the end of a cartridge, shows "very low, replace soon" from its own alert instead of a question mark
- **Help → Copy Summary** (⌘C) — copies versions, levels, printer alerts and what the last search saw as text, for a chat or a bug report. Includes the printer's IP address
- **Help → Check for Updates** — installs new releases from GitHub
- **Manual refresh** — poll on demand via the dropdown menu (Cmd+R)
- **Open at Login** — toggle to launch automatically on login
- **Move to Applications** — on first launch, offers to install itself to `/Applications`
- **Offline detection** — shows "Offline" when the printer is unreachable
- **Menu bar only** — runs as a background utility with no Dock icon

## Requirements

- macOS 13+
- Xcode 15+ (for building)
- A network printer with SNMP enabled (community string: `public`)

## Install / upgrade

```bash
curl -fsSL https://raw.githubusercontent.com/baldwinsung/toner-menubar/main/install.sh | bash
```

Downloads the latest [release](https://github.com/baldwinsung/toner-menubar/releases)
(universal, signed with a fixed self-signed certificate), checks its SHA-256, quits the running app, removes
older copies (including `MacTonerMenuBar.app` and `SimpleTonerBar.app`), installs to `/Applications` and
relaunches. Settings carry over. Behind a proxy, `export https_proxy=…` first.

Every push to `main` builds on GitHub Actions (macOS) and publishes release
`v<VERSION>.<commit count>`.

From source instead (Xcode command line tools): `./build.sh`.

To launch after installing:

```bash
open /Applications/TonerMenuBar.app
```

### Options

The installer adds the app to **Open at Login**; turn it off any time in the
app's menu. Updates from the app's menu keep your choice. To install without
changing Open at Login:

```bash
curl -fsSL https://raw.githubusercontent.com/baldwinsung/toner-menubar/main/install.sh | bash -s -- --no-login
```

## Uninstall

```bash
curl -fsSL https://raw.githubusercontent.com/baldwinsung/toner-menubar/main/uninstall.sh | bash
```

Quits TonerMenuBar, takes it out of Open at Login and removes it (also copies under
earlier names). Your settings are kept. Add options after `bash -s --`:

| Option | What it does |
|---|---|
| `--purge` | also removes its settings, caches and permissions |
| `--dry-run` | shows what would be removed, changes nothing |

## Build from Source

**Xcode:** Open `Package.swift` and run the `TonerMenuBar` target.

**CLI (development):**

```bash
swift build
swift run TonerMenuBar
```

## Dependencies

- [SwiftSnmpKit](https://github.com/darrellroot/SwiftSnmpKit) — SNMPv2c/v3 client library

## Verified Printers

 - HP Color LaserJet Pro 3201

## Built with

This project was built with [Claude Code](https://claude.ai/code).
