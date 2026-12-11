// The frame's collage as the desktop picture, each display in its own shape.
//
// The page is asked of the admin preview, which draws any shape a request names
// on top of the saved settings: so it needs the admin page without a password.
// The frame's /state token changes whenever its page would (new birds, another
// station), which is when every display is drawn again; a display plugged in
// takes the newest page of its shape, drawn once if there is none yet.
// macOS keeps a picture per Space and sets only the one in front, so a switch
// to another Space puts the current page there too.

import AppKit

let frame = "http://localhost:8765"  // setup-mac.sh's PORT
let pictures = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Pictures/Fugleramme")
let pollSeconds = 5.0
let keptPictures = 5  // the newest stay in the folder, for a photo screen saver

// Sortable as text, so the newest picture is the last name.
let stampFormat: DateFormatter = {
    let format = DateFormatter()
    format.locale = Locale(identifier: "en_US_POSIX")
    format.dateFormat = "yyyyMMdd-HHmmss"
    return format
}()

/// The frame's web shapes and heights (`WEB_ASPECTS`, `WEB_HEIGHTS` in src/fugleramme/config.py).
let aspects: [(name: String, ratio: Double)] = [
    ("16:9", 16 / 9), ("16:10", 16 / 10), ("4:3", 4 / 3), ("3:2", 3 / 2), ("12:5", 12 / 5),
]

struct PageShape: Hashable {
    let aspect: String
    let resolution: String
}

/// The page shape that fits a display `width` x `height` pixels.
func pageShape(width: Double, height: Double) -> PageShape {
    let ratio = width / height
    let aspect = aspects.min { abs($0.ratio - ratio) < abs($1.ratio - ratio) }!.name
    let resolution = height >= 2160 ? "4K" : height >= 1440 ? "1440p" : height >= 1080 ? "1080p" : "720p"
    return PageShape(aspect: aspect, resolution: resolution)
}

/// A GET that returns the status, the body and the ETag; status 0 when the frame did not answer.
func fetch(_ url: URL, etag: String? = nil, timeout: TimeInterval) -> (status: Int, body: Data, etag: String?) {
    var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: timeout)
    if let etag { request.setValue(etag, forHTTPHeaderField: "If-None-Match") }
    var answer: (Int, Data, String?) = (0, Data(), nil)
    let done = DispatchSemaphore(value: 0)
    URLSession.shared.dataTask(with: request) { data, response, _ in
        if let http = response as? HTTPURLResponse {
            answer = (http.statusCode, data ?? Data(), http.value(forHTTPHeaderField: "ETag"))
        }
        done.signal()
    }.resume()
    done.wait()
    return answer
}

final class Wallpaper {
    private let queue = DispatchQueue(label: "wallpaper")  // owns the two below
    private var token: String?
    private var drawn: [PageShape: (etag: String, file: URL)] = [:]  // the current page of each shape

    func start() {
        try? FileManager.default.createDirectory(at: pictures, withIntermediateDirectories: true)
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.update(redraw: false) }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.update(redraw: false) }
        Timer.scheduledTimer(withTimeInterval: pollSeconds, repeats: true) { [weak self] _ in self?.poll() }
        poll()
    }

    private func poll() {
        queue.async {
            let answer = fetch(URL(string: "\(frame)/state")!, timeout: pollSeconds)
            guard answer.status == 200,
                  let state = try? JSONSerialization.jsonObject(with: answer.body) as? [String: Any],
                  let token = state["token"] as? String, token != self.token
            else { return }
            self.token = token
            DispatchQueue.main.async { self.update(redraw: true) }
        }
    }

    /// Puts a page of each display's shape on that display. `redraw` asks the frame
    /// again for every shape shown; without it, only for shapes not drawn yet.
    func update(redraw: Bool) {
        let screens = NSScreen.screens.map { screen in
            (screen, pageShape(width: screen.frame.width * screen.backingScaleFactor,
                               height: screen.frame.height * screen.backingScaleFactor))
        }
        queue.async {
            let shapes = Set(screens.map { $0.1 })
            if redraw {
                self.drawn = self.drawn.filter { shapes.contains($0.key) }  // the rest are stale now
            }
            var wrote = false
            for shape in shapes where redraw || self.drawn[shape] == nil {
                wrote = self.draw(shape) || wrote
            }
            if wrote { self.prune() }
            let files = self.drawn.mapValues(\.file)
            DispatchQueue.main.async {
                for (screen, shape) in screens {
                    guard let file = files[shape], NSWorkspace.shared.desktopImageURL(for: screen) != file else { continue }
                    try? NSWorkspace.shared.setDesktopImageURL(file, for: screen, options: [
                        .imageScaling: NSImageScaling.scaleProportionallyUpOrDown.rawValue,
                        .allowClipping: true,
                    ])
                }
            }
        }
    }

    /// Asks the frame for a page of one shape and saves it if it changed; true if saved.
    /// A new name each time, since macOS does not redraw a picture whose path it shows.
    private func draw(_ shape: PageShape) -> Bool {
        var parts = URLComponents(string: "\(frame)/preview.png")!
        parts.queryItems = [.init(name: "web_aspect", value: shape.aspect), .init(name: "web_resolution", value: shape.resolution)]
        let answer = fetch(parts.url!, etag: drawn[shape]?.etag, timeout: 60)
        guard answer.status == 200, let etag = answer.etag else { return false }  // a 304 keeps the page drawn
        let name = "collage-\(stampFormat.string(from: Date()))-\(shape.aspect.replacingOccurrences(of: ":", with: "x"))-\(shape.resolution).png"
        let file = pictures.appendingPathComponent(name)
        guard (try? answer.body.write(to: file)) != nil else { return false }
        drawn[shape] = (etag, file)
        return true
    }

    /// Keeps the newest pictures and every one on a display now.
    private func prune() {
        let shown = Set(drawn.values.map(\.file))
        let files = (try? FileManager.default.contentsOfDirectory(at: pictures, includingPropertiesForKeys: nil)) ?? []
        let collages = files.filter { $0.lastPathComponent.hasPrefix("collage-") }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }  // newest first: the names carry the time
        for old in collages.dropFirst(keptPictures) where !shown.contains(old) {
            try? FileManager.default.removeItem(at: old)
        }
    }
}
