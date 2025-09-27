
import SwiftUI
import AppKit

enum OverlayStyle: String, CaseIterable, Identifiable {
    case solid = "主悬浮窗"
    case clear = "透明悬浮窗"
    var id: String { rawValue }
}

final class OverlayController: ObservableObject {
    static let shared = OverlayController()
    private var window: NSPanel?
    var highestTop: Bool = true
    var clickThrough: Bool = false
    
    private var savedOrigin: NSPoint? {
        get {
            guard UserDefaults.standard.object(forKey: "overlay.origin.x") != nil else { return nil }
            let x = UserDefaults.standard.double(forKey: "overlay.origin.x")
            let y = UserDefaults.standard.double(forKey: "overlay.origin.y")
            return NSPoint(x: x, y: y)
        }
        set {
            if let p = newValue {
                UserDefaults.standard.set(p.x, forKey: "overlay.origin.x")
                UserDefaults.standard.set(p.y, forKey: "overlay.origin.y")
            }
        }
    }
    
    func show<Content: View>(@ViewBuilder content: () -> Content) {
        if window == nil {
            let panel = NSPanel(contentRect: NSRect(x: 200, y: 200, width: 360, height: 130),
                                styleMask: [.borderless], backing: .buffered, defer: false)
            panel.isFloatingPanel = true
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hidesOnDeactivate = false
            panel.canHide = false
            panel.ignoresMouseEvents = false
            if let o = savedOrigin { panel.setFrameOrigin(o) }
            window = panel
        }
        let host = DraggableHostingView(rootView: content())
        window?.contentView = host
        raise()
    }
    
    func raise() {
        guard let w = window else { return }
        w.level = highestTop ? .screenSaver : .statusBar
        w.ignoresMouseEvents = clickThrough
        w.orderFrontRegardless()
    }
    
    func savePosition() {
        if let w = window { savedOrigin = w.frame.origin }
    }
    func close() {
        savePosition()
        window?.close()
        window = nil
    }
}

final class DraggableHostingView<Content: View>: NSHostingView<Content> {
    private var initialLocation: NSPoint = .zero
    override func mouseDown(with event: NSEvent) {
        guard let w = self.window, !w.ignoresMouseEvents else { return }
        initialLocation = NSEvent.mouseLocation
    }
    override func mouseDragged(with event: NSEvent) {
        guard let w = self.window, !w.ignoresMouseEvents else { return }
        let current = NSEvent.mouseLocation
        var frame = w.frame
        frame.origin.x += current.x - initialLocation.x
        frame.origin.y += current.y - initialLocation.y
        w.setFrame(frame, display: true)
        initialLocation = current
    }
    override func mouseUp(with event: NSEvent) {
        OverlayController.shared.savePosition()
    }
}
