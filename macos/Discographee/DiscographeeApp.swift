import AppKit

@main
enum DiscographeeApp {
    @MainActor
    static func main() {
        let application = NSApplication.shared
        application.delegate = AppDelegate.shared
        application.setActivationPolicy(.regular)
        application.run()
    }
}
