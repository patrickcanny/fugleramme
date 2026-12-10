// A menu bar switcher for the local Fugleramme frame's BirdWeather station.
// The list and the switching are the `birds` command's; this only shows them.

import AppKit

let birds = NSString(string: "~/.local/bin/birds").expandingTildeInPath
let adminPage = URL(string: "\(frame)/admin")!

struct Station {
    let name: String
    let ids: String  // what `birds` switches to
    let current: Bool
}

/// Runs `birds` with a PATH that finds docker, since launchd gives an app almost none.
func runBirds(_ arguments: [String]) -> (ok: Bool, output: String, error: String) {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: birds)
    process.arguments = arguments
    var environment = ProcessInfo.processInfo.environment
    environment["PATH"] = "\(NSHomeDirectory())/.local/bin:/usr/local/bin:/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin"
    process.environment = environment
    let output = Pipe()
    let error = Pipe()
    process.standardOutput = output
    process.standardError = error
    do {
        try process.run()
    } catch {
        return (false, "", "\(error)")
    }
    let out = output.fileHandleForReading.readDataToEndOfFile()
    let err = error.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    return (process.terminationStatus == 0, String(decoding: out, as: UTF8.self), String(decoding: err, as: UTF8.self))
}

/// `birds` lists one entry a line: a `*` on the one showing, its name, then its IDs in brackets.
/// A station set by ID outside the list comes as "* showing station(s) <ids>, not in the list".
func parse(_ listing: String) -> (stations: [Station], other: String?) {
    var stations: [Station] = []
    var other: String?
    for line in listing.split(separator: "\n") {
        let current = line.hasPrefix("*")
        let rest = line.dropFirst().trimmingCharacters(in: .whitespaces)
        if rest.hasPrefix("showing station(s)") {
            other = rest
            continue
        }
        guard rest.hasSuffix("]"), let open = rest.range(of: " [", options: .backwards) else { continue }
        let ids = String(rest[open.upperBound..<rest.index(before: rest.endIndex)])
        stations.append(Station(name: String(rest[..<open.lowerBound]), ids: ids, current: current))
    }
    return (stations, other)
}

/// A little round pixel bird, one point a pixel. A template image, so the menu bar
/// tints it to match light and dark mode as it does its own icons.
let birdPixels = """
    ....####........
    ...######.......
    ..##.#####......
    ###########...##
    ..###########.##
    ..#############.
    ..#############.
    ..############..
    ...##########...
    ....########....
    ......#..#......
    .....##.##......
    """.split(separator: "\n")

func birdIcon() -> NSImage {
    let size = NSSize(width: birdPixels[0].count, height: birdPixels.count)
    let image = NSImage(size: size, flipped: true) { _ in
        for (y, row) in birdPixels.enumerated() {
            for (x, cell) in row.enumerated() where cell == "#" {
                NSRect(x: x, y: y, width: 1, height: 1).fill()
            }
        }
        return true
    }
    image.isTemplate = true
    image.accessibilityDescription = "Bird station"
    return image
}

final class App: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    let menu = NSMenu()
    let wallpaper = Wallpaper()
    var switching = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem.button?.image = birdIcon()
        menu.delegate = self
        statusItem.menu = menu
        refresh()
        wallpaper.start()
    }

    // Re-read on every open, so a switch made with `birds` in a terminal shows too.
    func menuWillOpen(_ menu: NSMenu) {
        if !switching { refresh() }
    }

    func refresh() {
        DispatchQueue.global().async {
            let result = runBirds([])
            DispatchQueue.main.async {
                self.build(result.ok ? parse(result.output) : nil, failure: result.error)
            }
        }
    }

    func build(_ listing: (stations: [Station], other: String?)?, failure: String) {
        menu.removeAllItems()
        if let listing {
            if let other = listing.other {
                menu.addItem(disabled: other.capitalizedFirst)
            }
            for station in listing.stations {
                let item = NSMenuItem(title: station.name, action: #selector(pick(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = station.ids
                item.state = station.current ? .on : .off
                menu.addItem(item)
            }
        } else {
            let reason = failure.split(separator: "\n").first.map(String.init) ?? "no answer"
            menu.addItem(disabled: "Frame not reachable: \(reason)")
        }
        menu.addItem(.separator())
        menu.addItem(action: "Open admin page", #selector(openAdmin), target: self)
        menu.addItem(action: "Quit", #selector(NSApplication.terminate(_:)), target: NSApp)
    }

    @objc func pick(_ sender: NSMenuItem) {
        guard let ids = sender.representedObject as? String else { return }
        switching = true
        statusItem.button?.appearsDisabled = true
        DispatchQueue.global().async {
            let result = runBirds([ids])
            DispatchQueue.main.async {
                self.switching = false
                self.statusItem.button?.appearsDisabled = false
                if !result.ok { self.alert("Couldn't switch to \(sender.title)", result.error) }
                self.refresh()
            }
        }
    }

    @objc func openAdmin() {
        NSWorkspace.shared.open(adminPage)
    }

    func alert(_ title: String, _ detail: String) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = detail.trimmingCharacters(in: .whitespacesAndNewlines)
        alert.runModal()
    }
}

extension NSMenu {
    func addItem(disabled title: String) {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        addItem(item)
    }

    func addItem(action title: String, _ selector: Selector, target: AnyObject) {
        let item = NSMenuItem(title: title, action: selector, keyEquivalent: "")
        item.target = target
        addItem(item)
    }
}

extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
