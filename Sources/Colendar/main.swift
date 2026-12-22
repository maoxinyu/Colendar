import SwiftUI
import Carbon

final class AppDelegate: NSObject, NSApplicationDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    var panel: NSPanel!
    var hotKey: EventHotKeyRef?
    private var shortcutLabel = "⌥E"

    func applicationDidFinishLaunching(_ note: Notification) {
        LocalService.listen()
        DispatchQueue.global(qos:.utility).async {
            let status = Integration.connect()
            DispatchQueue.main.async { self.item.button?.toolTip = "Colendar · " + self.shortcutLabel + " · " + status }
        }
        let button = item.button!
        button.image = NSImage(systemSymbolName: "calendar", accessibilityDescription: "Colendar")?
            .withSymbolConfiguration(.init(pointSize: 17.5, weight: .regular))
        button.action = #selector(toggle)
        button.target = self
        panel = AgendaWindow(contentRect: NSRect(x:0,y:0,width:305,height:926),
                        styleMask:[.titled,.closable,.miniaturizable,.resizable,.nonactivatingPanel,.fullSizeContentView], backing:.buffered,defer:false)
        panel.title = "Colendar"
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isMovableByWindowBackground = true
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.level = .floating
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        panel.minSize = NSSize(width:305,height:480)
        panel.backgroundColor = .white
        let host = NSHostingView(rootView: AgendaView().ignoresSafeArea())
        host.sizingOptions = []
        panel.contentView = host
        let visible = (button.window?.screen ?? NSScreen.main)?.visibleFrame ?? NSRect(x:0,y:0,width:1280,height:900)
        let height = min(926,visible.height)
        let buttonRect = button.window?.convertToScreen(button.convert(button.bounds,to:nil))
        let anchor = buttonRect.flatMap { rect -> CGFloat? in
            guard rect.width > 1, rect.midX > visible.minX+2, rect.midX < visible.maxX,
                  abs(rect.minY-visible.maxY) < 80 else { return nil }
            return rect.midX
        } ?? visible.maxX
        let x = min(max(visible.minX,anchor-152.5),visible.maxX-305)
        panel.setFrame(NSRect(x:x,y:visible.maxY-height,width:305,height:height),display:false)
        if panel.setFrameUsingName("AgendaMiniWindow"), !NSScreen.screens.contains(where: { $0.visibleFrame.intersection(panel.frame).width >= 100 && $0.visibleFrame.contains(NSPoint(x:panel.frame.midX,y:panel.frame.maxY-20)) }) {
            panel.setFrameTopLeftPoint(NSPoint(x:x,y:visible.maxY))
        }
        var frame = panel.frame
        if frame.width < 305 {
            frame.origin.x -= 305 - frame.width
            frame.size.width = 305
            panel.setFrame(frame,display:false)
        }
        panel.setFrameAutosaveName("AgendaMiniWindow")
        for type in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            if let control = panel.standardWindowButton(type) {
                control.setFrameOrigin(NSPoint(x:control.frame.minX,y:control.frame.minY-6))
            }
        }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, pointer in
            if let pointer { Unmanaged<AppDelegate>.fromOpaque(pointer).takeUnretainedValue().toggleFromShortcut() }
            return noErr
        }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), nil)
        let result = RegisterEventHotKey(UInt32(kVK_ANSI_E), UInt32(optionKey),
                                         EventHotKeyID(signature: 0x434f4c45, id: 1),
                                         GetApplicationEventTarget(), 0, &hotKey)
        if result != noErr { shortcutLabel = "⌥E 注册失败（\(result)）" }
        button.toolTip = "Colendar · " + shortcutLabel
        toggle()
    }
    private func toggleFromShortcut() {
        if !panel.isVisible || panel.isMiniaturized {
            if let screen = focusedScreen() {
                let area = screen.visibleFrame
                var frame = panel.frame
                frame.size.width = min(frame.width, area.width)
                frame.size.height = min(frame.height, area.height)
                if panel.screen != screen {
                    frame.origin = NSPoint(x: area.maxX - frame.width, y: area.maxY - frame.height)
                }
                frame.origin.x = min(max(area.minX, frame.minX), area.maxX - frame.width)
                frame.origin.y = min(max(area.minY, frame.minY), area.maxY - frame.height)
                panel.setFrame(frame, display: false)
            }
        }
        toggle()
    }

    private func focusedScreen() -> NSScreen? {
        let screens = NSScreen.screens
        guard let primary = screens.first, screens.count > 1 else { return screens.first }
        // The panel is nonactivating. Use the front app's top normal window,
        // without asking for accessibility access or reading window titles.
        if let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier,
           let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], 0) as? [[String: Any]] {
            for window in windows {
                guard window[kCGWindowOwnerPID as String] as? pid_t == pid,
                      window[kCGWindowLayer as String] as? Int == 0,
                      let bounds = window[kCGWindowBounds as String] as? NSDictionary,
                      var rect = CGRect(dictionaryRepresentation: bounds), !rect.isEmpty else { continue }
                // Quartz uses the upper-left corner of the primary display.
                rect.origin.y = primary.frame.maxY - rect.maxY
                func overlap(_ screen: NSScreen) -> CGFloat {
                    let part = screen.frame.intersection(rect)
                    return part.width * part.height
                }
                if let best = screens.max(by: { overlap($0) < overlap($1) }), overlap(best) > 0 {
                    return best
                }
            }
        }
        return screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
    }

    @objc func toggle() {
        if panel.isVisible && !panel.isMiniaturized { panel.orderOut(nil) }
        else {
            if panel.isMiniaturized { panel.deminiaturize(nil) }
            panel.makeKeyAndOrderFront(nil)
        }
    }
}

if CommandLine.arguments.contains("--mcp") {
    Task.detached { await Bridge.run(); exit(0) }
    dispatchMain()
} else if CommandLine.arguments.count == 3 && CommandLine.arguments[1] == "--call" {
    do {
        let bytes = FileHandle.standardInput.readDataToEndOfFile()
        guard let args = try JSONSerialization.jsonObject(with:bytes) as? Bridge.Object else { throw CalendarFailure("Expected a JSON object") }
        print(try LocalService.request(CommandLine.arguments[2], arguments:args))
    } catch {
        FileHandle.standardError.write(Data((error.localizedDescription + "\n").utf8))
        exit(1)
    }
} else {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    app.run()
}
