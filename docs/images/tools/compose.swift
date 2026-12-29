import AppKit
// compose hero <window.png> <ears.png> <out.png>        the Shoji window under a menu bar with the island at rest
// compose noren <out.png> <island.png>...               the island's states, one screen top each
// compose dropdown <panel.png> <icon.png> <out.png>     the menu bar dog with its dropdown
// Captures are 2x, so sizes here are pixels: a notch display's menu bar is 38 pt.
let a = CommandLine.arguments
func image(_ path: String) -> NSImage { NSImage(contentsOfFile: path)! }
func px(_ i: NSImage) -> NSSize { let r = i.representations[0]; return NSSize(width: r.pixelsWide, height: r.pixelsHigh) }
let ink = NSColor.white.withAlphaComponent(0.92)
let clockFormat = DateFormatter()
clockFormat.locale = Locale(identifier: "en_GB")
clockFormat.dateFormat = "EEE d MMM  HH.mm"
let clock = NSAttributedString(string: clockFormat.string(from: Date()), attributes: [.font: NSFont.systemFont(ofSize: 26, weight: .medium), .foregroundColor: ink])

func canvas(_ size: NSSize, draw: () -> Void) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height), bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    draw()
    NSGraphicsContext.restoreGraphicsState()
    return rep
}

/// A dark wallpaper with a translucent menu bar along the top of `rect`, the clock at its right; returns the clock's x.
@discardableResult func screen(_ rect: NSRect, bar: CGFloat, menus: Bool = false) -> CGFloat {
    NSGradient(colors: [NSColor(red: 0.20, green: 0.27, blue: 0.40, alpha: 1), NSColor(red: 0.07, green: 0.09, blue: 0.14, alpha: 1)])!.draw(in: rect, angle: -60)
    NSColor.black.withAlphaComponent(0.32).setFill()
    NSRect(x: rect.minX, y: rect.maxY - bar, width: rect.width, height: bar).fill()
    let clockX = rect.maxX - clock.size().width - 36
    clock.draw(at: NSPoint(x: clockX, y: rect.maxY - bar + (bar - clock.size().height) / 2))
    if menus {
        var x = rect.minX + 40
        for (i, title) in ["Shoji", "File", "Edit", "Threads", "Panes", "View", "Window", "Help"].enumerated() {
            let text = NSAttributedString(string: title, attributes: [.font: NSFont.systemFont(ofSize: 26, weight: i == 0 ? .bold : .medium), .foregroundColor: ink])
            text.draw(at: NSPoint(x: x, y: rect.maxY - bar + (bar - text.size().height) / 2))
            x += text.size().width + 38
        }
    }
    return clockX
}

/// The island hangs from the top middle of `rect`; a camera's lens marks its middle as the notch.
func island(_ shot: NSImage, in rect: NSRect, bar: CGFloat) {
    let s = px(shot)
    shot.draw(in: NSRect(x: rect.midX - s.width / 2, y: rect.maxY - s.height, width: s.width, height: s.height))
    let lens = NSRect(x: rect.midX - 9, y: rect.maxY - bar / 2 - 9, width: 18, height: 18)
    NSColor(red: 0.07, green: 0.08, blue: 0.11, alpha: 1).setFill()
    NSBezierPath(ovalIn: lens).fill()
    NSColor(red: 0.16, green: 0.20, blue: 0.32, alpha: 1).setFill()
    NSBezierPath(ovalIn: lens.insetBy(dx: 5, dy: 5)).fill()
}

let out: String, rep: NSBitmapImageRep
switch a[1] {
case "hero":
    let window = image(a[2]), ears = image(a[3]), w = px(window), bar: CGFloat = 76
    let size = NSSize(width: w.width + 560, height: bar + w.height + 40)
    out = a[4]
    rep = canvas(size) {
        let all = NSRect(origin: .zero, size: size)
        screen(all, bar: bar, menus: true)
        island(ears, in: all, bar: bar)
        window.draw(in: NSRect(x: (size.width - w.width) / 2, y: size.height - bar - w.height - 10, width: w.width, height: w.height))
    }
case "noren":
    let shots = a[3...].map(image), bar: CGFloat = 76, gap: CGFloat = 20
    let width = shots.map { px($0).width }.max()! + 560
    let heights = shots.map { max(px($0).height + 70, 190) }
    let size = NSSize(width: width, height: heights.reduce(0, +) + gap * CGFloat(shots.count - 1))
    out = a[2]
    rep = canvas(size) {
        var top = size.height
        for (shot, height) in zip(shots, heights) {
            let strip = NSRect(x: 0, y: top - height, width: width, height: height)
            screen(strip, bar: bar)
            island(shot, in: strip, bar: bar)
            top -= height + gap
        }
    }
default:
    let panel = image(a[2]), p = px(panel), bar: CGFloat = 56
    // The dog draws its outline black or white by the menu bar's appearance; this bar is dark, so whiten the grey parts.
    let iconRep = NSBitmapImageRep(data: image(a[3]).tiffRepresentation!)!
    for y in 0..<iconRep.pixelsHigh { for x in 0..<iconRep.pixelsWide {
        let c = iconRep.colorAt(x: x, y: y)!.usingColorSpace(.deviceRGB)!
        if c.alphaComponent > 0, c.saturationComponent < 0.25 { iconRep.setColor(NSColor(deviceRed: 1, green: 1, blue: 1, alpha: c.alphaComponent), atX: x, y: y) }
    } }
    let icon = NSImage(size: iconRep.size); icon.addRepresentation(iconRep)
    let iconPx = NSSize(width: CGFloat(iconRep.pixelsWide) / 2, height: CGFloat(iconRep.pixelsHigh) / 2)
    let size = NSSize(width: p.width + 240, height: bar + p.height + 40)
    out = a[4]
    rep = canvas(size) {
        let clockX = screen(NSRect(origin: .zero, size: size), bar: bar)
        let iconX = clockX - iconPx.width - 120
        icon.draw(in: NSRect(x: iconX, y: size.height - bar + (bar - iconPx.height) / 2, width: iconPx.width, height: iconPx.height))
        // The panel hangs from the dog, its 20 pt (40 px) shade margin overlapping the bar's edge.
        panel.draw(in: NSRect(x: min(iconX - 40, size.width - p.width - 8), y: size.height - bar - p.height + 28, width: p.width, height: p.height))
    }
}
try! rep.representation(using: .png, properties: [:])!.write(to: URL(filePath: out))
print(rep.pixelsWide, rep.pixelsHigh)
