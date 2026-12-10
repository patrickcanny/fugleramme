// Runs the menu's own listing path with an empty environment, as launchd starts
// it, against the running frame, and checks the page shape picked per display.
// From this folder:
//   swiftc -swift-version 5 -parse-as-library Birds.swift Wallpaper.swift check.swift -o /tmp/birds-check
//   env -i HOME="$HOME" /tmp/birds-check

import Foundation

@main
enum Check {
    static func main() {
        let result = runBirds([])
        guard result.ok else { fatalError("birds failed: \(result.error)") }
        let listing = parse(result.output)
        precondition(!listing.stations.isEmpty || listing.other != nil, "expected the menu's stations")
        let current = listing.stations.filter { $0.current }.count + (listing.other == nil ? 0 : 1)
        precondition(current == 1, "expected one current station, got \(current)")

        let parsed = parse("  Orion [near] Boulder [20056]\n* Mix [15036, 19102]\n* showing station(s) 1, 2, not in the list\n")
        precondition(parsed.stations.map { $0.name } == ["Orion [near] Boulder", "Mix"])
        precondition(parsed.stations.map { $0.ids } == ["20056", "15036, 19102"])
        precondition(parsed.stations.map { $0.current } == [false, true])
        precondition(parsed.other == "showing station(s) 1, 2, not in the list")

        // Display pixels -> the frame's page shape: ultrawides, a 14" MacBook, common monitors.
        let displays: [(Double, Double, String, String)] = [
            (3840, 1600, "12:5", "1440p"), (3440, 1440, "12:5", "1440p"), (3024, 1964, "3:2", "1440p"),
            (2560, 1600, "16:10", "1440p"), (3840, 2160, "16:9", "4K"), (1920, 1080, "16:9", "1080p"),
        ]
        for (width, height, aspect, resolution) in displays {
            let shape = pageShape(width: width, height: height)
            precondition(shape == PageShape(aspect: aspect, resolution: resolution), "\(width)x\(height) gave \(shape)")
        }

        for station in listing.stations { print(station.current ? "✓" : " ", station.name, "-", station.ids) }
        print("ok")
    }
}
