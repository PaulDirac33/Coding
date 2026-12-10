//
//  RootView.swift
//
//  Finestra principale: il selettore di pagina in alto (Inserimento · Dati · Armi), alto, con il simbolo sopra
//  e la scritta sotto come la barra delle pagine dell'iPhone, e le tre pagine, disposte in fila e fatte scorrere
//  come "pagine" (nella direzione della bolla di vetro).
//

import SwiftUI
import Combine

enum AppPage: String, CaseIterable, Identifiable {
    case entry
    case data
    case weapons

    var id: String { rawValue }

    var index: Int { AppPage.allCases.firstIndex(of: self) ?? 0 }

    var title: String {
        switch self {
        case .entry: return "Inserimento"
        case .data: return "Dati"
        case .weapons: return "Armi"
        }
    }

    /// Simboli SF Symbols: se vuoi cambiarli, è qui.
    var symbol: String {
        switch self {
        case .entry: return "square.and.pencil"
        case .data: return "chart.xyaxis.line"
        case .weapons: return "scope"
        }
    }
}

struct RootView: View {
    @EnvironmentObject var store: DataStore

    @State private var page: AppPage = .entry

    let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 0) {
            topBar
            banner
            pager
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppBackground())
        .preferredColorScheme(.dark)
        .overlay {
            if store.needsFolder {
                FolderSetupView()
            }
        }
        .onAppear { store.start() }
        .onReceive(tick) { _ in store.refresh() }
        .onAppear { store.start() }
        .onReceive(tick) { _ in store.refresh() }
        .pageShortcuts(page: $page)      // ← NUOVA RIGA
    }

    // MARK: Barra superiore

    /// Altezza del selettore di pagina: alto, con il simbolo sopra e la scritta sotto, come la barra delle pagine dell'iPhone.
    let pageBarHeight: CGFloat = 52
    /// Altezza delle icone nel selettore: i simboli di sistema e la Beretta sono alti uguale.
    let pageIconHeight: CGFloat = 18

    /// Selettore di pagina al centro (i pulsanti rosso/giallo/verde della finestra restano liberi a sinistra).
    /// Le voci sono bianche e diventano verdi solo sotto la bolla di vetro.
    var topBar: some View {
        HStack {
            Spacer()
            GlassSegmented(options: AppPage.allCases,
                           selection: $page,
                           segmentWidth: 128,
                           height: pageBarHeight) { p, selected in
                VStack(spacing: 2) {
                    pageIcon(p)
                        .frame(height: pageIconHeight)
                    Text(p.title)
                        .font(.system(size: 11, weight: selected ? .semibold : .medium))
                }
            }
            Spacer()
        }
        .padding(.top, 10)
        .padding(.bottom, 8)
        .frame(height: pageBarHeight + 18)
    }

    /// Icona della pagina nel selettore: la Beretta per Armi, il simbolo di sistema per le altre.
    @ViewBuilder
    func pageIcon(_ p: AppPage) -> some View {
        if p == .weapons {
            beretta
        } else {
            Image(systemName: p.symbol)
                .font(.system(size: pageIconHeight - 2, weight: .semibold))
        }
    }

    /// La Beretta già disegnata, come immagine "template": prende il colore del selettore
    /// (bianca fuori dalla bolla, verde sotto la bolla), come le icone di sistema.
    @ViewBuilder
    private var beretta: some View {
        let h = pageIconHeight
        if let bitmap = BerettaBitmap.image(height: h, tint: .white) {
            Image(decorative: bitmap, scale: 3)
                .renderingMode(.template)
                .resizable()
                .interpolation(.high)
                .frame(width: h * BerettaIcon.aspectRatio, height: h)
        } else {
            BerettaIcon(height: h)                  // ripiego: vettoriale
        }
    }

    /// Problemi di lettura/scrittura (rosso) o avvisi (arancione): visibili in tutte le pagine.
    @ViewBuilder
    var banner: some View {
        if let m = store.message {
            bannerText(m, color: Palette.danger)
        } else if let n = store.notice {
            bannerText(n, color: Palette.warning)
        }
    }

    func bannerText(_ text: String, color: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: "exclamationmark.triangle.fill")
            Text(text)
                .lineLimit(2)
            Spacer(minLength: 0)
        }
        .font(.caption)
        .foregroundStyle(color)
        .padding(.horizontal, 28)
        .padding(.bottom, 6)
    }

    // MARK: Pagine

    /// Le tre pagine stanno in fila e scorrono insieme: nessuna si perde cambiando pagina
    /// (quel che stai scrivendo resta lì). Solo quella visibile riceve i tasti.
    var pager: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            HStack(spacing: 0) {
                EntryView(isActive: page == .entry)
                    .frame(width: w, height: h)
                    .allowsHitTesting(page == .entry)
                DataView(isActive: page == .data)
                    .frame(width: w, height: h)
                    .allowsHitTesting(page == .data)
                WeaponsView()
                    .frame(width: w, height: h)
                    .allowsHitTesting(page == .weapons)
            }
            .offset(x: -CGFloat(page.index) * w)
            .animation(.spring(response: 0.48, dampingFraction: 0.90), value: page)
        }
        .clipShape(PagerClip())
    }
}
/// Ritaglio del pager: preciso ai lati (le pagine vicine non devono vedersi),
/// con un margine in alto e in basso perché le bolle di vetro dei selettori,
/// ingrandite al tocco, e le loro ombre non vengano tagliate.
struct PagerClip: Shape {
    var bleed: CGFloat = 16

    func path(in rect: CGRect) -> Path {
        Path(CGRect(x: rect.minX,
                    y: rect.minY - bleed,
                    width: rect.width,
                    height: rect.height + bleed * 2))
    }
}
