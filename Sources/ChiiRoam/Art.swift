import AppKit

// Pixel coordinates start at the top left. Four poses per spirit.
enum Art {
    static func frame(_ id: Int, _ pose: Int) -> NSImage {
        NSImage(size: NSSize(width: 20, height: 20), flipped: false) { _ in
            NSGraphicsContext.current?.shouldAntialias = false
            let ink = 0x423341
            let accent = [0x68bc86, 0xe58d56, 0xe47998][id]
            let light = [0xb7ed87, 0xffcd78, 0xffbed0][id]
            func box(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: Int) {
                NSColor(srgbRed: CGFloat(c >> 16)/255, green: CGFloat((c>>8)&255)/255,
                        blue: CGFloat(c&255)/255, alpha: 1).setFill()
                NSRect(x: x, y: 20-y-h, width: w, height: h).fill()
            }
            if id == 0 {
                box(9,3,2,5,ink)
                box(4,2,5,3,ink); box(6,4,4,2,ink); box(5,3,3,1,light)
                box(11,1,5,4,ink); box(12,2,3,2,accent)
            } else if id == 1 {
                box(10,1,2,4,ink); box(11,1,3,1,ink)
                box(5,3,10,4,ink); box(6,4,8,3,accent)
            } else {
                for (x,y) in [(8,0),(5,2),(11,2),(8,4)] {
                    box(x,y,4,4,ink); box(x+1,y+1,2,2,light)
                }
                box(9,3,2,2,0xffcd51)
            }
            let sleep = pose == 3
            let feet = pose == 1 ? 1 : pose == 2 ? -1 : 0
            box(5+feet,16,4,3,ink); box(11-feet,16,4,3,ink)
            for (i,x) in [6,4,3,2,2,2,2,2,2,2,3,4,6].enumerated() {
                box(x,i+5,20-x*2,1,ink)
                if i > 0 && i < 12 {
                    box(x+1,i+5,18-x*2,1,i < 3 ? light : i > 9 ? accent : 0xfff3d8)
                }
            }
            for x in [6,12] {
                box(x,sleep ? 12 : 10,2,sleep ? 1 : 3,ink)
                if !sleep { box(x,10,1,1,0xffffff) }
            }
            box(4,13,2,1,0xff9798); box(14,13,2,1,0xff9798)
            box(9,13,2,1,ink)
            if !sleep { box(16,11,1,6,ink); box(15,9,3,3,accent); box(16,8,1,2,light) }
            return true
        }
    }
}
