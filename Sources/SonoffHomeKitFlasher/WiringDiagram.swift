import SwiftUI

/// Схема: USB-TTL адаптер слева, плата Sonoff справа, 4 цветных провода.
struct WiringDiagram: View {
    let modelName: String

    private struct Wire {
        let from: String
        let to: String
        let color: Color
        let note: String
    }

    private let wires: [Wire] = [
        Wire(from: "3V3", to: "3V3", color: .red, note: tr("питание 3.3 В")),
        Wire(from: "TXD", to: "RX", color: .orange, note: tr("передача → приём")),
        Wire(from: "RXD", to: "TX", color: .green, note: tr("приём ← передача")),
        Wire(from: "GND", to: "GND", color: .gray, note: tr("земля"))
    ]

    var body: some View {
        Canvas { ctx, size in
            let boxW: CGFloat = 190
            let top: CGFloat = 16
            let rowH: CGFloat = 44
            let boxH = rowH * CGFloat(wires.count) + 44
            let left = CGRect(x: 8, y: top, width: boxW, height: boxH)
            let right = CGRect(x: size.width - boxW - 8, y: top, width: boxW, height: boxH)

            ctx.fill(Path(roundedRect: left, cornerRadius: 12), with: .color(Color.red.opacity(0.12)))
            ctx.stroke(Path(roundedRect: left, cornerRadius: 12), with: .color(Color.red.opacity(0.5)), lineWidth: 1.5)
            ctx.fill(Path(roundedRect: right, cornerRadius: 12), with: .color(Color.blue.opacity(0.10)))
            ctx.stroke(Path(roundedRect: right, cornerRadius: 12), with: .color(Color.blue.opacity(0.5)), lineWidth: 1.5)

            ctx.draw(Text(tr("USB-адаптер")).font(.headline), at: CGPoint(x: left.midX, y: left.minY + 18))
            ctx.draw(Text("Sonoff \(modelName)").font(.headline), at: CGPoint(x: right.midX, y: right.minY + 18))

            for (i, w) in wires.enumerated() {
                let y = top + 44 + rowH * CGFloat(i) + rowH / 2 - 6
                let a = CGPoint(x: left.maxX - 14, y: y)
                let b = CGPoint(x: right.minX + 14, y: y)

                // штырьки
                ctx.fill(Path(ellipseIn: CGRect(x: a.x - 6, y: a.y - 6, width: 12, height: 12)), with: .color(.primary))
                ctx.fill(Path(ellipseIn: CGRect(x: b.x - 6, y: b.y - 6, width: 12, height: 12)), with: .color(.primary))

                // подписи контактов
                ctx.draw(Text(w.from).font(.system(size: 15, weight: .bold, design: .monospaced)),
                         at: CGPoint(x: a.x - 16, y: y), anchor: .trailing)
                ctx.draw(Text(w.to).font(.system(size: 15, weight: .bold, design: .monospaced)),
                         at: CGPoint(x: b.x + 16, y: y), anchor: .leading)

                // провод
                var p = Path()
                p.move(to: a)
                p.addLine(to: b)
                ctx.stroke(p, with: .color(w.color), style: StrokeStyle(lineWidth: 4, lineCap: .round))

                // пояснение над проводом
                ctx.draw(Text(w.note).font(.caption).foregroundColor(.secondary),
                         at: CGPoint(x: (a.x + b.x) / 2, y: y - 11))
            }

            ctx.draw(Text(tr("перемычка → 3.3V")).font(.caption).foregroundColor(.red),
                     at: CGPoint(x: left.midX, y: left.maxY - 10))
            ctx.draw(Text(tr("кнопка = режим прошивки")).font(.caption).foregroundColor(.secondary),
                     at: CGPoint(x: right.midX, y: right.maxY - 10))
        }
        .frame(height: 16 + 44 * 4 + 44 + 16)
        .frame(maxWidth: 760)
        .environment(\.layoutDirection, .leftToRight)
    }
}
