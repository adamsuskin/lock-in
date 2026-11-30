import AppKit
import LockInCore
import ServiceManagement
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let store = FocusStore(log: EventLog(url: EventLog.defaultURL()))
    private var statusItem: NSStatusItem!
    private var settingsWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
        trackStatusAppearance()
        enableLaunchAtLoginOnFirstRun()
    }

    // MARK: Launch at login

    private var launchesAtLogin: Bool { SMAppService.mainApp.status == .enabled }

    /// Registers as a login item the first time the app runs from an Applications
    /// folder. After that the user's choice (the menu toggle) is respected.
    private func enableLaunchAtLoginOnFirstRun() {
        let key = "didConfigureLaunchAtLogin"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        let path = Bundle.main.bundlePath
        guard path.hasPrefix("/Applications/") || path.hasPrefix(NSHomeDirectory() + "/Applications/") else { return }
        try? SMAppService.mainApp.register()
        UserDefaults.standard.set(true, forKey: key)
    }

    @objc private func toggleLaunchAtLogin() {
        do {
            if launchesAtLogin { try SMAppService.mainApp.unregister() } else { try SMAppService.mainApp.register() }
        } catch {
            let alert = NSAlert(error: error)
            alert.messageText = "Couldn't change Launch at Login"
            alert.informativeText = "Install the app with scripts/install.sh (it must live in an Applications folder).\n\n" + error.localizedDescription
            alert.runModal()
        }
    }

    // MARK: Status item

    /// Re-renders the menu bar button whenever the store changes.
    private func trackStatusAppearance() {
        updateStatusButton()
        withObservationTracking {
            _ = store.state
        } onChange: { [weak self] in
            // onChange fires before the mutation lands; hop to the next turn.
            Task { @MainActor in self?.trackStatusAppearance() }
        }
    }

    private func updateStatusButton() {
        guard let button = statusItem.button else { return }
        let active = store.active
        let symbol = active == nil ? "lock.open" : "lock.fill"
        button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: "Lock In")
        if let active {
            button.title = " " + Self.truncate(active.title, to: 32)
            button.imagePosition = .imageLeading
        } else {
            button.title = ""
            button.imagePosition = .imageOnly
        }
    }

    private static func truncate(_ s: String, to limit: Int) -> String {
        s.count <= limit ? s : String(s.prefix(limit - 1)) + "…"
    }

    // MARK: Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        // Top: focuses. Selecting one makes it the active priority.
        if store.focuses.isEmpty {
            let empty = NSMenuItem(title: "No priorities yet", action: nil, keyEquivalent: "")
            empty.isEnabled = false
            menu.addItem(empty)
        } else {
            for focus in store.focuses {
                let item = NSMenuItem(title: focus.title, action: #selector(selectFocus(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = focus.id
                item.state = focus.id == store.state.activeID ? .on : .off
                menu.addItem(item)
            }
        }

        // Middle: operations on the active focus.
        menu.addItem(.separator())
        let hasActive = store.active != nil
        let complete = NSMenuItem(title: "Mark Complete", action: hasActive ? #selector(markComplete) : nil, keyEquivalent: "")
        let cancel = NSMenuItem(title: "Mark Canceled", action: hasActive ? #selector(markCanceled) : nil, keyEquivalent: "")
        for item in [complete, cancel] {
            item.target = self
            menu.addItem(item)
        }

        // Bottom: settings / admin.
        menu.addItem(.separator())
        let set = NSMenuItem(title: "Set Priorities…", action: #selector(showSettings), keyEquivalent: ",")
        set.target = self
        menu.addItem(set)
        let login = NSMenuItem(title: "Launch at Login", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
        login.target = self
        login.state = launchesAtLogin ? .on : .off
        menu.addItem(login)
        let reveal = NSMenuItem(title: "Show Log in Finder", action: #selector(revealLog), keyEquivalent: "")
        reveal.target = self
        menu.addItem(reveal)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Lock In", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    // MARK: Actions

    @objc private func selectFocus(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? UUID else { return }
        store.activate(id)
    }

    @objc private func markComplete() { store.completeActive() }
    @objc private func markCanceled() { store.cancelActive() }

    @objc private func revealLog() {
        let url = store.logURL
        if FileManager.default.fileExists(atPath: url.path) {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } else {
            NSWorkspace.shared.open(url.deletingLastPathComponent())
        }
    }

    @objc private func showSettings() {
        if settingsWindow == nil {
            let hosting = NSHostingController(rootView: SettingsView(store: store))
            let window = NSWindow(contentViewController: hosting)
            window.title = "Set Priorities"
            window.styleMask = [.titled, .closable, .resizable]
            window.setContentSize(NSSize(width: 460, height: 380))
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
        }
        NSApp.activate()
        settingsWindow?.makeKeyAndOrderFront(nil)
    }
}
