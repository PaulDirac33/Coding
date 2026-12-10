//
//  CamoFill.swift
//  AmmoTrack
//
//  Mimetica per le barre dei grafici: la stessa dello sfondo (i colori vengono da `CamoPainter`), ma più chiara
//  e a chiazze piccole. È una tessera quadrata che si ripete senza giunture, usata come riempimento (`ImagePaint`).
//  Per schiarirla o scurirla basta cambiare `lift`; per chiazze più grandi o più piccole, `blobScale`.
//  (Versione per macOS: identica a quella iOS, ma l'immagine è una NSImage invece di una UIImage.)
//

import SwiftUI
import AppKit

/// Disegno della tessera (nonisolated come `CamoPainter`: lo chiama il Canvas).
nonisolated enum CamoTile {
    /// Quanto è più chiara dello sfondo (1 = identica allo sfondo).
    static let lift: Double = 4
    /// Lato della tessera, in punti.
    static let side: CGFloat = 96
    /// Dimensione delle chiazze rispetto allo sfondo (più alto = chiazze più grandi).
    static let blobScale: CGFloat = 0.7
    /// Quante chiazze rispetto allo sfondo (la tessera è molto più piccola dello schermo).
    static let density: Double = 0.55

    static func paint(in context: inout GraphicsContext, size: CGSize) {
        func lifted(_ r: Double, _ g: Double, _ b: Double) -> Color {
            Color(red: min(r * lift, 1), green: min(g * lift, 1), blue: min(b * lift, 1))
        }

        context.fill(Path(CGRect(origin: .zero, size: size)),
                     with: .color(lifted(CamoPainter.base.red, CamoPainter.base.green, CamoPainter.base.blue)))

        var rng = SeededGenerator(seed: 20_261_121)
        for layer in CamoPainter.layers {
            let color = lifted(layer.red, layer.green, layer.blue)
            let count = max(4, Int((Double(layer.count) * density).rounded()))
            for _ in 0..<count {
                let cx = CGFloat.random(in: 0...1, using: &rng) * size.width
                let cy = CGFloat.random(in: 0...1, using: &rng) * size.height
                let radius = CGFloat.random(in: layer.minRadius...layer.maxRadius, using: &rng) * size.width * blobScale
                let stretch = CGFloat.random(in: 1.0...1.7, using: &rng)
                let turn = CGFloat.random(in: 0...(2 * .pi), using: &rng)
                let shape = CamoPainter.blob(center: .zero, radius: radius, stretch: stretch, turn: turn, rng: &rng)
                // La chiazza si disegna anche spostata di un lato in ogni direzione: così la tessera si ripete senza giunture.
                for dx in [-size.width, 0, size.width] {
                    for dy in [-size.height, 0, size.height] {
                        context.fill(shape.offsetBy(dx: cx + dx, dy: cy + dy), with: .color(color))
                    }
                }
            }
        }
    }
}

/// Il riempimento: `.foregroundStyle(CamoFill.style)`.
@MainActor
enum CamoFill {
    /// Se la tessera non si riesce a creare, ripiega sul verde chiaro dell'app.
    static let style: AnyShapeStyle = {
        let tile = Canvas { context, size in
            CamoTile.paint(in: &context, size: size)
        }
        .frame(width: CamoTile.side, height: CamoTile.side)

        let renderer = ImageRenderer(content: tile)
        renderer.scale = 3
        guard let image = renderer.nsImage else { return AnyShapeStyle(Palette.militaryGreenLight) }
        return AnyShapeStyle(ImagePaint(image: Image(nsImage: image), scale: 1))
    }()
}
