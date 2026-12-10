//
//  GlassSegmented.swift
//
//  Selettore in vetro con la bolla che segue il puntatore, come i selettori dell'app iOS.
//
//  COME È FATTO (dal basso verso l'alto)
//   1. la barra: Liquid Glass chiaro, senza velo scuro (come sull'iPhone);
//   2. la bolla: vetro vero trasparente (rifrange lo sfondo e la barra); premuta si ingrandisce, si allunga con la
//      velocità e rimbalza sui bordi;
//   3. le voci, SOPRA la bolla (restano sempre nitide, come sull'iPhone): bianche fuori dalla bolla, colorate
//      (verde militare o il colore che scegli) SOLO sotto la bolla e un po' ingrandite. Sono due copie: la bianca
//      ha un buco, la colorata è ritagliata dalla bolla.
//  Le voci le disegna chi usa il selettore (`content`), SENZA colorarle: il colore lo mette GlassSegmented.
//  Voci alte (simbolo sopra e scritta sotto): `height` più grande e `GlassStackedLabel` come contenuto.
//
//  NOTA: su macOS non esiste un controllo di sistema con la bolla di vetro dell'iPhone (UISegmentedControl):
//  NSSegmentedControl non la ha. Qui la bolla è costruita con il Liquid Glass di SwiftUI.
//

import SwiftUI

// MARK: - Da regolare

/// Quanto è più chiara la barra (0 = vetro puro, 0.1 = molto più chiara).
let glassBarLift: Double = 0.06
/// Tinta bianca della bolla a riposo e premuta (0 = vetro puro, trasparente; più alto = più lattiginoso).
let glassBubbleRestTint: Double = 0.03
let glassBubblePressedTint: Double = 0.06
/// Riflesso bianco in alto nella bolla, a riposo e premuta (0 = nessuno).
let glassBubbleRestShine: Double = 0.35
let glassBubblePressedShine: Double = 0.6
/// Ingrandimento di simbolo e scritta sotto la bolla mentre la tocchi o la trascini (1 = nessuno, 1.2 = +20%).
let glassLensZoomPressed: CGFloat = 1.1
/// Ingrandimento a bolla ferma (1 = nessuno).
let glassLensZoomAtRest: CGFloat = 1.0

// MARK: - Selettore

/// Barra di vetro con una "bolla" che segue il puntatore in modo continuo.
/// Larghezza: o fissi quella di ogni voce (`segmentWidth`), oppure fissi quella di tutta
/// la barra (`totalWidth`) e le voci si dividono lo spazio in parti uguali.
struct GlassSegmented<T: Hashable, Content: View>: View {
    let options: [T]
    @Binding var selection: T
    var segmentWidth: CGFloat
    let height: CGFloat
    let walls: Edge.Set                    // lati dove la lente sbatte e si schiaccia
    let underLensColor: (T) -> Color       // colore della voce SOTTO la bolla (parametro `tint` dell'init)
    let baseColor: Color                   // colore delle voci fuori dalla bolla
    let content: (T, Bool) -> Content      // (voce, è selezionata?) — senza colori: li mette il selettore

    /// Margine fra il bordo della barra e la prima/ultima voce.
    /// (Statica e calcolata perché serve già dentro l'init; nei tipi generici
    /// Swift non ammette proprietà statiche memorizzate.)
    private static var barInset: CGFloat { 3 }

    init(options: [T],
         selection: Binding<T>,
         segmentWidth: CGFloat = 80,
         totalWidth: CGFloat? = nil,
         height: CGFloat = 36,
         walls: Edge.Set = .horizontal,
         tint: @escaping (T) -> Color = { _ in Palette.militaryGreenLight },
         baseColor: Color = Color.white,
         @ViewBuilder content: @escaping (T, Bool) -> Content) {
        self.options = options
        self._selection = selection
        self.height = height
        self.walls = walls
        self.underLensColor = tint
        self.baseColor = baseColor
        if let totalWidth, !options.isEmpty {
            // barra = voci + un margine a ciascun capo
            self.segmentWidth = (totalWidth - 2 * Self.barInset) / CGFloat(options.count)
        } else {
            self.segmentWidth = segmentWidth
        }
        self.content = content
    }

