import AppKit

/// Ícone da barra de menus: bateria com o nível atual e uma marca no limite escolhido.
enum MenuBarIcon {
    static func image(percent: Int?, limit: Int?) -> NSImage {
        let size = NSSize(width: 26, height: 13)
        let image = NSImage(size: size, flipped: false) { _ in
            let body = NSRect(x: 0.75, y: 1.25, width: 22, height: 10.5)
            let outline = NSBezierPath(roundedRect: body, xRadius: 2.5, yRadius: 2.5)
            outline.lineWidth = 1.2
            NSColor.black.setStroke()
            outline.stroke()

            let tip = NSBezierPath(roundedRect: NSRect(x: 23.5, y: 4.5, width: 1.8, height: 4), xRadius: 0.8, yRadius: 0.8)
            NSColor.black.setFill()
            tip.fill()

            let inner = body.insetBy(dx: 2, dy: 2)
            if let percent {
                let fraction = CGFloat(min(max(percent, 0), 100)) / 100
                let fill = NSRect(x: inner.minX, y: inner.minY, width: inner.width * fraction, height: inner.height)
                NSBezierPath(roundedRect: fill, xRadius: 1, yRadius: 1).fill()
            }

            // Marca do limite (some quando o limite é 100%).
            if let limit, limit < 100 {
                let x = inner.minX + inner.width * CGFloat(limit) / 100
                let marker = NSBezierPath()
                marker.move(to: NSPoint(x: x, y: 0))
                marker.line(to: NSPoint(x: x, y: size.height))
                // Abre um vão transparente ao redor da marca para ela aparecer sobre o preenchimento.
                NSGraphicsContext.current?.compositingOperation = .clear
                marker.lineWidth = 3
                marker.stroke()
                NSGraphicsContext.current?.compositingOperation = .sourceOver
                marker.lineWidth = 1.2
                marker.stroke()
            }
            return true
        }
        // Template: o macOS pinta em preto ou branco conforme o tema da barra.
        image.isTemplate = true
        return image
    }
}
