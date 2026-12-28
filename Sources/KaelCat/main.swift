import Foundation
import AppKit

private func runMain() {
    let args = Array(CommandLine.arguments.dropFirst())

    // Headless self-test mode (1:1 parity with upstream Windows `PawCursor.exe --test`)
    if args.contains("--test") {
        let code = AppController.runHeadlessTests()
        exit(code)
    }

    // Single-instance check via NSRunningApplication bundle/executable match
    let myPid = ProcessInfo.processInfo.processIdentifier
    let myBundleId = Bundle.main.bundleIdentifier ?? "com.pawcursor.macos"
    let existing = NSWorkspace.shared.runningApplications.filter {
        $0.processIdentifier != myPid &&
        ($0.bundleIdentifier == myBundleId || $0.localizedName == "KaelCat" || $0.localizedName == "PawCursor") // include legacy name for one-time transition
    }

    let exiting = args.contains("--exit")
    if exiting || !existing.isEmpty {
        let dnc = DistributedNotificationCenter.default()
        if exiting {
            dnc.post(name: Notification.Name("com.pawcursor.macos.exit"), object: nil)
        } else if args.contains("--desktop") {
            dnc.post(name: Notification.Name("com.pawcursor.macos.desktop"), object: nil)
        } else {
            dnc.post(name: Notification.Name("com.pawcursor.macos.open"), object: nil)
        }
        exit(0)
    }

    let app = NSApplication.shared
    let controller = AppController(
        testMode: false,
        openOnLaunch: args.contains("--studio"),
        startOnDesktop: args.contains("--desktop")
    )
    app.delegate = controller
    withExtendedLifetime(controller) {
        app.run()
    }
}

runMain()