    private struct DragState: Equatable {
        var x: CGFloat          // centro della lente
        var velocity: CGFloat   // velocità orizzontale in punti al secondo
    }

    /// Stato del trascinamento (nil = a riposo). Si azzera da solo, anche se il gesto viene annullato,
    /// e lo fa con una molla poco smorzata: è quella che dà il rimbalzo.
    @GestureState(resetTransaction: Transaction(animation: .spring(response: 0.50, dampingFraction: 0.48)))
    private var drag: DragState? = nil

    private var inset: CGFloat { Self.barInset }

    private var index: Int { options.firstIndex(of: selection) ?? 0 }
    private var pressed: Bool { drag != nil }

    var body: some View {
        let w = segmentWidth
        let n = CGFloat(options.count)
        let lo = inset + w / 2
        let hi = inset + n * w - w / 2
        let center = drag?.x ?? (inset + CGFloat(index) * w + w / 2)
        let speed = min(abs(drag?.velocity ?? 0) / 3000, 1)          // 0...1
        let base: CGFloat = pressed ? 1.12 : 1
        let stretchX = pressed ? 0.14 * speed : 0                       // si allunga quando corri
        let squashY = pressed ? 0.06 * speed : 0                        // e si schiaccia un po'
        let lensW = w - 2
        let lensH = height - inset * 2 + (pressed ? 8 : 0)

        ZStack(alignment: .leading) {
            track

            GlassBubble(pressed: pressed)
                .frame(width: lensW, height: lensH)
                .modifier(LensEffect(center: center,
                                     scaleX: base + stretchX,
                                     scaleY: base - squashY,
                                     wallLeading: walls.contains(.leading) ? -2 : nil,
                                     wallTrailing: walls.contains(.trailing) ? w * n + inset * 2 + 2: nil))

            // Le voci stanno SOPRA la bolla: simbolo e scritta restano sempre ben leggibili.
            labels(center: center, segment: w)
                .frame(width: w * n + inset * 2, height: height)
                .allowsHitTesting(false)
        }
        .frame(width: w * n + inset * 2, height: height)
        .contentShape(Capsule())
        .gesture(
            DragGesture(minimumDistance: 0)
                .updating($drag) { g, state, transaction in
                    // Al primo tocco la lente raggiunge il punto con una molla, poi segue senza ritardo.
                    let first: Animation? = (state == nil)
                        ? Animation.spring(response: 0.30, dampingFraction: 0.62)
                        : nil
                    transaction.animation = first
                    state = DragState(x: min(max(g.location.x, lo), hi),
                                      velocity: g.velocity.width)
                }
                .onChanged { g in
                    // La voce selezionata cambia mentre la lente ci passa sopra.
                    let c = min(max(g.location.x, lo), hi)
                    let i = min(max(Int(((c - inset) / w).rounded(.down)), 0), options.count - 1)
                    if options[i] != selection { selection = options[i] }
                }
        )
    }

    // MARK: Voci (bianche fuori dalla bolla, colorate sotto)

    /// Fuori dalla bolla: voci bianche ferme (sotto la bolla c'è un buco).
    /// Dentro la bolla: la copia colorata, ingrandita attorno al proprio centro e ritagliata dal bordo della bolla.
    private func labels(center: CGFloat, segment w: CGFloat) -> some View {
        ZStack {
            labelRow(colored: false, center: center, segment: w)
                .mask {
                    Rectangle()
                        .overlay(alignment: .leading) {
                            lensCutout(center: center, segment: w).blendMode(.destinationOut)
                        }
                        .compositingGroup()
                }
            labelRow(colored: true, center: center, segment: w)
                .mask(alignment: .leading) { lensCutout(center: center, segment: w) }
                .accessibilityHidden(true)          // la copia bianca è quella che legge VoiceOver
        }
    }

