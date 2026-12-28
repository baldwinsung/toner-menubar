# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

TonerMenuBar is a macOS menu bar utility that monitors printer toner/supply levels. It displays toner percentages (e.g., "B78 C64 M59 Y61") in the system menu bar with configurable printer IP and refresh interval.

## Build & Run

- **Requires:** Xcode 15+, macOS 13+
- **Build:** Open `Package.swift` in Xcode and run the `TonerMenuBar` target
- **CLI build:** `swift build`
- **CLI run:** `swift run TonerMenuBar`
- **App bundle:** `./bundle.sh` → `dist/TonerMenuBar.app`; `./build.sh` also installs it. CI (`.github/workflows/build.yml`) publishes a release with `install.sh` on every push to main, signed with a fixed self-signed certificate from the Actions secrets `MACAPPS_SIGNING_P12`/`MACAPPS_SIGNING_P12_PASSWORD` (ad-hoc without them; locally `SIGN_IDENTITY` picks the identity). The same certificate signs windowlayout-menubar; changing it makes macOS treat the app as a new one.

Swift Package Manager executable with no external dependencies (uses Foundation, AppKit, SwiftUI).

## Architecture

The app combines AppKit (menu bar via `NSStatusItem`) with SwiftUI (settings window):

- **TonerMenuBarApp.swift** — `@main` entry point, bridges to AppDelegate and hosts SwiftUI Settings scene
- **AppDelegate.swift** — Manages the `NSStatusItem`, refresh timer, and menu bar display. Orchestrates `TonerMonitor` and updates the menu bar title/tooltip/context menu
- **PrinterDiscovery.swift** — Bonjour browse (`_ipp`/`_ipps`) plus the Mac's own printer list (`lpstat`); first hit wins. Everything stays on the main queue: a `NetService` made on a background queue never gets its address (the bug fixed 2026-12-28)
- **TonerMonitor.swift** — SNMP (Printer MIB), falling back to **IPPMonitor.swift**; reads the alert table to name a low cartridge (`SupplyCondition`)
- **Updater.swift** — Help → Check for Updates; the same file as the other menu bar apps
- Command line: `--find-printer`, `--summary` (what Copy Summary copies), `--login-item on|off|status`. CI runs all three

All source files live in `Sources/TonerMenuBar/`. There are no unit tests.

## Key Details

- `TonerSupply.shortCode` maps supply names to single-letter codes (B/C/M/Y) for the compact menu bar display
- `TonerMonitor.fetch()` uses a callback-based async pattern `((PrinterStatus) -> Void)`
