#if SELFTEST
import AppKit
import AVFoundation
import SwiftUI

/// Vérifications en ligne de commande ; absent de l'app livrée.
@MainActor
enum SelfTest {
    static func render<V: View>(_ v: V, _ name: String, _ dir: URL) {
        let h = NSHostingView(rootView: v)
        h.frame = NSRect(origin: .zero, size: h.fittingSize)
        let w = NSWindow(contentRect: h.frame, styleMask: .borderless, backing: .buffered, defer: false)
        w.contentView = h
        h.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        let rep = h.bitmapImageRepForCachingDisplay(in: h.bounds)!
        h.cacheDisplay(in: h.bounds, to: rep)
        try! rep.representation(using: .png, properties: [:])!.write(to: dir.appendingPathComponent(name))
    }
    static func renderAll(_ dir: URL) {
        render(HomeView(run: { _ in }, openFolder: {}), "home.png", dir)
        render(RecordingHUD(since: Date()) {}, "hud.png", dir)
        render(ThumbView(url: dir, image: NSImage(systemSymbolName: "photo", accessibilityDescription: nil)!, isVideo: true,
                         copy: {}, reveal: {}, open: {}, trash: {}, close: {}, hover: { _ in }), "thumb.png", dir)
    }
    static func capture(_ dir: URL) async {
        print("autorisation:", CGPreflightScreenCaptureAccess())
        guard CGPreflightScreenCaptureAccess() else { return }
        for (i, s) in NSScreen.screens.enumerated() {
            for rect in [nil, CGRect(x: 100, y: 100, width: 301, height: 201)] as [CGRect?] {
                let t = Target(screen: s, rect: rect)
                do {
                    let img = try await Capture.image(t)
                    print("photo", i, rect == nil ? "entier" : "zone", img.width, img.height, "attendu x", s.backingScaleFactor, t.area.size)
                    let r = Recorder(url: dir.appendingPathComponent("v\(i)\(rect == nil).mp4"))
                    try await r.start(t, sound: true, mic: false)
                    try await Task.sleep(for: .seconds(4))
                    let err: Error? = await withCheckedContinuation { c in
                        r.onEnd = { c.resume(returning: $0) }
                        Task { await r.stop() }
                    }
                    let a = AVURLAsset(url: r.url)
                    let d = try await a.load(.duration).seconds
                    let v = try await a.loadTracks(withMediaType: .video)
                    print("video", err as Any, "durée", d, try await v.first!.load(.naturalSize), "audio", try await a.loadTracks(withMediaType: .audio).count)
                } catch { print("ERREUR", error) }
            }
        }
    }
}
#endif