    private func labelRow(colored: Bool, center: CGFloat, segment w: CGFloat) -> some View {
        HStack(spacing: 0) {
            ForEach(options.indices, id: \.self) { i in
                content(options[i], i == index)
                    .foregroundStyle(colored ? underLensColor(options[i]) : baseColor)
                    .scaleEffect(colored ? zoom(i, center: center, segment: w) : 1)
                    .frame(width: w, height: height)
            }
        }
        .padding(.horizontal, inset)
        .animation(.easeOut(duration: 0.15), value: index)
    }

    /// La sagoma della bolla (bordo morbido): segue il centro della lente, nello spazio della barra.
    private func lensCutout(center: CGFloat, segment w: CGFloat) -> some View {
        Capsule()
            .frame(width: w, height: height)
            .blur(radius: 2)
            .offset(x: center - w / 2)
    }

    /// Ingrandimento della voce `i` (solo nella copia sotto la bolla): massimo con la bolla centrata su di lei, nullo quando è sulla vicina.
    private func zoom(_ i: Int, center: CGFloat, segment w: CGFloat) -> CGFloat {
        let labelCenter = inset + CGFloat(i) * w + w / 2
        let coverage = max(0, 1 - abs(center - labelCenter) / w)
        let z = pressed ? glassLensZoomPressed : glassLensZoomAtRest
        return 1 + (z - 1) * coverage
    }

    /// La barra: Liquid Glass chiaro (macOS 26); prima, materiale traslucido.
    @ViewBuilder
    private var track: some View {
        if #available(macOS 26.0, *) {
            Color.clear
                .glassEffect(.regular, in: Capsule())
                .overlay(Capsule().fill(Color.white.opacity(glassBarLift)))
        } else {
            Capsule()
                .fill(Color.white.opacity(0.08))
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 1))
        }
    }
}

// MARK: - La bolla

/// La bolla di vetro: Liquid Glass trasparente (`.clear`), con riflesso in alto, bordo luminoso e ombra.
/// A riposo è leggera; premuta si fa più luminosa e proietta un'ombra più marcata.
/// Sta SOTTO le voci del selettore: non le copre. Prima di macOS 26: capsula di materiale.
struct GlassBubble: View {
    let pressed: Bool

    var body: some View {
        if #available(macOS 26.0, *) {
            liquid
        } else {
            classic
        }
    }

    @available(macOS 26.0, *)
    private var liquid: some View {
        Color.clear
            .glassEffect(.clear.tint(Color.white.opacity(pressed ? glassBubblePressedTint : glassBubbleRestTint)),
                         in: Capsule())
            .overlay(
                Capsule().fill(LinearGradient(
                    colors: [Color.white.opacity(0.16), Color.clear, Color.white.opacity(0.05)],
                    startPoint: .top, endPoint: .bottom))
                .opacity(pressed ? glassBubblePressedShine : glassBubbleRestShine))
            .overlay(
                Capsule().strokeBorder(LinearGradient(
                    colors: [Color.white.opacity(0.80), Color.white.opacity(0.10), Color.white.opacity(0.45)],
                    startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.2)
                .opacity(pressed ? 1 : 0.55))
            .shadow(color: Color.black.opacity(pressed ? 0.30 : 0.10),
                    radius: pressed ? 10 : 4, y: pressed ? 3 : 1)
            .animation(.easeOut(duration: 0.15), value: pressed)
            .allowsHitTesting(false)
    }

    private var classic: some View {
        Capsule()
            .fill(.ultraThinMaterial)
            .overlay(Capsule().fill(Color.white.opacity(pressed ? 0.12 : 0.06)))
            .overlay(Capsule().strokeBorder(Color.white.opacity(pressed ? 0.45 : 0.20), lineWidth: 1))
            .shadow(color: Color.black.opacity(pressed ? 0.40 : 0.14), radius: pressed ? 12 : 5, y: pressed ? 4 : 2)
            .animation(.easeOut(duration: 0.15), value: pressed)
            .allowsHitTesting(false)
    }
}

