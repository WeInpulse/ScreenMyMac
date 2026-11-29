import AppKit

MainActor.assumeIsolated {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    #if SELFTEST
    let dir = URL(fileURLWithPath: CommandLine.arguments[1])
    SelfTest.renderAll(dir)
    Task { await SelfTest.capture(dir); exit(0) }
    app.run()
    #else
    let delegate = AppDelegate()
    app.delegate = delegate
    withExtendedLifetime(delegate) { app.run() }
    #endif
}
