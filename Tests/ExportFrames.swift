// Regenerate the Windows palette sprite data from the same geometry as AppKit.
import Foundation
@main struct ExportFrames {
    static func main() throws {
        let frames = (0..<3).map { id in
            (0..<4).map { pose in
                var pixels = Array(repeating: -1, count: 400)
                Spirit.draw(id, pose) { x,y,w,h,color in
                    for row in y..<y+h {
                        for col in x..<x+w { pixels[row*20+col] = color }
                    }
                }
                return pixels
            }
        }
        print(String(decoding: try JSONEncoder().encode(frames), as: UTF8.self))
    }
}
