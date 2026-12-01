//
//  GlassSegmented.swift
//  AmmoTrack
//
//  Created by  Riccardo on 11/28/26.
//


//
//  GlassSegmented.swift
//
//  Selettore a segmenti con la bolla di vetro vera (UISegmentedControl di sistema) e voci che si colorano
//  SOLO sotto la bolla: il verde compare e sparisce mentre la bolla passa, come nella barra delle pagine
//  e come in ProvenanceSelector (di cui è la versione generica: qualsiasi numero di voci, qualsiasi larghezza).
//
//  Le scritte vere del controllo restano (le legge VoiceOver) ma sono trasparenti: simboli e scritte visibili
//  li disegna `GlassSegmented` sopra al controllo, senza intercettare il tocco. Quelle verdi sono una copia
//  di quelle bianche, ritagliata da una capsula che segue la bolla.
//  Alone e ingrandimento della bolla sono le costanti `provenanceLens…` / `provenanceZoom…` di ProvenanceSelector.swift.
//

import SwiftUI
import UIKit

struct GlassSegmented<Value: Hashable>: View {
    private struct Item {
        let value: Value
        let title: String          // letto da VoiceOver; si vede solo se non c'è il simbolo
        let symbol: String?        // se c'è, si vede al posto della scritta
    }

    private let items: [Item]
    @Binding private var selection: Value
    private let height: CGFloat
    private let inset: CGFloat

    /// Colore delle voci sotto la bolla (lo stesso della barra delle pagine) e fuori dalla bolla.
    private let tint = Palette.militaryGreenLight
    private let baseColor = Color.white

    /// Posizione della bolla mentre la si trascina (0 = prima voce). nil = a riposo.
    @State private var dragPos: Double? = nil
    @State private var dragActive = false
    @State private var settleTicket = 0
    @State private var pressed = false                          // il dito è sulla bolla

    init(selection: Binding<Value>, items: [Value], title: (Value) -> String,
         symbol: ((Value) -> String?)? = nil, height: CGFloat = 32, inset: CGFloat = 3) {
        self._selection = selection
        self.items = items.map { Item(value: $0, title: title($0), symbol: symbol?($0)) }
        self.height = height
        self.inset = inset
    }

    private var selectedIndex: Int { items.firstIndex { $0.value == selection } ?? 0 }
    private var restPos: Double { Double(selectedIndex) }
    private var lensPos: Double { dragPos ?? restPos }

    var body: some View {
        GlassSegments(titles: items.map(\.title),
                      selectedIndex: selectedIndex,
                      height: height,
                      onSelect: { index in
                          if items.indices.contains(index) { selection = items[index].value }
                      },
                      onLens: lensMoved, onPress: lensPressed, onJump: lensJumped)
            .frame(height: height)
            .overlay { labels }
            .onChange(of: selection) { _, _ in
                if !dragActive { dragPos = nil }               // la scelta è arrivata: da qui si segue la voce scelta
            }
    }

    // MARK: Bolla trascinata

