import AppKit

let out = CommandLine.arguments[1]
let entries: [(Int, String)] = [
    (16, "icon_16x16.png"), (32, "icon_16x16@2x.png"),
    (32, "icon_32x32.png"), (64, "icon_32x32@2x.png"),
    (128, "icon_128x128.png"), (256, "icon_128x128@2x.png"),
    (256, "icon_256x256.png"), (512, "icon_256x256@2x.png"),
    (512, "icon_512x512.png"), (1024, "icon_512x512@2x.png")
]
try FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
for (size, filename) in entries {
    let image = NSImage(size: NSSize(width: size, height: size))
    image.lockFocus()
    guard let ctx = NSGraphicsContext.current?.cgContext else { fatalError("No drawing context") }
    let inset = CGFloat(size) * 0.045
    let shape = CGRect(x: inset, y: inset, width: CGFloat(size)-2*inset, height: CGFloat(size)-2*inset)
    let corner = CGFloat(size) * 0.235
    let path = CGPath(roundedRect: shape, cornerWidth: corner, cornerHeight: corner, transform: nil)
    ctx.addPath(path)
    ctx.clip()
    let colors = [NSColor(calibratedRed: 0.36, green: 0.62, blue: 0.43, alpha: 1).cgColor,
                  NSColor(calibratedRed: 0.08, green: 0.27, blue: 0.18, alpha: 1).cgColor] as CFArray
    let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1])!
    ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: CGFloat(size)), end: CGPoint(x: CGFloat(size), y: 0), options: [])

    // Soft glass highlight behind the timepiece.
    ctx.setFillColor(NSColor.white.withAlphaComponent(0.12).cgColor)
    ctx.fillEllipse(in: CGRect(x: CGFloat(size)*0.07, y: CGFloat(size)*0.57, width: CGFloat(size)*0.8, height: CGFloat(size)*0.8))

    let center = CGPoint(x: CGFloat(size)*0.5, y: CGFloat(size)*0.51)
    let radius = CGFloat(size)*0.285
    ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.96).cgColor)
    ctx.setLineWidth(CGFloat(size)*0.047)
    ctx.setLineCap(.round)
    ctx.strokeEllipse(in: CGRect(x: center.x-radius, y: center.y-radius, width: radius*2, height: radius*2))
    ctx.setLineWidth(CGFloat(size)*0.055)
    ctx.move(to: CGPoint(x: center.x, y: center.y+radius*0.61))
    ctx.addLine(to: CGPoint(x: center.x, y: center.y))
    ctx.addLine(to: CGPoint(x: center.x+radius*0.49, y: center.y-radius*0.25))
    ctx.strokePath()
    ctx.setFillColor(NSColor(calibratedRed: 0.84, green: 0.93, blue: 0.57, alpha: 1).cgColor)
    ctx.fillEllipse(in: CGRect(x: center.x-CGFloat(size)*0.035, y: center.y-CGFloat(size)*0.035, width: CGFloat(size)*0.07, height: CGFloat(size)*0.07))

    // Crisp inset edge gives the tile the familiar macOS icon finish.
    ctx.addPath(path)
    ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.38).cgColor)
    ctx.setLineWidth(max(1, CGFloat(size)*0.006))
    ctx.strokePath()
    image.unlockFocus()
    let tiff = image.tiffRepresentation!
    let rep = NSBitmapImageRep(data: tiff)!
    let png = rep.representation(using: .png, properties: [:])!
    try png.write(to: URL(fileURLWithPath: out).appendingPathComponent(filename))
}
