import AppKit
import AVFoundation
import ScreenCaptureKit

/// Zone à capturer : un écran, et éventuellement un rectangle (points, origine en haut à gauche de l'écran).
struct Target {
    let screen: NSScreen
    var rect: CGRect?

    var displayID: CGDirectDisplayID {
        screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as! CGDirectDisplayID
    }
    var area: CGRect { rect ?? CGRect(origin: .zero, size: screen.frame.size) }
    /// Le même rectangle en coordonnées globales AppKit.
    var globalRect: CGRect {
        CGRect(x: screen.frame.minX + area.minX, y: screen.frame.maxY - area.maxY,
               width: area.width, height: area.height)
    }
    static var underMouse: Target {
        let p = NSEvent.mouseLocation
        return Target(screen: NSScreen.screens.first { NSMouseInRect(p, $0.frame, false) } ?? NSScreen.main ?? NSScreen.screens[0])
    }
}

struct CaptureError: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

enum Capture {
    /// L'écran entier, sans les fenêtres de ScreenMyMac.
    static func filter(_ target: Target) async throws -> SCContentFilter {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
        guard let display = content.displays.first(where: { $0.displayID == target.displayID }) else {
            throw CaptureError("Cet écran n'est plus disponible.")
        }
        let mine = content.applications.filter { $0.processID == getpid() }
        return SCContentFilter(display: display, excludingApplications: mine, exceptingWindows: [])
    }

    static func config(_ target: Target, filter: SCContentFilter, even: Bool) -> SCStreamConfiguration {
        let c = SCStreamConfiguration(), scale = CGFloat(filter.pointPixelScale)
        var w = Int(target.area.width * scale), h = Int(target.area.height * scale)
        if even { w &= ~1; h &= ~1 }
        c.width = max(w, 2); c.height = max(h, 2)
        if let r = target.rect { c.sourceRect = r }
        return c
    }

    static func image(_ target: Target) async throws -> CGImage {
        let f = try await filter(target)
        let c = config(target, filter: f, even: false)
        c.showsCursor = false
        return try await SCScreenshotManager.captureImage(contentFilter: f, configuration: c)
    }

    static func png(_ image: CGImage) throws -> Data {
        guard let d = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
            throw CaptureError("Impossible de créer le fichier PNG.")
        }
        return d
    }
}

@MainActor
final class Recorder: NSObject, SCStreamDelegate, SCRecordingOutputDelegate {
    let url: URL
    /// Appelé une seule fois, quand le fichier est finalisé (nil) ou en erreur.
    var onEnd: ((Error?) -> Void)?
    private var stream: SCStream?
    private var ended = false, stopping = false

    init(url: URL) { self.url = url }

    func start(_ target: Target, sound: Bool, mic: Bool) async throws {
        let f = try await Capture.filter(target)
        let c = Capture.config(target, filter: f, even: true)
        c.showsCursor = true
        c.minimumFrameInterval = CMTime(value: 1, timescale: 60)
        c.capturesAudio = sound
        c.excludesCurrentProcessAudio = true
        c.captureMicrophone = mic
        let rc = SCRecordingOutputConfiguration()
        rc.outputURL = url
        rc.outputFileType = .mp4
        // H.264 se lit partout, mais plafonne autour de 4096 x 2304.
        rc.videoCodecType = c.width > 4096 || c.height > 2304 ? .hevc : .h264
        let s = SCStream(filter: f, configuration: c, delegate: self)
        try s.addRecordingOutput(SCRecordingOutput(configuration: rc, delegate: self))
        stream = s
        try await s.startCapture()
    }

    func stop() async {
        guard !stopping, !ended else { return }
        stopping = true
        do { try await stream?.stopCapture() } catch { finish(error) }
        // Filet de sécurité si le système n'envoie jamais la fin d'enregistrement.
        try? await Task.sleep(for: .seconds(10))
        finish(CaptureError("La vidéo n'a pas pu être finalisée."))
    }

    private func finish(_ error: Error?) {
        guard !ended else { return }
        ended = true
        stream = nil
        onEnd?(error)
    }

    nonisolated func recordingOutputDidFinishRecording(_ o: SCRecordingOutput) {
        Task { @MainActor in self.finish(nil) }
    }
    nonisolated func recordingOutput(_ o: SCRecordingOutput, didFailWithError error: Error) {
        Task { @MainActor in
            try? await self.stream?.stopCapture()
            self.finish(error)
        }
    }
    nonisolated func stream(_ s: SCStream, didStopWithError error: Error) {
        // Arrêt par le système ou l'utilisateur : le fichier peut encore se finaliser.
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            self.finish(error)
        }
    }
}
