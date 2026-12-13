import AppKit

@MainActor
enum MainMenu {
    static func make(target: AppDelegate) -> NSMenu {
        let mainMenu = NSMenu()
        mainMenu.addItem(applicationMenu(target: target))
        mainMenu.addItem(fileMenu(target: target))
        mainMenu.addItem(editMenu())
        mainMenu.addItem(viewMenu())
        mainMenu.addItem(windowMenu())
        mainMenu.addItem(helpMenu(target: target))
        return mainMenu
    }

    private static func applicationMenu(target: AppDelegate) -> NSMenuItem {
        let menu = NSMenu(title: AppInfo.name)
        addItem(
            to: menu,
            title: "About \(AppInfo.name)",
            action: #selector(AppDelegate.showAboutPanel(_:)),
            target: target,
        )
        menu.addItem(.separator())
        addItem(
            to: menu,
            title: "Settings…",
            action: #selector(AppDelegate.showSettings(_:)),
            key: ",",
            target: target,
        )
        menu.addItem(.separator())

        let servicesMenu = NSMenu(title: "Services")
        let servicesItem = NSMenuItem(title: "Services", action: nil, keyEquivalent: "")
        servicesItem.submenu = servicesMenu
        menu.addItem(servicesItem)
        NSApp.servicesMenu = servicesMenu

        menu.addItem(.separator())
        addItem(
            to: menu,
            title: "Hide \(AppInfo.name)",
            action: #selector(NSApplication.hide(_:)),
            key: "h",
        )
        addItem(
            to: menu,
            title: "Hide Others",
            action: #selector(NSApplication.hideOtherApplications(_:)),
            key: "h",
            modifiers: [.command, .option],
        )
        addItem(
            to: menu,
            title: "Show All",
            action: #selector(NSApplication.unhideAllApplications(_:)),
        )
        menu.addItem(.separator())
        addItem(
            to: menu,
            title: "Quit \(AppInfo.name)",
            action: #selector(NSApplication.terminate(_:)),
            key: "q",
        )
        return menuItem(title: AppInfo.name, submenu: menu)
    }

    private static func fileMenu(target: AppDelegate) -> NSMenuItem {
        let menu = NSMenu(title: "File")
        addItem(
            to: menu,
            title: "Open Folder…",
            action: #selector(AppDelegate.openFolder(_:)),
            key: "o",
            target: target,
        )
        menu.addItem(.separator())

        // Placeholders until the metadata editor lands
        let syncItem = NSMenuItem(title: "Sync Metadata", action: nil, keyEquivalent: "")
        syncItem.isEnabled = false
        menu.addItem(syncItem)
        let saveItem = NSMenuItem(title: "Save Files", action: nil, keyEquivalent: "s")
        saveItem.isEnabled = false
        menu.addItem(saveItem)

        menu.addItem(.separator())
        addItem(
            to: menu,
            title: "Clear Files",
            action: #selector(AppDelegate.clearFiles(_:)),
            target: target,
        )
        menu.addItem(.separator())
        addItem(to: menu, title: "Close", action: #selector(NSWindow.performClose(_:)), key: "w")
        return menuItem(title: "File", submenu: menu)
    }

    private static func editMenu() -> NSMenuItem {
        let menu = NSMenu(title: "Edit")
        addItem(to: menu, title: "Undo", action: Selector(("undo:")), key: "z")
        addItem(
            to: menu,
            title: "Redo",
            action: Selector(("redo:")),
            key: "z",
            modifiers: [.command, .shift],
        )
        menu.addItem(.separator())
        addItem(to: menu, title: "Cut", action: #selector(NSText.cut(_:)), key: "x")
        addItem(to: menu, title: "Copy", action: #selector(NSText.copy(_:)), key: "c")
        addItem(to: menu, title: "Paste", action: #selector(NSText.paste(_:)), key: "v")
        addItem(to: menu, title: "Delete", action: #selector(NSText.delete(_:)))
        addItem(to: menu, title: "Select All", action: #selector(NSText.selectAll(_:)), key: "a")
        return menuItem(title: "Edit", submenu: menu)
    }

    private static func viewMenu() -> NSMenuItem {
        let menu = NSMenu(title: "View")
        addItem(
            to: menu,
            title: "Enter Full Screen",
            action: #selector(NSWindow.toggleFullScreen(_:)),
            key: "f",
            modifiers: [.command, .control],
        )
        return menuItem(title: "View", submenu: menu)
    }

    private static func windowMenu() -> NSMenuItem {
        let menu = NSMenu(title: "Window")
        addItem(
            to: menu,
            title: "Minimize",
            action: #selector(NSWindow.performMiniaturize(_:)),
            key: "m",
        )
        addItem(to: menu, title: "Zoom", action: #selector(NSWindow.performZoom(_:)))
        menu.addItem(.separator())
        addItem(
            to: menu,
            title: "Bring All to Front",
            action: #selector(NSApplication.arrangeInFront(_:)),
        )
        NSApp.windowsMenu = menu
        return menuItem(title: "Window", submenu: menu)
    }

    private static func helpMenu(target: AppDelegate) -> NSMenuItem {
        let menu = NSMenu(title: "Help")
        addItem(
            to: menu,
            title: "\(AppInfo.name) Website",
            action: #selector(AppDelegate.openWebsite(_:)),
            target: target,
        )
        addItem(
            to: menu,
            title: "Report an Issue",
            action: #selector(AppDelegate.reportIssue(_:)),
            target: target,
        )
        NSApp.helpMenu = menu
        return menuItem(title: "Help", submenu: menu)
    }

    private static func addItem(
        to menu: NSMenu,
        title: String,
        action: Selector?,
        key: String = "",
        modifiers: NSEvent.ModifierFlags = [.command],
        target: AnyObject? = nil,
    ) {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.keyEquivalentModifierMask = modifiers
        item.target = target
        menu.addItem(item)
    }

    private static func menuItem(title: String, submenu: NSMenu) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.submenu = submenu
        return item
    }
}