    private func lensMoved(_ pos: Double, _ finished: Bool) {
        if !finished {
            dragActive = true
            dragPos = pos                                      // senza animazione: segue il dito
            return
        }
        dragActive = false
        let target = pos.rounded()                             // la bolla si ferma sulla voce più vicina
        withAnimation(.spring(response: 0.35, dampingFraction: 0.72)) { dragPos = target }
        settleTicket += 1
        let ticket = settleTicket
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
            if settleTicket == ticket && !dragActive { dragPos = nil }
        }
    }

    private func lensPressed(_ down: Bool) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { pressed = down }
    }

    private func lensJumped(_ index: Int) {
        dragActive = true
        withAnimation(.spring(response: 0.35, dampingFraction: 0.72)) { dragPos = Double(index) }
    }

    /// Ingrandimento della voce `index` (solo nella copia sotto la bolla).
    private func zoom(_ index: Int) -> CGFloat {
        let coverage = max(0, 1 - abs(lensPos - Double(index)))
        let z = pressed ? provenanceZoomPressed : provenanceZoomAtRest
        return 1 + (z - 1) * CGFloat(coverage)
    }

    // MARK: Simboli e scritte (sopra al controllo)

    private func lensShape(segment: CGFloat, height: CGFloat) -> some View {
        Capsule()
            .frame(width: segment, height: height)
            .blur(radius: 2)
            .offset(x: inset + CGFloat(lensPos) * segment)
    }

    private var labels: some View {
        GeometryReader { geo in
            let segment = (geo.size.width - 2 * inset) / CGFloat(max(items.count, 1))
            ZStack {
                labelRow(colored: false)
                    .mask {
                        Rectangle()
                            .overlay(alignment: .leading) {
                                lensShape(segment: segment, height: geo.size.height).blendMode(.destinationOut)
                            }
                            .compositingGroup()
                    }
                labelRow(colored: true)
                    .mask(alignment: .leading) { lensShape(segment: segment, height: geo.size.height) }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .allowsHitTesting(false)          // il tocco arriva al controllo che sta sotto
        .accessibilityHidden(true)        // le legge il controllo
    }

    private func labelRow(colored: Bool) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                label(for: item)
                    .foregroundStyle(colored ? tint : baseColor)
                    .scaleEffect(colored ? zoom(index) : 1)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, inset)
    }

    @ViewBuilder
    private func label(for item: Item) -> some View {
        if let symbol = item.symbol {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .semibold))
        } else {
            Text(item.title)
                .font(.system(size: 13, weight: .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }
}

// MARK: - Il controllo di sistema

private struct GlassSegments: UIViewRepresentable {
    var titles: [String]
    var selectedIndex: Int
    var height: CGFloat
    var onSelect: (Int) -> Void
    /// (posizione della bolla, finito): posizione stimata dal dito, da 0 (prima voce) a count - 1.
    var onLens: (Double, Bool) -> Void
    var onPress: (Bool) -> Void
    var onJump: (Int) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(index: selectedIndex, onSelect: onSelect, onLens: onLens, onPress: onPress, onJump: onJump)
    }

    func makeUIView(context: Context) -> UISegmentedControl {
        let control = UISegmentedControl(items: titles)
        control.selectedSegmentIndex = selectedIndex
        control.selectedSegmentTintColor = UIColor(white: provenanceLensGray, alpha: provenanceLensOpacity)

        // Scritte trasparenti: le disegna GlassSegmented.
        for state in [UIControl.State.normal, .selected, .highlighted] {
            control.setTitleTextAttributes([.foregroundColor: UIColor.clear], for: state)
        }
        control.addTarget(context.coordinator, action: #selector(Coordinator.changed(_:)), for: .valueChanged)

        // Segue il dito senza disturbare il controllo (che continua a ricevere tutti i tocchi).
        let touch = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.touched(_:)))
        touch.minimumPressDuration = 0
        touch.allowableMovement = .greatestFiniteMagnitude
        touch.cancelsTouchesInView = false
        touch.delaysTouchesBegan = false
        touch.delaysTouchesEnded = false
        touch.delegate = context.coordinator
        control.addGestureRecognizer(touch)
        return control
    }

    func updateUIView(_ control: UISegmentedControl, context: Context) {
        let c = context.coordinator
        c.onSelect = onSelect
        c.onLens = onLens
        c.onPress = onPress
        c.onJump = onJump
        c.currentIndex = selectedIndex

        // Le voci possono cambiare (es. un calibro aggiunto o tolto).
        let current = (0..<control.numberOfSegments).map { control.titleForSegment(at: $0) ?? "" }
        if current != titles {
            control.removeAllSegments()
            for (i, t) in titles.enumerated() { control.insertSegment(withTitle: t, at: i, animated: false) }
            control.selectedSegmentIndex = selectedIndex
            c.lastIndex = selectedIndex
            return
        }
        // La scelta si passa al controllo SOLO se è cambiata da fuori: questa funzione gira a ogni movimento del dito,
        // e rimettere la scelta vecchia mentre trascini impedirebbe alla bolla di cambiare voce.
        if c.lastIndex != selectedIndex {
            c.lastIndex = selectedIndex
            if control.selectedSegmentIndex != selectedIndex {
                control.selectedSegmentIndex = selectedIndex
            }
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UISegmentedControl, context: Context) -> CGSize? {
        CGSize(width: proposal.width ?? 200, height: height)
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var onSelect: (Int) -> Void
        var onLens: (Double, Bool) -> Void
        var onPress: (Bool) -> Void
        var onJump: (Int) -> Void
        /// L'ultima scelta nota (arrivata dal controllo o da SwiftUI).
        var lastIndex: Int
        /// La voce scelta secondo SwiftUI.
        var currentIndex: Int

        private var armed = false          // il tocco è partito sulla bolla
        private var dragging = false       // il dito si è mosso davvero
        private var startX: CGFloat = 0
        private var startIndex = 0
        private var startPos: Double = 0
        private var lastPos: Double = 0
        private var origin = 0             // la voce scelta quando il dito si è appoggiato
        private var jumped = false         // il dito si è appoggiato su una voce NON scelta e la bolla è corsa lì
        var touching = false               // ← AGGIUNGI  (c'è un dito sul controllo)
        private var pending: Int? = nil    // ← AGGIUNGI  (scelta arrivata a dito ancora giù)
        // Nei Grafici il controllo sta dentro una ScrollView, che ritarda e si contende i tocchi: finché il dito è giù
        // ne fermo il trascinamento, così il controllo riceve il tocco subito, come i selettori fuori dalle ScrollView.
        private weak var lockedScroll: UIScrollView?
        private var scrollPanWasEnabled = true

        private func lockScroll(from view: UIView) {
            guard lockedScroll == nil else { return }
            var current = view.superview
            while let v = current {
                if let scroll = v as? UIScrollView {
                    lockedScroll = scroll
                    scrollPanWasEnabled = scroll.panGestureRecognizer.isEnabled
                    scroll.panGestureRecognizer.isEnabled = false
                    return
                }
                current = v.superview
            }
        }

        private func unlockScroll() {
            lockedScroll?.panGestureRecognizer.isEnabled = scrollPanWasEnabled
            lockedScroll = nil
        }

        deinit { unlockScroll() }

        init(index: Int,
             onSelect: @escaping (Int) -> Void,
             onLens: @escaping (Double, Bool) -> Void,
             onPress: @escaping (Bool) -> Void,
             onJump: @escaping (Int) -> Void) {
            self.lastIndex = index
            self.currentIndex = index
            self.onSelect = onSelect
            self.onLens = onLens
            self.onPress = onPress
            self.onJump = onJump
        }

        @objc func changed(_ sender: UISegmentedControl) {
            let index = sender.selectedSegmentIndex
            guard index >= 0 else { return }
            if touching { pending = index; return }
            lastIndex = index
            currentIndex = index
            onSelect(index)
        }

        /// Il dito si appoggia: sulla voce scelta (e si trascina) o su una voce non scelta (la bolla ci va subito).
        @objc func touched(_ g: UILongPressGestureRecognizer) {
            guard let control = g.view as? UISegmentedControl else { return }
            let count = max(control.numberOfSegments, 1)
            let inset: CGFloat = 3
            let width = (control.bounds.width - 2 * inset) / CGFloat(count)
            let x = g.location(in: control).x

            switch g.state {
            case .began:
                touching = true
                lockScroll(from: control)
                var index = control.selectedSegmentIndex
                origin = max(index, 0)
                jumped = false
                let hit = min(max(Int((x - inset) / width), 0), count - 1)
                if index >= 0 && hit != index && x >= inset && x <= control.bounds.width - inset {
                    index = hit
                    jumped = true
                    control.selectedSegmentIndex = hit
                    onJump(hit)
                }
                startX = x
                startIndex = max(index, 0)
                startPos = Double(startIndex)
                lastPos = startPos
                dragging = false
                armed = index >= 0
                    && x >= inset + CGFloat(index) * width
                    && x <= inset + CGFloat(index + 1) * width
                if armed { onPress(true) }
            case .changed:
                guard armed else { return }
                if !dragging && abs(x - startX) < 4 { return }      // un tocco fermo non è un trascinamento
                dragging = true
                lastPos = min(max(startPos + Double((x - startX) / width), 0), Double(count - 1))
                onLens(lastPos, false)
            case .ended:
                if dragging || jumped {
                    let target = Int(lastPos.rounded())
                    onLens(lastPos, true)
                    commit(target, in: control)
                } else if let p = pending {                  // ← AGGIUNGI
                    commit(p, in: control)                   // ← AGGIUNGI
                }
                pending = nil                                // ← AGGIUNGI
                if armed { onPress(false) }
                dragging = false
                jumped = false
                armed = false
                touching = false
                unlockScroll()
            case .cancelled, .failed:
                // La voce nuova non era stata confermata: la bolla torna dov'era.
                if jumped, currentIndex == origin {
                    control.selectedSegmentIndex = origin
                }
                if dragging || jumped { onLens(Double(origin), true) }
                if armed { onPress(false) }
                dragging = false
                jumped = false
                armed = false
                touching = false
                pending = nil
                unlockScroll()
            default:
                break
            }
        }

        /// Rete di sicurezza: alla fine di un trascinamento la scelta la confermiamo noi se il controllo non l'ha già fatto.
        private func commit(_ index: Int, in control: UISegmentedControl) {
            DispatchQueue.main.async { [weak self, weak control] in
                guard let self, let control else { return }
                guard index >= 0, index < control.numberOfSegments, self.currentIndex != index else { return }
                control.selectedSegmentIndex = index
                self.lastIndex = index
                self.currentIndex = index
                self.onSelect(index)
            }
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            true
        }
    }
}
