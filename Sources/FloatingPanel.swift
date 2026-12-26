import SwiftUI

final class FloatingPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}
final class CapsuleHost: NSHostingView<CapsuleView> {
    weak var controller: AppDelegate?
    private var tracking: NSTrackingArea?
    private var dragOrigin: NSPoint?
    private var originalOrigin: NSPoint?
    private var dragged = false
    override func hitTest(_ point: NSPoint) -> NSView? { bounds.contains(point) ? self : nil }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self)
        tracking = area
        addTrackingArea(area)
    }
    override func mouseEntered(with event: NSEvent) { controller?.hoverCapsule() }
    override func mouseExited(with event: NSEvent) { controller?.scheduleHide() }
    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 { controller?.resetPosition(); return }
        dragOrigin = NSEvent.mouseLocation; originalOrigin = window?.frame.origin; dragged = false
    }
    override func mouseDragged(with event: NSEvent) {
        guard let start = dragOrigin, let origin = originalOrigin else { return }
        let current = NSEvent.mouseLocation
        let delta = NSPoint(x: current.x - start.x, y: current.y - start.y)
        if abs(delta.x) + abs(delta.y) > 3 {
            dragged = true; controller?.hideDetails()
            window?.setFrameOrigin(NSPoint(x: origin.x + delta.x, y: origin.y + delta.y))
        }
    }
    override func mouseUp(with event: NSEvent) {
        if dragged { controller?.savePosition() }
        else if event.clickCount == 1 { controller?.toggleDetailsFromCapsule() }
        dragOrigin = nil
    }
    override func rightMouseDown(with event: NSEvent) {
        guard let controller else { return }
        NSMenu.popUpContextMenu(controller.contextMenu(), with: event, for: self)
    }
    override func scrollWheel(with event: NSEvent) {
        guard abs(event.scrollingDeltaY) > 1 else { return }
        controller?.cycleTheme()
    }
    override func accessibilityPerformPress() -> Bool { controller?.toggleDetailsFromCapsule(); return true }
}
final class DetailHost: NSHostingView<DetailView> {
    weak var controller: AppDelegate?
    var tracking: NSTrackingArea?
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self)
        tracking = area
        addTrackingArea(area)
    }
    override func mouseEntered(with event: NSEvent) { controller?.cancelHide() }
    override func mouseExited(with event: NSEvent) { controller?.scheduleHide() }
}
