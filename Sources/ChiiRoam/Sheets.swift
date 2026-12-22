import AppKit
import ImageIO

// Local v2 sheets have eight columns, top-left origin and 192 × 208 cells.
struct Sheet {
    static let folders = Roster.ids
    static let names = Roster.names
    static func available(in folder: URL) -> [String] {
        folders.filter { key in
            let url = folder.appendingPathComponent(key).appendingPathComponent("spritesheet.png")
            guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let metadata = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any]
            else { return false }
            return metadata[kCGImagePropertyPixelWidth] as? Int == 1536 &&
                   metadata[kCGImagePropertyPixelHeight] as? Int == 2288
        }
    }
    static let lengths = [6, 8, 8, 4, 5, 8, 6, 6, 6]
    let rows: [[NSImage]]

    init?(_ url: URL) {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
              image.width == 1536, image.height == 2288 else { return nil }
        var clips = [[NSImage]]()
        for (row, length) in Self.lengths.enumerated() {
            var clip = [NSImage]()
            for col in 0..<length {
                let rect = CGRect(x: 192*col, y: 208*row, width: 192, height: 208)
                guard let frame = image.cropping(to: rect) else { return nil }
                clip.append(NSImage(cgImage: frame, size: NSSize(width: 192, height: 208)))
            }
            clips.append(clip)
        }
        rows = clips
    }

    func frame(row: Int, tick: Int) -> NSImage {
        let clip = rows[row]
        return clip[(tick / (row == 0 ? 2 : 1)) % clip.count]
    }
}
