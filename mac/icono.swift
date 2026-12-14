// Dibuja el ícono de El Totymetro (nube con rayo) y arma un .iconset.
// Uso: swift icono.swift <carpeta.iconset>
import AppKit

let destino = CommandLine.arguments[1]
try? FileManager.default.createDirectory(atPath: destino, withIntermediateDirectories: true)

func dibujar(_ lado: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: lado, pixelsHigh: lado, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let s = CGFloat(lado) / 1024
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.scaleBy(x: s, y: s)
    ctx.translateBy(x: 0, y: 1024); ctx.scaleBy(x: 1, y: -1) // origen arriba a la izquierda

    let base = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
    NSGradient(starting: NSColor(srgbRed: 0.36, green: 0.25, blue: 0.84, alpha: 1),
               ending: NSColor(srgbRed: 0.16, green: 0.10, blue: 0.48, alpha: 1))!.draw(in: base, angle: -90)

    NSColor(srgbRed: 0.95, green: 0.93, blue: 1, alpha: 1).setFill()
    for (x, y, r) in [(390.0, 450.0, 140.0), (530.0, 400.0, 165.0), (655.0, 475.0, 120.0), (460.0, 520.0, 125.0), (590.0, 530.0, 115.0)] {
        NSBezierPath(ovalIn: NSRect(x: x - r, y: y - r, width: r * 2, height: r * 2)).fill()
    }

    NSColor(srgbRed: 1, green: 0.82, blue: 0.10, alpha: 1).setFill()
    let rayo = NSBezierPath()
    rayo.move(to: NSPoint(x: 545, y: 590)); rayo.line(to: NSPoint(x: 430, y: 770)); rayo.line(to: NSPoint(x: 515, y: 770))
    rayo.line(to: NSPoint(x: 465, y: 885)); rayo.line(to: NSPoint(x: 625, y: 700)); rayo.line(to: NSPoint(x: 540, y: 700))
    rayo.line(to: NSPoint(x: 595, y: 590)); rayo.close(); rayo.fill()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

for base in [16, 32, 128, 256, 512] {
    try! dibujar(base).write(to: URL(fileURLWithPath: "\(destino)/icon_\(base)x\(base).png"))
    try! dibujar(base * 2).write(to: URL(fileURLWithPath: "\(destino)/icon_\(base)x\(base)@2x.png"))
}
print("ícono listo")