// MARK: - Etichette

/// Testo di una voce del selettore: più marcato se selezionata. Il colore lo decide GlassSegmented
/// (bianco fuori dalla bolla, colorato sotto).
func glassLabel(_ text: String, selected: Bool) -> some View {
    Text(text)
        .font(.system(size: 13, weight: selected ? .semibold : .medium))
}

/// Voce alta: simbolo sopra e scritta sotto, come la barra delle pagine e il selettore ricaricate/comprate dell'iPhone.
/// Va con un selettore alto (`height` 46 o più).
struct GlassStackedLabel: View {
    let symbol: String
    let title: String
    var iconSize: CGFloat = 15

    var body: some View {
        VStack(spacing: 1) {
            Image(systemName: symbol)
                .font(.system(size: iconSize, weight: .semibold))
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .lineLimit(1)
        }
    }
}

/// Quattro pallini: `filled` pieni e gli altri vuoti (1 = ●○○○, 4 = ●●●●).
struct DotsLabel: View {
    let filled: Int
    let selected: Bool

    private var color: Color { selected ? Color.white : Color.white.opacity(0.68) }

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<4, id: \.self) { i in
                ZStack {
                    if i < filled {
                        Circle().fill(color)
                    } else {
                        Circle().strokeBorder(color, lineWidth: 1.2)
                    }
                }
                .frame(width: 7, height: 7)
            }
        }
    }
}
/// Posiziona e deforma la lente (sostituisce scaleEffect + offset).
/// Deve sapere dove si trova la lente a ogni fotogramma, compreso lo "sfondamento" della molla:
/// se supera un muro, il bordo si ferma lì e il resto si schiaccia contro di esso.
private struct LensEffect: GeometryEffect {
    var center: CGFloat           // centro X della lente, nello spazio della barra
    var scaleX: CGFloat
    var scaleY: CGFloat
    let wallLeading: CGFloat?     // X del muro a sinistra (nil = nessun muro)
    let wallTrailing: CGFloat?    // X del muro a destra

    /// Compressione massima (frazione della larghezza) e quanto la lente si gonfia in altezza.
    private static let maxSquash: CGFloat = 10
    private static let bulge: CGFloat = 1

    var animatableData: AnimatablePair<CGFloat, AnimatablePair<CGFloat, CGFloat>> {
        get { AnimatablePair(center, AnimatablePair(scaleX, scaleY)) }
        set {
            center = newValue.first
            scaleX = newValue.second.first
            scaleY = newValue.second.second
        }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let free = size.width * scaleX                // larghezza se nessun muro la tocca
        var left = center - free / 2
        var right = center + free / 2
        var squash: CGFloat = 0

        // di quanto sfonderebbe ciascun muro
        let hitL = wallLeading.map { max(0, $0 - left) } ?? 0
        let hitR = wallTrailing.map { max(0, right - $0) } ?? 0
        let hit = max(hitL, hitR)

        if hit > 0 {
            // compressione morbida: segue lo sfondamento all'inizio, poi satura
            let limit = Self.maxSquash * free
            let c = limit * tanh(hit / limit)
            squash = c / free
            if hitL >= hitR, let wall = wallLeading {
                left = wall
                right = wall + free - c
            } else if let wall = wallTrailing {
                right = wall
                left = wall - (free - c)
            }
        }

        let sy = scaleY * (1 + squash * Self.bulge)   // più si schiaccia, più si gonfia in verticale
        return ProjectionTransform(
            CGAffineTransform(a: (right - left) / size.width, b: 0, c: 0, d: sy,
                              tx: left, ty: size.height * (1 - sy) / 2))
    }
}
