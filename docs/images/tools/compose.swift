import AppKit
// compose <window.png> <panel.png> <icon.png> <out.png> [--dog-only]
let a = CommandLine.arguments
let window = NSImage(contentsOfFile: a[1])!, panel = NSImage(contentsOfFile: a[2])!
// The dog draws its outline black or white by the menu bar's appearance; this bar is dark, so whiten the grey parts.
let iconRep = NSBitmapImageRep(data: NSImage(contentsOfFile: a[3])!.tiffRepresentation!)!
for y in 0..<iconRep.pixelsHigh { for x in 0..<iconRep.pixelsWide {
    let c = iconRep.colorAt(x: x, y: y)!.usingColorSpace(.deviceRGB)!
    if c.alphaComponent > 0, c.saturationComponent < 0.25 { iconRep.setColor(NSColor(deviceRed: 1, green: 1, blue: 1, alpha: c.alphaComponent), atX: x, y: y) }
} }
let icon = NSImage(size: iconRep.size); icon.addRepresentation(iconRep)
let dogOnly = a.contains("--dog-only")
func px(_ i: NSImage) -> NSSize { let r = i.representations[0]; return NSSize(width: r.pixelsWide, height: r.pixelsHigh) }
let w = px(window), p = px(panel), iconPx = NSSize(width: CGFloat(iconRep.pixelsWide) / 2, height: CGFloat(iconRep.pixelsHigh) / 2)
let bar: CGFloat = 56
let size = dogOnly ? NSSize(width: p.width + 240, height: bar + p.height + 40) : NSSize(width: w.width + 560, height: bar + w.height + 40)
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height), bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let all = NSRect(origin: .zero, size: size)
NSGradient(colors: [NSColor(red: 0.20, green: 0.27, blue: 0.40, alpha: 1), NSColor(red: 0.07, green: 0.09, blue: 0.14, alpha: 1)])!.draw(in: all, angle: -60)
// The menu bar over a dark wallpaper: translucent dark, the clock and the dog at the right.
NSColor.black.withAlphaComponent(0.32).setFill()
NSRect(x: 0, y: size.height - bar, width: size.width, height: bar).fill()
let clock = NSAttributedString(string: "Wed 9 Dec  22.18", attributes: [.font: NSFont.systemFont(ofSize: 26, weight: .medium), .foregroundColor: NSColor.white.withAlphaComponent(0.92)])
let clockX = size.width - clock.size().width - 36
clock.draw(at: NSPoint(x: clockX, y: size.height - bar + (bar - clock.size().height) / 2))
let iconX = clockX - iconPx.width - 120
icon.draw(in: NSRect(x: iconX, y: size.height - bar + (bar - iconPx.height) / 2, width: iconPx.width, height: iconPx.height))
if !dogOnly {
    window.draw(in: NSRect(x: 0, y: size.height - bar - w.height - 10, width: w.width, height: w.height))
}
// The panel hangs from the dog, its 20 pt (40 px) shade margin overlapping the bar's edge.
let panelX = min(iconX - 40, size.width - p.width - 8)
panel.draw(in: NSRect(x: panelX, y: size.height - bar - p.height + 28, width: p.width, height: p.height))
NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(filePath: a[4]))
print(size)
