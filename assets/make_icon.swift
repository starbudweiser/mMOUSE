// Icône de mMOUSE : carré arrondi en aplat, silhouette de souris blanche. Ni ombre, ni contour, ni dégradé.
import AppKit
let out = CommandLine.arguments[1]
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
NSColor(srgbRed: 0.616, green: 0.090, blue: 0.302, alpha: 1).setFill()
NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 186, yRadius: 186).fill()
let mouse = NSBezierPath(roundedRect: NSRect(x: 357, y: 280, width: 310, height: 464), xRadius: 155, yRadius: 174)
mouse.appendRoundedRect(NSRect(x: 488, y: 548, width: 48, height: 124), xRadius: 24, yRadius: 24)
mouse.windingRule = .evenOdd
NSColor.white.setFill(); mouse.fill()
NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
