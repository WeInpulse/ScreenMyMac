import AppKit

class KeyPanel: NSPanel {
    override var canBecomeKey: Bool { true }

    init(frame: NSRect, level: NSWindow.Level) {
        super.init(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        self.level = level
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        setFrame(frame, display: false)
    }
}

/// Voile sur tous les écrans pour dessiner la zone à capturer.
@MainActor
final class Selector {
    private var panels: [KeyPanel] = []
    private var done: ((Target?) -> Void)?

    func pick() async -> Target? {
        await withCheckedContinuation { c in
            done = { c.resume(returning: $0) }
            for screen in NSScreen.screens {
                let panel = KeyPanel(frame: screen.frame, level: .screenSaver)
                let view = SelectionView(frame: NSRect(origin: .zero, size: screen.frame.size))
                view.onEnd = { [weak self] rect in self?.end(rect.map { Target(screen: screen, rect: $0) }) }
                panel.contentView = view
                panel.acceptsMouseMovedEvents = true
                panel.orderFrontRegardless()
                panels.append(panel)
            }
            let p = NSEvent.mouseLocation
            let key = panels.first { NSMouseInRect(p, $0.frame, false) } ?? panels.first
            key?.makeKey()
            key?.makeFirstResponder(key?.contentView)
            if panels.isEmpty { end(nil) }
        }
    }

    func cancel() { end(nil) }

    private func end(_ t: Target?) {
        guard let d = done else { return }
        done = nil
        panels.forEach { $0.orderOut(nil) }
        panels = []
        d(t)
    }
}

final class SelectionView: NSView {
    var onEnd: ((CGRect?) -> Void)?
    private var start: CGPoint?
    private var mouse: CGPoint?
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.activeAlways, .mouseMoved, .mouseEnteredAndExited], owner: self))
    }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .crosshair) }

    private func point(_ e: NSEvent) -> CGPoint {
        let p = convert(e.locationInWindow, from: nil)
        return CGPoint(x: min(max(p.x, 0), bounds.width).rounded(), y: min(max(p.y, 0), bounds.height).rounded())
    }
    private var rect: CGRect? {
        guard let a = start, let b = mouse else { return nil }
        return CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(a.x - b.x), height: abs(a.y - b.y))
    }
    override func mouseEntered(with e: NSEvent) { window?.makeKey(); window?.makeFirstResponder(self) }
    override func mouseExited(with e: NSEvent) { if start == nil { mouse = nil; needsDisplay = true } }
    override func mouseMoved(with e: NSEvent) { NSCursor.crosshair.set(); mouse = point(e); needsDisplay = true }
    override func mouseDown(with e: NSEvent) { start = point(e); mouse = start; needsDisplay = true }
    override func mouseDragged(with e: NSEvent) { mouse = point(e); needsDisplay = true }
    override func mouseUp(with e: NSEvent) {
        mouse = point(e)
        // Un simple clic ne capture rien : on laisse recommencer.
        if let r = rect, r.width >= 8, r.height >= 8 { onEnd?(r) } else { start = nil; needsDisplay = true }
    }
    override func rightMouseDown(with e: NSEvent) { onEnd?(nil) }
    override func keyDown(with e: NSEvent) { if e.keyCode == 53 { onEnd?(nil) } }

    override func draw(_ dirty: NSRect) {
        NSColor.black.withAlphaComponent(0.35).setFill()
        bounds.fill()
        if let r = rect {
            // Alpha minimal : une zone totalement transparente laisserait passer les clics.
            NSColor.black.withAlphaComponent(0.005).setFill()
            r.fill(using: .copy)
            NSColor.white.setStroke()
            let path = NSBezierPath(rect: r.insetBy(dx: -0.5, dy: -0.5))
            path.lineWidth = 1
            path.stroke()
            label("\(Int(r.width)) × \(Int(r.height))", at: CGPoint(x: r.midX, y: r.maxY + 22))
        } else {
            if let m = mouse {
                NSColor.white.withAlphaComponent(0.6).setFill()
                NSRect(x: m.x, y: 0, width: 1, height: bounds.height).fill()
                NSRect(x: 0, y: m.y, width: bounds.width, height: 1).fill()
            }
            label("Glissez pour choisir la zone  ·  Échap pour annuler", at: CGPoint(x: bounds.midX, y: 80))
        }
    }

    private func label(_ s: String, at c: CGPoint) {
        let t = NSAttributedString(string: s, attributes: [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium), .foregroundColor: NSColor.white])
        let z = t.size()
        var box = CGRect(x: c.x - z.width / 2 - 10, y: c.y - z.height / 2 - 5, width: z.width + 20, height: z.height + 10)
        box.origin.x = min(max(box.minX, 4), bounds.width - box.width - 4)
        box.origin.y = min(box.minY, bounds.height - box.height - 4)
        NSColor.black.withAlphaComponent(0.75).setFill()
        NSBezierPath(roundedRect: box, xRadius: 7, yRadius: 7).fill()
        t.draw(at: CGPoint(x: box.minX + 10, y: box.minY + 5))
    }
}

/// Cadre rouge autour de la zone filmée (il n'apparaît pas dans la vidéo).
final class BorderView: NSView {
    override func draw(_ dirty: NSRect) {
        NSColor.systemRed.setStroke()
        let p = NSBezierPath(rect: bounds.insetBy(dx: 1, dy: 1))
        p.lineWidth = 2
        p.stroke()
    }
}
