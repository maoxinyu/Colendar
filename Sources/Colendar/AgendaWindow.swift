import AppKit
import Carbon

final class AgendaWindow: NSPanel {
    static let undoCompletion = Notification.Name("Colendar.undoCompletion")

    private var outsideClicks: Any?

    override func makeKeyAndOrderFront(_ sender: Any?) {
        super.makeKeyAndOrderFront(sender)
        // A nonactivating panel can lose focus while the same app stays frontmost.
        // Global mouse monitors exclude our own windows, sheets and popovers.
        guard outsideClicks == nil else { return }
        outsideClicks = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        ) { [weak self] _ in
            self?.orderOut(nil)
        }
    }

    override func orderOut(_ sender: Any?) {
        if let outsideClicks {
            NSEvent.removeMonitor(outsideClicks)
            self.outsideClicks = nil
        }
        super.orderOut(sender)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let modifiers = event.modifierFlags.intersection([.command, .option, .control, .shift])
        if event.keyCode == kVK_Escape, modifiers.isEmpty, attachedSheet == nil {
            orderOut(nil)
            return true
        }
        guard modifiers == .command, event.charactersIgnoringModifiers == "z" else {
            return super.performKeyEquivalent(with: event)
        }
        if let editor = firstResponder as? NSTextView, editor.isEditable {
            editor.undoManager?.undo()
        } else if !event.isARepeat {
            NotificationCenter.default.post(name: Self.undoCompletion, object: self)
        }
        return true
    }
}
