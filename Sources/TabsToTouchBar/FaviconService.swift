import AppKit
import CryptoKit
import Foundation

final class FaviconService {
    private let memoryCache = NSCache<NSString, NSImage>()
    private let monogramCache = NSCache<NSString, NSImage>()
    private let cacheDirectory: URL
    private let session: URLSession
    private var inFlight: [String: [(NSImage?) -> Void]] = [:]
    private let lock = NSLock()

    init() {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        self.cacheDirectory = base.appendingPathComponent("TabsToTouchBar/favicons", isDirectory: true)
        try? FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)

        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 3.0
        config.timeoutIntervalForResource = 5.0
        config.httpMaximumConnectionsPerHost = 2
        self.session = URLSession(configuration: config)
    }

    func cachedOrFallbackIcon(for hostKey: String, displayName: String, isLocalFile: Bool) -> NSImage {
        if isLocalFile {
            return NSImage(systemSymbolName: "doc.fill", accessibilityDescription: "Local File")
                ?? monogramImage(for: "F", key: hostKey)
        }
        if let mem = memoryCache.object(forKey: hostKey as NSString) {
            return mem
        }
        let fileURL = diskURL(for: hostKey)
        if let diskImage = NSImage(contentsOf: fileURL) {
            memoryCache.setObject(diskImage, forKey: hostKey as NSString)
            return diskImage
        }
        return monogramImage(for: displayName, key: hostKey)
    }

    func loadFaviconIfNeeded(
        hostKey: String,
        displayName: String,
        faviconURL: URL?,
        isLocalFile: Bool,
        completion: @escaping (NSImage) -> Void
    ) {
        if isLocalFile { return }
        if memoryCache.object(forKey: hostKey as NSString) != nil { return }

        let fileURL = diskURL(for: hostKey)
        if FileManager.default.fileExists(atPath: fileURL.path),
           let diskImage = NSImage(contentsOf: fileURL) {
            memoryCache.setObject(diskImage, forKey: hostKey as NSString)
            DispatchQueue.main.async {
                completion(diskImage)
            }
            return
        }

        guard let primaryURL = faviconURL else { return }

        lock.lock()
        if inFlight[hostKey] != nil {
            inFlight[hostKey]?.append { img in
                if let img { completion(img) }
            }
            lock.unlock()
            return
        }
        inFlight[hostKey] = [{ img in
            if let img { completion(img) }
        }]
        lock.unlock()

        fetchImage(from: primaryURL) { [weak self] image in
            guard let self else { return }
            if let image {
                self.finishFetch(hostKey: hostKey, image: image)
                return
            }
            // Fallback to Google S2 favicon service for sites without root /favicon.ico
            let cleanHost = displayName.split(separator: ":").first.map(String.init) ?? displayName
            if let encoded = cleanHost.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
               let fallbackURL = URL(string: "https://www.google.com/s2/favicons?domain=\(encoded)&sz=64") {
                self.fetchImage(from: fallbackURL) { [weak self] fallbackImage in
                    self?.finishFetch(hostKey: hostKey, image: fallbackImage)
                }
            } else {
                self.finishFetch(hostKey: hostKey, image: nil)
            }
        }
    }

    // MARK: - Private

    private func fetchImage(from url: URL, completion: @escaping (NSImage?) -> Void) {
        session.dataTask(with: url) { data, response, _ in
            guard let http = response as? HTTPURLResponse,
                  (200..<300).contains(http.statusCode),
                  let data,
                  !data.isEmpty,
                  let image = NSImage(data: data),
                  image.size.width > 0,
                  image.size.height > 0 else {
                completion(nil)
                return
            }
            completion(image)
        }.resume()
    }

    private func finishFetch(hostKey: String, image: NSImage?) {
        if let image {
            memoryCache.setObject(image, forKey: hostKey as NSString)
            if let tiff = image.tiffRepresentation,
               let rep = NSBitmapImageRep(data: tiff),
               let png = rep.representation(using: .png, properties: [:]) {
                try? png.write(to: diskURL(for: hostKey), options: .atomic)
            }
        }

        lock.lock()
        let callbacks = inFlight.removeValue(forKey: hostKey) ?? []
        lock.unlock()

        DispatchQueue.main.async {
            for cb in callbacks {
                cb(image)
            }
        }
    }

    private func diskURL(for hostKey: String) -> URL {
        let digest = SHA256.hash(data: Data(hostKey.utf8))
        let hex = digest.map { String(format: "%02x", $0) }.joined()
        return cacheDirectory.appendingPathComponent("\(hex).png")
    }

    private func monogramImage(for label: String, key: String) -> NSImage {
        if let cached = monogramCache.object(forKey: key as NSString) {
            return cached
        }

        let size = NSSize(width: 16, height: 16)
        let firstChar = label.first(where: { $0.isLetter || $0.isNumber })?.uppercased() ?? "•"
        let palette: [NSColor] = [
            NSColor(calibratedRed: 0.24, green: 0.52, blue: 0.96, alpha: 1),
            NSColor(calibratedRed: 0.89, green: 0.34, blue: 0.31, alpha: 1),
            NSColor(calibratedRed: 0.18, green: 0.69, blue: 0.49, alpha: 1),
            NSColor(calibratedRed: 0.85, green: 0.56, blue: 0.16, alpha: 1),
            NSColor(calibratedRed: 0.61, green: 0.38, blue: 0.89, alpha: 1),
            NSColor(calibratedRed: 0.16, green: 0.67, blue: 0.78, alpha: 1)
        ]
        let hash = abs(key.utf8.reduce(0) { ($0 &* 31) &+ Int($1) })
        let bg = palette[hash % palette.count]

        let image = NSImage(size: size, flipped: false) { rect in
            let path = NSBezierPath(roundedRect: rect, xRadius: 4, yRadius: 4)
            bg.setFill()
            path.fill()

            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 10, weight: .bold),
                .foregroundColor: NSColor.white
            ]
            let attrStr = NSAttributedString(string: firstChar, attributes: attrs)
            let strSize = attrStr.size()
            let drawRect = NSRect(
                x: (rect.width - strSize.width) / 2,
                y: (rect.height - strSize.height) / 2,
                width: strSize.width,
                height: strSize.height
            )
            attrStr.draw(in: drawRect)
            return true
        }
        monogramCache.setObject(image, forKey: key as NSString)
        return image
    }
}
