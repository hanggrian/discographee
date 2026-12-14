import AppKit
import SwiftUI

/// Hosts SwiftUI widgets in offscreen windows so they lay out and render
/// headlessly, like the GTK widget tests instantiate widgets without showing
/// their windows.
@MainActor
enum TestSupport {
    @MainActor
    final class HostedView {
        let window: NSWindow
        let view: NSView

        init<V: View>(_ content: V, size: NSSize) {
            let hosting = NSHostingView(rootView: content)
            hosting.frame = NSRect(origin: .zero, size: size)
            window =
                NSWindow(
                    contentRect: NSRect(origin: .zero, size: size),
                    styleMask: [.borderless],
                    backing: .buffered,
                    defer: false,
                )
            // Pin the appearance so rendered pixel assertions do not depend
            // on the system's light or dark mode
            window.appearance = NSAppearance(named: .darkAqua)
            window.contentView = hosting
            view = hosting
            // Windows without a backing store can skip drawing, leaving
            // cacheDisplay with an empty bitmap
            window.orderBack(nil)
            settle()
        }

        deinit {
            window.contentView = nil
        }

        var fittingSize: NSSize { view.fittingSize }

        func find<T: NSView>(_ type: T.Type) -> T? {
            TestSupport.find(type, in: view)
        }

        func findAll<T: NSView>(_ type: T.Type) -> [T] {
            TestSupport.findAll(type, in: view)
        }

        func render() -> NSBitmapImageRep? {
            TestSupport.render(view)
        }
    }

    /// Runs the main run loop briefly so SwiftUI applies state changes
    static func settle(_ seconds: TimeInterval = 0.05) {
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
    }

    static func find<T: NSView>(_ type: T.Type, in view: NSView) -> T? {
        if let match = view as? T {
            return match
        }
        for subview in view.subviews {
            if let match = find(type, in: subview) {
                return match
            }
        }
        return nil
    }

    static func findAll<T: NSView>(_ type: T.Type, in view: NSView) -> [T] {
        var matches = view as? T == nil ? [] : [view as! T]
        for subview in view.subviews {
            matches.append(contentsOf: findAll(type, in: subview))
        }
        return matches
    }

    static func render(_ view: NSView) -> NSBitmapImageRep? {
        view.layoutSubtreeIfNeeded()
        view.displayIfNeeded()
        guard let representation = view.bitmapImageRepForCachingDisplay(in: view.bounds) else {
            return nil
        }
        view.cacheDisplay(in: view.bounds, to: representation)
        return representation
    }

    /// Counts pixels that differ between two renders, sampling every other
    /// pixel to keep the comparison fast
    static func differingPixels(_ first: NSBitmapImageRep?, _ second: NSBitmapImageRep?) -> Int {
        guard let first, let second else { return 0 }
        let width = min(first.pixelsWide, second.pixelsWide)
        let height = min(first.pixelsHigh, second.pixelsHigh)
        var count = 0
        for y in stride(from: 0, to: height, by: 2) {
            for x in stride(from: 0, to: width, by: 2) {
                if first.colorAt(x: x, y: y) != second.colorAt(x: x, y: y) {
                    count += 1
                }
            }
        }
        return count
    }

    /// Number of visibly drawn pixels, used as a smoke check that a widget
    /// renders something rather than an empty canvas
    static func drawnPixels(_ representation: NSBitmapImageRep?, threshold: CGFloat = 0.2) -> Int {
        guard let representation else { return 0 }
        var count = 0
        for y in stride(from: 0, to: representation.pixelsHigh, by: 2) {
            for x in stride(from: 0, to: representation.pixelsWide, by: 2) {
                guard let color = representation.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else {
                    continue
                }
                if color.alphaComponent > 0.5,
                    max(color.redComponent, color.greenComponent, color.blueComponent) > threshold
                {
                    count += 1
                }
            }
        }
        return count
    }

    static func enterExitEvent(_ type: NSEvent.EventType) -> NSEvent {
        NSEvent.enterExitEvent(
            with: type,
            location: .zero,
            modifierFlags: [],
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            eventNumber: 0,
            trackingNumber: 0,
            userData: nil,
        )!
    }

    static func makeTemporaryFolder() -> URL {
        let url =
            FileManager.default.temporaryDirectory
                .appendingPathComponent("DiscographeeTests-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static func addFiles(_ names: [String], to folder: URL) {
        for name in names {
            try? Data().write(to: folder.appendingPathComponent(name))
        }
    }

    /// Writes a short MPEG-1 Layer III stream (stereo, 44.1 kHz, 128 kbps)
    static func addMP3(_ name: String, to folder: URL) {
        let frameLength = 144 * 128_000 / 44_100
        let header = Data([0xFF, 0xFB, 0x90, 0x00])
        let frame = header + Data(repeating: 0, count: frameLength - header.count)
        try? (frame + frame + frame).write(to: folder.appendingPathComponent(name))
    }

    static func removeTemporaryFolder(_ folder: URL) {
        try? FileManager.default.removeItem(at: folder)
    }
}
