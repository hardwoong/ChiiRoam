import AppKit
import ImageIO

// Local v2 sheets have eight columns, top-left origin and 192 × 208 cells.
struct Sheet {
    static let folders = Roster.ids
    static let names = Roster.names
    static func available(in folder: URL) -> [String] {
        folders.filter { key in
            Pack.valid(folder.appendingPathComponent(key).appendingPathComponent("spritesheet.png"))
        }
    }
    static func neutral(_ url: URL) -> NSImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cell = CGImageSourceCreateImageAtIndex(source, 0, nil)?
                .cropping(to: CGRect(x: 0, y: 0, width: 192, height: 208)) else { return nil }
        return NSImage(cgImage: cell, size: NSSize(width: 192, height: 208))
    }
    static let lengths = [6, 8, 8, 4, 5, 8, 6, 6, 6]
    let rows: [[NSImage]]
    /// Sixteen looks, clockwise from straight up, kept in rows 9 and 10.
    private let gaze: [NSImage]
    /// Tailed friends facing right are drawn as mirrored left pictures, so the tail stays behind.
    /// Gliders also walk upright with the sideways look.
    let tailed: Bool
    let glides: Bool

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
        var looks = [NSImage]()
        for n in 0..<16 {
            guard let cell = image.cropping(to: CGRect(x: 192*(n % 8), y: 208*(9+n/8), width: 192, height: 208)) else { return nil }
            looks.append(NSImage(cgImage: cell, size: NSSize(width: 192, height: 208)))
        }
        gaze = looks
        let key = url.deletingLastPathComponent().lastPathComponent
        (tailed, glides) = (Roster.tailed.contains(key), Roster.gliders.contains(key))
    }

    func cell(_ row: Int, _ col: Int) -> NSImage { row < 9 ? rows[row][col] : gaze[(row-9)*8+col] }
}

enum Retouch {
    private static func canvas(_ image: NSImage, _ w: Int, _ h: Int) -> CGContext {
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w*4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.interpolationQuality = image.size.width > 60 ? .high : .none
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        image.draw(in: NSRect(x: 0, y: 0, width: w, height: h))
        NSGraphicsContext.restoreGraphicsState()
        return ctx
    }
    private static func result(_ ctx: CGContext) -> NSImage {
        NSImage(cgImage: ctx.makeImage()!, size: NSSize(width: ctx.width, height: ctx.height))
    }

    /// Silhouette of a companion nobody has met yet.
    static func silhouette(_ image: NSImage, _ hex: Int) -> NSImage {
        let ctx = canvas(image, 192, 208)
        ctx.setBlendMode(.sourceIn)
        ctx.setFillColor(CGColor(srgbRed: Double(hex >> 16)/255, green: Double(hex >> 8 & 255)/255, blue: Double(hex & 255)/255, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: 192, height: 208))
        return result(ctx)
    }

    /// Reduce a frame to the three shades of the pocket screen.
    static func dots(_ image: NSImage, silhouette: Bool) -> NSImage {
        let (w, h) = image.size.width == 256 ? (64, 64) : (48, 52)
        let ctx = canvas(image, w, h)
        let px = ctx.data!.bindMemory(to: UInt8.self, capacity: w*h*4)
        for n in 0..<w*h {
            let c = px + n*4, alpha = Double(c[3])
            let v = alpha > 0 ? (Double(max(c[0], c[1], c[2])) + Double(min(c[0], c[1], c[2])))/2/alpha : 0
            let hex = silhouette || (0.5..<0.8).contains(v) ? 0x7d8f68 : v < 0.5 ? 0x2f3b2c : 0xe3ecc4
            let on = alpha >= 120
            (c[0], c[1], c[2], c[3]) = on ? (UInt8(hex >> 16), UInt8(hex >> 8 & 255), UInt8(hex & 255), 255) : (0, 0, 0, 0)
        }
        return result(ctx)
    }
}
