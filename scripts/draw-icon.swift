// Run: swift scripts/draw-icon.swift <output.png>, then scripts/make-icon.sh makes the icon sizes.
import AppKit

// Draws the Code Grail icon at 1024 x 1024: a gold grail with a code sign on a dark indigo tile.
let size: CGFloat = 1024
let image = NSImage(size: NSSize(width: size, height: size))
image.lockFocus()
let ctx = NSGraphicsContext.current!.cgContext

// The tile of the macOS icon grid: 824 points with a corner radius of 185.
let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
let tilePath = CGPath(roundedRect: tile, cornerWidth: 185, cornerHeight: 185, transform: nil)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: NSColor.black.withAlphaComponent(0.35).cgColor)
ctx.addPath(tilePath); ctx.setFillColor(NSColor.black.cgColor); ctx.fillPath()
ctx.restoreGState()
ctx.saveGState()
ctx.addPath(tilePath); ctx.clip()
let space = CGColorSpaceCreateDeviceRGB()
let background = CGGradient(colorsSpace: space, colors: [
    NSColor(red: 0.20, green: 0.16, blue: 0.45, alpha: 1).cgColor,
    NSColor(red: 0.06, green: 0.05, blue: 0.17, alpha: 1).cgColor] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(background, start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])
// A soft light behind the cup.
let glow = CGGradient(colorsSpace: space, colors: [
    NSColor(red: 1, green: 0.82, blue: 0.4, alpha: 0.45).cgColor,
    NSColor(red: 1, green: 0.82, blue: 0.4, alpha: 0).cgColor] as CFArray, locations: [0, 1])!
ctx.drawRadialGradient(glow, startCenter: CGPoint(x: 512, y: 640), startRadius: 0,
                       endCenter: CGPoint(x: 512, y: 640), endRadius: 330, options: [])
ctx.restoreGState()

// The grail: a bowl, a stem with a knot and a foot.
let grail = CGMutablePath()
// Bowl: a wide top that narrows to the stem.
grail.move(to: CGPoint(x: 300, y: 760))
grail.addLine(to: CGPoint(x: 724, y: 760))
grail.addCurve(to: CGPoint(x: 548, y: 500), control1: CGPoint(x: 724, y: 600), control2: CGPoint(x: 640, y: 520))
// Stem with a knot.
grail.addLine(to: CGPoint(x: 540, y: 455))
grail.addCurve(to: CGPoint(x: 540, y: 395), control1: CGPoint(x: 580, y: 440), control2: CGPoint(x: 580, y: 410))
grail.addLine(to: CGPoint(x: 548, y: 330))
// Foot.
grail.addCurve(to: CGPoint(x: 680, y: 250), control1: CGPoint(x: 560, y: 285), control2: CGPoint(x: 640, y: 270))
grail.addLine(to: CGPoint(x: 680, y: 220))
grail.addLine(to: CGPoint(x: 344, y: 220))
grail.addLine(to: CGPoint(x: 344, y: 250))
grail.addCurve(to: CGPoint(x: 476, y: 330), control1: CGPoint(x: 384, y: 270), control2: CGPoint(x: 464, y: 285))
grail.addLine(to: CGPoint(x: 484, y: 395))
grail.addCurve(to: CGPoint(x: 484, y: 455), control1: CGPoint(x: 444, y: 410), control2: CGPoint(x: 444, y: 440))
grail.addLine(to: CGPoint(x: 476, y: 500))
grail.addCurve(to: CGPoint(x: 300, y: 760), control1: CGPoint(x: 384, y: 520), control2: CGPoint(x: 300, y: 600))
grail.closeSubpath()

ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: NSColor.black.withAlphaComponent(0.5).cgColor)
ctx.addPath(grail); ctx.setFillColor(NSColor.black.cgColor); ctx.fillPath()
ctx.restoreGState()
ctx.saveGState()
ctx.addPath(grail); ctx.clip()
let gold = CGGradient(colorsSpace: space, colors: [
    NSColor(red: 1.00, green: 0.90, blue: 0.55, alpha: 1).cgColor,
    NSColor(red: 0.96, green: 0.72, blue: 0.25, alpha: 1).cgColor,
    NSColor(red: 0.72, green: 0.48, blue: 0.12, alpha: 1).cgColor] as CFArray, locations: [0, 0.45, 1])!
ctx.drawLinearGradient(gold, start: CGPoint(x: 300, y: 760), end: CGPoint(x: 724, y: 220), options: [])
ctx.restoreGState()
// The rim of the bowl.
ctx.setFillColor(NSColor(red: 1, green: 0.95, blue: 0.75, alpha: 1).cgColor)
ctx.fill(CGRect(x: 300, y: 744, width: 424, height: 16))

// The code sign on the bowl.
let paragraph = NSMutableParagraphStyle(); paragraph.alignment = .center
let text = NSAttributedString(string: "</>", attributes: [
    .font: NSFont.monospacedSystemFont(ofSize: 120, weight: .heavy),
    .foregroundColor: NSColor(red: 0.12, green: 0.09, blue: 0.30, alpha: 0.9),
    .paragraphStyle: paragraph])
text.draw(in: CGRect(x: 300, y: 560, width: 424, height: 160))

image.unlockFocus()
let rep = NSBitmapImageRep(data: image.tiffRepresentation!)!
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
