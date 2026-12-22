// Draws the Closer icon. Run:  swift icon.swift icon.png   (install.sh does not run this; it uses Closer.icns)
import AppKit

let size = 1024.0
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size), bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                           bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

// Standard macOS icon shape: an 824pt rounded square centred on a 1024pt canvas, with a soft shadow.
let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
NSGraphicsContext.saveGraphicsState()
let shadow = NSShadow()
shadow.shadowColor = NSColor.black.withAlphaComponent(0.3)
shadow.shadowBlurRadius = 20
shadow.shadowOffset = NSSize(width: 0, height: -10)
shadow.set()
NSColor.black.setFill()
tile.fill()
NSGraphicsContext.restoreGraphicsState()

// Evening sky: you are out, the Mac is still up.
NSGradient(starting: NSColor(red: 0.33, green: 0.40, blue: 0.82, alpha: 1),
           ending: NSColor(red: 0.08, green: 0.09, blue: 0.24, alpha: 1))!.draw(in: tile, angle: -90)

let config = NSImage.SymbolConfiguration(pointSize: 400, weight: .medium).applying(.init(hierarchicalColor: .white))
let glyph = NSImage(systemSymbolName: "macbook.and.iphone", accessibilityDescription: nil)!.withSymbolConfiguration(config)!
glyph.draw(in: NSRect(x: (size - glyph.size.width) / 2, y: (size - glyph.size.height) / 2 - 30,
                      width: glyph.size.width, height: glyph.size.height))

// The same green "on" light the window shows.
NSColor(red: 0.20, green: 0.84, blue: 0.42, alpha: 1).setFill()
NSBezierPath(ovalIn: NSRect(x: 724, y: 724, width: 88, height: 88)).fill()

try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
