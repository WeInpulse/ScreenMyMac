import AppKit
import AVFoundation
import Carbon.HIToolbox
import ServiceManagement
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private enum Phase { case idle, preparing, recording, stopping }
    private var phase = Phase.idle { didSet { refreshStatus() } }
    private var status: NSStatusItem!
    private var home: NSWindow?
    private var selector: Selector?
    private var recorder: Recorder?
    private var recordingSince = Date()
    private var recordingPanels: [NSPanel] = []
    private var clock: Timer?
    private var thumb: NSPanel?
    private var thumbTimer: Timer?
    private var quitting = false
    private let defaults = UserDefaults.standard

    private var folder: URL {
        if let p = defaults.string(forKey: "folder") { return URL(fileURLWithPath: p) }
        return FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask)[0].appendingPathComponent("ScreenMyMac")
    }

    func applicationDidFinishLaunching(_ n: Notification) {
        defaults.register(defaults: ["sound": true])
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        status.button?.target = self
        status.button?.action = #selector(statusClicked)
        refreshStatus()
        registerHotKeys()
        // Lancée à l'ouverture de session, l'app reste discrète.
        let event = NSAppleEventManager.shared().currentAppleEvent
        let atLogin = event?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
        if !atLogin { showHome() }
    }

    func applicationShouldHandleReopen(_ a: NSApplication, hasVisibleWindows: Bool) -> Bool { showHome(); return false }

    func applicationShouldTerminate(_ a: NSApplication) -> NSApplication.TerminateReply {
        guard recorder != nil else { return .terminateNow }
        quitting = true
        stopRecording()
        return .terminateLater
    }

    // MARK: Barre des menus

    private func refreshStatus() {
        guard let b = status?.button else { return }
        let rec = phase == .recording
        b.image = NSImage(systemSymbolName: rec ? "stop.circle.fill" : "camera.viewfinder", accessibilityDescription: "ScreenMyMac")
        b.contentTintColor = rec ? .systemRed : nil
        b.imagePosition = .imageLeading
        if rec {
            let s = Int(Date().timeIntervalSince(recordingSince))
            b.title = String(format: " %02d:%02d", s / 60, s % 60)
            b.toolTip = "Arrêter l'enregistrement"
        } else {
            b.title = ""
            b.toolTip = "ScreenMyMac"
        }
    }

    @objc private func statusClicked() {
        if phase == .recording { stopRecording(); return }
        status.menu = buildMenu()
        status.button?.performClick(nil)
        status.menu = nil
    }

    private func buildMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        func add(_ title: String, _ sel: ObjectiveC.Selector, on: Bool? = nil) -> NSMenuItem {
            let i = NSMenuItem(title: title, action: sel, keyEquivalent: "")
            i.target = self
            if let on { i.state = on ? .on : .off }
            menu.addItem(i)
            return i
        }
        for m in Mode.allCases {
            let i = add(m.title, #selector(menuMode))
            i.tag = m.rawValue
            i.image = NSImage(systemSymbolName: m.icon, accessibilityDescription: nil)
            i.keyEquivalent = "\(m.rawValue + 1)"
            i.keyEquivalentModifierMask = [.control, .option]
            i.isEnabled = phase == .idle
            if m == .areaPhoto || m == .areaVideo { menu.addItem(.separator()) }
        }
        for (key, title) in [("delay", "Attendre 3 secondes"), ("sound", "Enregistrer le son du Mac"), ("mic", "Enregistrer le micro")] {
            add(title, #selector(toggle), on: defaults.bool(forKey: key)).representedObject = key
        }
        menu.addItem(.separator())
        _ = add("Ouvrir mes captures", #selector(openFolder))
        _ = add("Changer de dossier…", #selector(chooseFolder))
        _ = add("Lancer à l'ouverture de session", #selector(toggleLogin), on: SMAppService.mainApp.status == .enabled)
        menu.addItem(.separator())
        _ = add("Afficher la fenêtre", #selector(showHome))
        _ = add("Quitter ScreenMyMac", #selector(quit))
        return menu
    }

    @objc private func menuMode(_ i: NSMenuItem) { if let m = Mode(rawValue: i.tag) { run(m) } }
    @objc private func toggle(_ i: NSMenuItem) {
        guard let k = i.representedObject as? String else { return }
        defaults.set(!defaults.bool(forKey: k), forKey: k)
    }
    @objc private func quit() { NSApp.terminate(nil) }
    @objc private func openFolder() {
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            NSWorkspace.shared.open(folder)
        } catch { show(error) }
    }
    @objc private func chooseFolder() {
        NSApp.activate()
        let p = NSOpenPanel()
        p.canChooseDirectories = true; p.canChooseFiles = false; p.canCreateDirectories = true
        p.prompt = "Choisir"
        if p.runModal() == .OK, let u = p.url { defaults.set(u.path, forKey: "folder") }
    }
    @objc private func toggleLogin() {
        do {
            let s = SMAppService.mainApp
            if s.status == .enabled { try s.unregister() } else { try s.register() }
        } catch { show(error) }
    }

    @objc private func showHome() {
        if home == nil {
            let w = NSWindow(contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: false)
            w.title = "ScreenMyMac"
            w.isReleasedWhenClosed = false
            w.contentView = NSHostingView(rootView: HomeView(run: { [weak self] in self?.run($0) },
                                                             openFolder: { [weak self] in self?.openFolder() }))
            w.setContentSize(w.contentView!.fittingSize)
            w.center()
            home = w
        }
        NSApp.activate()
        home?.makeKeyAndOrderFront(nil)
    }

    // MARK: Raccourcis globaux

    private func registerHotKeys() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, ptr in
            var id = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                              nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
            let app = Unmanaged<AppDelegate>.fromOpaque(ptr!).takeUnretainedValue()
            MainActor.assumeIsolated { if let m = Mode(rawValue: Int(id.id)) { app.run(m) } }
            return noErr
        }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), nil)
        for m in Mode.allCases {
            var ref: EventHotKeyRef?
            let r = RegisterEventHotKey(m.keyCode, UInt32(controlKey | optionKey),
                                        EventHotKeyID(signature: 0x44434C43, id: UInt32(m.rawValue)),
                                        GetApplicationEventTarget(), 0, &ref)
            if r != noErr { NSLog("Raccourci %@ indisponible (%d)", m.shortcut, r) }
        }
    }

    // MARK: Capture

    func run(_ mode: Mode) {
        switch phase {
        case .recording: if mode.isVideo { stopRecording(); return }
            // Photo possible pendant une vidéo.
            Task { await perform(mode) }
        case .preparing: selector?.cancel()
        case .stopping: break
        case .idle:
            guard permitted() else { return }
            phase = .preparing
            Task {
                await perform(mode)
                if phase == .preparing { phase = .idle }
            }
        }
    }

    private func perform(_ mode: Mode) async {
        guard selector == nil else { return }
        home?.orderOut(nil)
        hideThumb()
        do {
            var target = Target.underMouse
            if mode.isArea {
                let s = Selector()
                selector = s
                let picked = await s.pick()
                selector = nil
                guard let picked else { return }
                target = picked
            }
            if defaults.bool(forKey: "delay") { await countdown(target) }
            else { try await Task.sleep(for: .milliseconds(200)) } // laisse les menus se refermer
            if mode.isVideo { try await startRecording(target) }
            else {
                let image = try await Capture.image(target)
                let data = try Capture.png(image)
                let url = try newFile("Capture", "png")
                try data.write(to: url)
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setData(data, forType: .png)
                NSSound(contentsOfFile: "/System/Library/Components/CoreAudio.component/Contents/SharedSupport/SystemSounds/system/Screen Capture.aif", byReference: true)?.play()
                showThumb(url, NSImage(cgImage: image, size: .zero), video: false)
            }
        } catch { show(error) }
    }

    private func newFile(_ prefix: String, _ ext: String) throws -> URL {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd 'à' HH.mm.ss"
        let base = "\(prefix) \(f.string(from: Date()))"
        var url = folder.appendingPathComponent("\(base).\(ext)"), n = 2
        while FileManager.default.fileExists(atPath: url.path) {
            url = folder.appendingPathComponent("\(base) (\(n)).\(ext)")
            n += 1
        }
        return url
    }

    private func countdown(_ t: Target) async {
        let r = t.globalRect
        let p = KeyPanel(frame: NSRect(x: r.midX - 75, y: r.midY - 75, width: 150, height: 150), level: .screenSaver)
        p.ignoresMouseEvents = true
        for n in [3, 2, 1] {
            p.contentView = HostView(rootView: CountdownView(n: n))
            p.orderFrontRegardless()
            try? await Task.sleep(for: .seconds(1))
        }
        p.orderOut(nil)
    }

    private func startRecording(_ target: Target) async throws {
        var mic = defaults.bool(forKey: "mic")
        if mic, !(await AVCaptureDevice.requestAccess(for: .audio)) {
            mic = false
            defaults.set(false, forKey: "mic")
            show(CaptureError("Le micro n'est pas autorisé : la vidéo sera enregistrée sans micro. Vous pouvez l'autoriser dans Réglages Système › Confidentialité et sécurité › Microphone."))
        }
        let r = try Recorder(url: newFile("Vidéo", "mp4"))
        r.onEnd = { [weak self] in self?.recordingEnded(r, $0) }
        recorder = r
        do { try await r.start(target, sound: defaults.bool(forKey: "sound"), mic: mic) }
        catch { recorder = nil; r.onEnd = nil; throw error }
        guard recorder === r else { return }
        recordingSince = Date()
        phase = .recording
        showRecordingUI(target)
        clock = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refreshStatus() }
        }
    }

    private func showRecordingUI(_ t: Target) {
        if t.rect != nil {
            let b = KeyPanel(frame: t.globalRect.insetBy(dx: -3, dy: -3), level: .floating)
            b.ignoresMouseEvents = true
            b.contentView = BorderView()
            recordingPanels.append(b)
        }
        let v = t.screen.visibleFrame
        let hud = KeyPanel(frame: NSRect(x: v.midX - 115, y: v.minY + 24, width: 230, height: 50), level: .statusBar)
        hud.isMovableByWindowBackground = true
        hud.contentView = HostView(rootView: RecordingHUD(since: recordingSince) { [weak self] in self?.stopRecording() })
        recordingPanels.append(hud)
        recordingPanels.forEach { $0.orderFrontRegardless() }
    }

    private func clearRecordingUI() {
        clock?.invalidate(); clock = nil
        recordingPanels.forEach { $0.orderOut(nil) }
        recordingPanels = []
    }

    private func stopRecording() {
        guard let r = recorder, phase != .stopping else { return }
        phase = .stopping
        clearRecordingUI()
        Task { await r.stop() }
    }

    private func recordingEnded(_ r: Recorder, _ error: Error?) {
        guard recorder === r else { return }
        recorder = nil
        clearRecordingUI()
        phase = .idle
        if quitting { NSApp.reply(toApplicationShouldTerminate: true); return }
        let url = r.url
        Task {
            let g = AVAssetImageGenerator(asset: AVURLAsset(url: url))
            g.appliesPreferredTrackTransform = true
            g.maximumSize = CGSize(width: 800, height: 800)
            if let img = try? await g.image(at: .zero).image {
                copyFile(url)
                showThumb(url, NSImage(cgImage: img, size: .zero), video: true)
            } else {
                show(error ?? CaptureError("La vidéo enregistrée est illisible."))
            }
        }
    }

    private func copyFile(_ url: URL) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.writeObjects([url as NSURL])
    }

    // MARK: Aperçu

    private func showThumb(_ url: URL, _ image: NSImage, video: Bool) {
        hideThumb()
        let v = Target.underMouse.screen.visibleFrame
        let p = KeyPanel(frame: NSRect(x: v.maxX - 296, y: v.minY + 16, width: 280, height: 210), level: .statusBar)
        p.hasShadow = true
        p.contentView = HostView(rootView: ThumbView(
            url: url, image: image, isVideo: video,
            copy: { [weak self] in
                if video { self?.copyFile(url) }
                else if let d = try? Data(contentsOf: url) {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setData(d, forType: .png)
                }
                self?.hideThumb()
            },
            reveal: { [weak self] in NSWorkspace.shared.activateFileViewerSelecting([url]); self?.hideThumb() },
            open: { [weak self] in NSWorkspace.shared.open(url); self?.hideThumb() },
            trash: { [weak self] in
                do { try FileManager.default.trashItem(at: url, resultingItemURL: nil); self?.hideThumb() }
                catch { self?.show(error) }
            },
            close: { [weak self] in self?.hideThumb() },
            hover: { [weak self] inside in inside ? self?.thumbTimer?.invalidate() : self?.scheduleThumbHide() }))
        p.orderFrontRegardless()
        thumb = p
        scheduleThumbHide()
    }

    private func scheduleThumbHide() {
        thumbTimer?.invalidate()
        guard thumb != nil else { return }
        thumbTimer = Timer.scheduledTimer(withTimeInterval: 8, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.hideThumb() }
        }
    }
    private func hideThumb() {
        thumbTimer?.invalidate()
        thumb?.orderOut(nil)
        thumb = nil
    }

    // MARK: Autorisation et erreurs

    private func permitted() -> Bool {
        if CGPreflightScreenCaptureAccess() { return true }
        if !defaults.bool(forKey: "asked") {
            defaults.set(true, forKey: "asked")
            CGRequestScreenCaptureAccess()
            return false
        }
        NSApp.activate()
        let a = NSAlert()
        a.messageText = "Autorisez ScreenMyMac à capturer l'écran"
        a.informativeText = "Dans Réglages Système › Confidentialité et sécurité › Enregistrement de l'écran, activez ScreenMyMac. Puis relancez ScreenMyMac."
        a.addButton(withTitle: "Ouvrir les Réglages")
        a.addButton(withTitle: "Relancer ScreenMyMac")
        a.addButton(withTitle: "Annuler")
        switch a.runModal() {
        case .alertFirstButtonReturn:
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!)
        case .alertSecondButtonReturn:
            let c = NSWorkspace.OpenConfiguration()
            c.createsNewApplicationInstance = true
            NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: c) { _, e in
                if e == nil { DispatchQueue.main.async { NSApp.terminate(nil) } }
            }
        default: break
        }
        return false
    }

    private func show(_ error: Error) {
        NSApp.activate()
        let a = NSAlert()
        a.alertStyle = .warning
        a.messageText = "Une erreur est survenue"
        a.informativeText = error.localizedDescription
        a.runModal()
    }
}
