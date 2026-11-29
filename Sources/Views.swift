import SwiftUI
import UniformTypeIdentifiers

enum Mode: Int, CaseIterable {
    case screenPhoto, areaPhoto, screenVideo, areaVideo
    var isVideo: Bool { self == .screenVideo || self == .areaVideo }
    var isArea: Bool { self == .areaPhoto || self == .areaVideo }
    var title: String { ["Photo écran entier", "Photo d'une zone", "Vidéo écran entier", "Vidéo d'une zone"][rawValue] }
    var icon: String { ["camera.fill", "camera.viewfinder", "video.fill", "rectangle.dashed.badge.record"][rawValue] }
    /// Touches physiques 1 à 4 de la rangée du haut (identiques en AZERTY et QWERTY).
    var keyCode: UInt32 { [18, 19, 20, 21][rawValue] }
    var shortcut: String { "⌃⌥\(rawValue + 1)" }
}

final class HostView<V: View>: NSHostingView<V> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

struct HomeView: View {
    var run: (Mode) -> Void
    var openFolder: () -> Void
    @AppStorage("delay") private var delay = false
    @AppStorage("sound") private var sound = true
    @AppStorage("mic") private var mic = false

    var body: some View {
        VStack(spacing: 14) {
            Grid(horizontalSpacing: 10, verticalSpacing: 10) {
                GridRow { tile(.screenPhoto); tile(.areaPhoto) }
                GridRow { tile(.screenVideo); tile(.areaVideo) }
            }
            HStack(spacing: 16) {
                Toggle("Attendre 3 s", isOn: $delay)
                Toggle("Son du Mac", isOn: $sound)
                Toggle("Micro", isOn: $mic)
            }
            .toggleStyle(.checkbox)
            Button("Ouvrir mes captures", systemImage: "folder", action: openFolder).buttonStyle(.link)
        }
        .padding(18)
        .frame(width: 380)
    }

    private func tile(_ m: Mode) -> some View {
        Button { run(m) } label: {
            VStack(spacing: 8) {
                Image(systemName: m.icon).font(.system(size: 28))
                    .foregroundStyle(m.isVideo ? Color.red : Color.accentColor)
                    .frame(height: 36)
                Text(m.title).font(.system(size: 13, weight: .semibold))
                Text(m.shortcut).font(.system(size: 11)).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct RecordingHUD: View {
    let since: Date
    var stop: () -> Void
    var body: some View {
        HStack(spacing: 12) {
            Circle().fill(.red).frame(width: 10, height: 10)
            Text(since, style: .timer).monospacedDigit().frame(width: 60, alignment: .leading)
            Button("Arrêter", systemImage: "stop.fill", action: stop).buttonStyle(.borderedProminent).tint(.red)
        }
        .padding(.horizontal, 16)
        .frame(width: 230, height: 50)
        .background(.black.opacity(0.85), in: Capsule())
        .foregroundStyle(.white)
    }
}

struct CountdownView: View {
    let n: Int
    var body: some View {
        Text("\(n)").font(.system(size: 80, weight: .bold)).foregroundStyle(.white)
            .frame(width: 150, height: 150)
            .background(.black.opacity(0.75), in: RoundedRectangle(cornerRadius: 30))
    }
}

/// Aperçu en bas à droite : glissable vers n'importe quelle app.
struct ThumbView: View {
    let url: URL
    let image: NSImage
    let isVideo: Bool
    var copy: () -> Void
    var reveal: () -> Void
    var open: () -> Void
    var trash: () -> Void
    var close: () -> Void
    var hover: (Bool) -> Void

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Image(nsImage: image).resizable().scaledToFit()
                if isVideo {
                    Image(systemName: "play.circle.fill").font(.system(size: 40)).foregroundStyle(.white).shadow(radius: 4)
                }
            }
            .frame(width: 264, height: 150)
            .contentShape(Rectangle())
            .onTapGesture(perform: open)
            .onDrag { NSItemProvider(contentsOf: url) ?? NSItemProvider() }
            .padding(8)
            HStack(spacing: 0) {
                action("doc.on.doc", "Copier", copy)
                action("folder", "Montrer dans le Finder", reveal)
                action("arrow.up.forward.app", "Ouvrir", open)
                action("trash", "Mettre à la corbeille", trash)
                action("xmark", "Fermer l'aperçu", close)
            }
            .padding(.bottom, 8)
        }
        .frame(width: 280, height: 210)
        .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(.primary.opacity(0.15)))
        .onHover(perform: hover)
    }

    private func action(_ icon: String, _ help: String, _ f: @escaping () -> Void) -> some View {
        Button(action: f) {
            Image(systemName: icon).frame(maxWidth: .infinity, minHeight: 28).contentShape(Rectangle())
        }
        .buttonStyle(.plain).help(help).accessibilityLabel(help)
    }
}
