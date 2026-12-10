// Runs the menu's own listing path with an empty environment, as launchd starts
// it, against the running frame. From this folder:
//   swiftc -swift-version 5 -parse-as-library Birds.swift check.swift -o /tmp/birds-check
//   env -i HOME="$HOME" /tmp/birds-check

import Foundation

@main
enum Check {
    static func main() {
        let result = runBirds([])
        guard result.ok else { fatalError("birds failed: \(result.error)") }
        let listing = parse(result.output)
        precondition(listing.stations.count >= 20, "expected the station list, got \(listing.stations.count)")
        let current = listing.stations.filter { $0.current }.count + (listing.other == nil ? 0 : 1)
        precondition(current == 1, "expected one current station, got \(current)")

        let parsed = parse("  boulder         Orion, near Boulder, Colorado\n* showing station(s) 1,2, not in the list\n")
        precondition(parsed.stations.map { $0.name } == ["boulder"])
        precondition(parsed.stations[0].label == "Orion, near Boulder, Colorado" && !parsed.stations[0].current)
        precondition(parsed.other == "showing station(s) 1,2, not in the list")

        for station in listing.stations { print(station.current ? "✓" : " ", station.name, "-", station.label) }
        print("ok")
    }
}
