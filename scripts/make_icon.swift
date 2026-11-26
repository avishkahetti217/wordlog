// Renders the 1024px app icon PNG. Usage: swift scripts/make_icon.swift out.png
import AppKit

let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon_1024.png"
let px = 1024
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

let body = NSRect(x: 100, y: 100, width: 824, height: 824)
let shape = NSBezierPath(roundedRect: body, xRadius: 186, yRadius: 186)

// Drop shadow
NSGraphicsContext.saveGraphicsState()
let shadow = NSShadow()
shadow.shadowColor = NSColor.black.withAlphaComponent(0.3)
shadow.shadowBlurRadius = 28
shadow.shadowOffset = NSSize(width: 0, height: -12)
shadow.set()
NSColor(red: 0.36, green: 0.34, blue: 0.96, alpha: 1).setFill()
shape.fill()
NSGraphicsContext.restoreGraphicsState()

// Gradient fill
NSGraphicsContext.saveGraphicsState()
shape.addClip()
NSGradient(colors: [
    NSColor(red: 0.30, green: 0.40, blue: 0.98, alpha: 1),
    NSColor(red: 0.64, green: 0.36, blue: 0.96, alpha: 1),
    NSColor(red: 0.97, green: 0.42, blue: 0.62, alpha: 1),
])!.draw(in: body, angle: -50)
// Soft highlight
NSGradient(colors: [NSColor.white.withAlphaComponent(0.35), NSColor.white.withAlphaComponent(0)])!
    .draw(fromCenter: NSPoint(x: 330, y: 800), radius: 0, toCenter: NSPoint(x: 330, y: 800), radius: 520, options: [])
NSGraphicsContext.restoreGraphicsState()

// "Aa"
let desc = NSFont.systemFont(ofSize: 420, weight: .bold).fontDescriptor.withDesign(.serif)!
let font = NSFont(descriptor: desc, size: 420)!
let textShadow = NSShadow()
textShadow.shadowColor = NSColor.black.withAlphaComponent(0.18)
textShadow.shadowBlurRadius = 16
textShadow.shadowOffset = NSSize(width: 0, height: -8)
let str = NSAttributedString(string: "Aa", attributes: [.font: font, .foregroundColor: NSColor.white, .shadow: textShadow])
let sz = str.size()
str.draw(at: NSPoint(x: (CGFloat(px) - sz.width) / 2, y: (CGFloat(px) - sz.height) / 2 - 20))

// Sparkle
func sparkle(at c: NSPoint, r: CGFloat) {
    let p = NSBezierPath()
    p.move(to: NSPoint(x: c.x, y: c.y + r))
    p.curve(to: NSPoint(x: c.x + r, y: c.y), controlPoint1: NSPoint(x: c.x + r * 0.12, y: c.y + r * 0.12), controlPoint2: NSPoint(x: c.x + r * 0.12, y: c.y + r * 0.12))
    p.curve(to: NSPoint(x: c.x, y: c.y - r), controlPoint1: NSPoint(x: c.x + r * 0.12, y: c.y - r * 0.12), controlPoint2: NSPoint(x: c.x + r * 0.12, y: c.y - r * 0.12))
    p.curve(to: NSPoint(x: c.x - r, y: c.y), controlPoint1: NSPoint(x: c.x - r * 0.12, y: c.y - r * 0.12), controlPoint2: NSPoint(x: c.x - r * 0.12, y: c.y - r * 0.12))
    p.curve(to: NSPoint(x: c.x, y: c.y + r), controlPoint1: NSPoint(x: c.x - r * 0.12, y: c.y + r * 0.12), controlPoint2: NSPoint(x: c.x - r * 0.12, y: c.y + r * 0.12))
    NSColor.white.setFill()
    p.fill()
}
sparkle(at: NSPoint(x: 760, y: 770), r: 62)
sparkle(at: NSPoint(x: 690, y: 850), r: 26)

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("wrote \(out)")
