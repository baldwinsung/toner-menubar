
import SwiftUI
import AppKit
import ServiceManagement

/// `--login-item on|off|status`: change or show Open at Login and exit.
/// install.sh and uninstall.sh use it, because only the app itself can
/// register its login item. Exits 0 if it ended up as asked.
func runLoginItemCommand() {
    let args = CommandLine.arguments
    guard let i = args.firstIndex(of: "--login-item") else { return }
    let want = i + 1 < args.count ? args[i + 1] : "status"
    let service = SMAppService.mainApp
    var problem: Error?
    if want == "on" || want == "off" {
        // Registering right after unregistering can fail for a moment: retry.
        for attempt in 0..<5 {
            if attempt > 0 { sleep(1) }
            problem = nil
            if (service.status == .enabled) == (want == "on") { break }
            do {
                if want == "on" { try service.register() } else { try service.unregister() }
            } catch { problem = error }
        }
    }
    let enabled = service.status == .enabled
    print("Open at Login: \(enabled ? "on" : "off")")
    if let problem = problem { print(problem.localizedDescription) }
    exit(want == "status" || enabled == (want == "on") ? 0 : 1)
}

/// `--find-printer`: run the app's own search, print what it finds, and exit.
/// Exits 0 if it found a printer. CI uses it against an advertised test printer.
func runFindPrinterCommand() {
    guard CommandLine.arguments.contains("--find-printer") else { return }
    let discovery = PrinterDiscovery()
    var done = false
    discovery.onPrinterFound = { printer in
        print("Found: \(printer.name) at \(printer.host) \(printer.uri ?? "")")
        done = true
    }
    discovery.startDiscovery()
    let deadline = Date().addingTimeInterval(15)
    while !done && Date() < deadline {
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
    }
    if !done { print("No printer found") }
    print(discovery.log.joined(separator: "\n"))
    exit(done ? 0 : 1)
}

/// `--summary`: print what Copy Summary copies, and exit.
func runSummaryCommand() {
    guard CommandLine.arguments.contains("--summary") else { return }
    print(AppDelegate().summary())
    exit(0)
}

@main
struct TonerMenuBarApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate

    init() {
        runLoginItemCommand()
        runFindPrinterCommand()
        runSummaryCommand()
    }

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}
