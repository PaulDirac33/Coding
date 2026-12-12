//
//  WeaponsView.swift
//
//  Pagina "Armi": una scheda di vetro per arma con la foto (anteprima), il nome, la matricola, il calibro
//  e quanto ha sparato. Un clic in un punto qualsiasi della scheda apre la modifica (foto compresa);
//  si può anche trascinare un file immagine sulla scheda per cambiare la foto.
//  Le armi archiviate escono dal selettore dell'Inserimento ma conservano lo storico.
//

import SwiftUI
import UniformTypeIdentifiers

/// Legge un file immagine scelto dall'utente e lo restituisce come JPEG ridimensionato.
nonisolated enum ImagePicking {
    static func jpeg(from url: URL) -> Data? {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { return nil }
        return ImageTools.jpegData(from: data, maxPixel: 1200)
    }
    /// Come `jpeg`, ma PNG: serve ai loghi, per non perdere lo sfondo trasparente.
    static func png(from url: URL) -> Data? {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { return nil }
        return ImageTools.pngData(from: data, maxPixel: 512)
    }
}

struct WeaponEditorTarget: Identifiable {
    let id = UUID()
    let weapon: Weapon?
}

struct WeaponsView: View {
    @EnvironmentObject var store: DataStore

    @State private var editing: WeaponEditorTarget? = nil
    @State private var showArchived = false
    @State private var actionError: String? = nil
    @State private var caliberFilter: CaliberFilter = .all

    private let columns = [GridItem(.adaptive(minimum: 300, maximum: 400), spacing: 18)]

    private var activeWeapons: [Weapon] {
        store.config.weapons.filter { !$0.isArchived }
    }
    /// Armi in uso: solo quelle del calibro scelto se il filtro è attivo.
    private var inUseCount: Int {
        guard let cid = effectiveFilter.caliberID else { return activeWeapons.count }
        return activeWeapons.filter { $0.caliberID == cid }.count
    }

    private var archivedWeapons: [Weapon] {
        store.config.weapons.filter { $0.isArchived }
    }

    private var visibleWeapons: [Weapon] {
        let list = showArchived ? activeWeapons + archivedWeapons : activeWeapons
        guard let cid = effectiveFilter.caliberID else { return list }
        return list.filter { $0.caliberID == cid }
    }

    // MARK: Filtro per calibro (come nella pagina Dati)

    private var caliberOptions: [CaliberFilter] {
        [CaliberFilter.all] + store.config.calibers.map { CaliberFilter.caliber($0.id) }
    }

    /// Se il calibro filtrato non esiste più, vale «Tutte».
    private var effectiveFilter: CaliberFilter {
        if case .caliber(let id) = caliberFilter, store.config.caliber(id) == nil { return .all }
        return caliberFilter
    }

    private func filterTitle(_ f: CaliberFilter) -> String {
        switch f {
        case .all: return "Tutte"
        case .caliber(let id): return store.config.caliberName(id)
        }
    }

    /// Tutte · 9×21 · 22 LR …  (iPad: 92 pt a voce, a sinistra, come nella pagina Dati; iPhone: tutta la larghezza)
    private var caliberSelector: some View {
        GlassSegmented(selection: $caliberFilter,
                       items: caliberOptions,
                       title: { filterTitle($0) })
            .frame(maxWidth: CGFloat(caliberOptions.count) * 92)
            .frame(maxWidth: .infinity, alignment: .center)
    }

    /// Colpi, uscite e ultimo utilizzo per arma (su tutto il registro).
    private var totals: [String: WeaponTotal] {
        var map: [String: WeaponTotal] = [:]
        let all = Stats.byWeapon(movements: store.movements, config: store.config,
                                 caliberID: nil, since: nil, includeEmpty: true)
        for t in all {
            if let id = t.weaponID { map[id] = t }
        }
        return map
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
                .zIndex(10)
            ErrorLine(text: actionError)
            if store.config.weapons.isEmpty {
                emptyState
            } else {
                grid
                caliberSelector
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .sheet(item: $editing) { target in
            WeaponEditor(original: target.weapon, onClose: { editing = nil })
                .id(target.id)
        }
    }
    // MARK: Foglio di modifica

    private func openEditor(_ weapon: Weapon?) {
        editing = WeaponEditorTarget(weapon: weapon)
    }

    // MARK: Intestazione

    private var titleText: some View {
        Text("Armi")
            .font(.title2.weight(.semibold))
    }

    private var countText: some View {
        HStack(spacing: 6) {
            if let cid = effectiveFilter.caliberID {
                Text(store.config.caliberLongName(cid))
                    .fontWeight(.semibold)
                    .lineLimit(1)
                    .contentTransition(.opacity)
                    .transition(.opacity)
            }
            Text("\(inUseCount) in uso")
                .lineLimit(1)
                .fixedSize()
                .contentTransition(.opacity)
        }
        .font(.callout)
        .foregroundStyle(Palette.muted)
        .animation(.easeInOut(duration: 0.3), value: effectiveFilter.caliberID)
        .animation(.easeInOut(duration: 0.3), value: inUseCount)
    }

    private var archivedToggle: some View {
        Toggle("Mostra archiviate (\(archivedWeapons.count))", isOn: $showArchived)
            .toggleStyle(.switch)
            .controlSize(.small)
            .font(.caption)
            .foregroundStyle(Palette.muted)
    }

    /// «+»: verde militare (quello della mimetica, più chiaro dello sfondo), col segno chiaro: si vede.
    private var newWeaponButton: some View {
        Button {
            openEditor(nil)
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(Color.white)
                .frame(width: 30, height: 26)
        }
        .glassProminentButton()
        .buttonBorderShape(.capsule)
        .accessibilityLabel("Nuova arma")
    }

    /// Tutto su una riga (iPad).
    private var wideHeader: some View {
        HStack(spacing: 14) {
            titleText
            countText
            Spacer()
            if !archivedWeapons.isEmpty {
                archivedToggle
                    .fixedSize()
            }
            newWeaponButton
        }
        .frame(height: 40)
    }

    private var header: some View {
        ViewThatFits(in: .horizontal) {
            wideHeader
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 14) {
                    titleText
                    countText
                    Spacer()
                    newWeaponButton
                }
                if !archivedWeapons.isEmpty {
                    archivedToggle
                }
            }
        }
    }

    /// Altezza della sfumatura ai bordi alto e basso (come lo spazio fra intestazione e schede).
    private let edgeFade: CGFloat = 16

    private var grid: some View {
        let stats = totals
        return ScrollView {
            LazyVGrid(columns: columns, spacing: 18) {
                ForEach(visibleWeapons) { w in
                    WeaponCard(weapon: w,
                               totals: stats[w.id],
                               onEdit: { _ in openEditor(w) },
                               onError: { actionError = $0 })
                }
            }
            // A riposo la prima e l'ultima scheda stanno fuori dalla sfumatura.
            .padding(.top, edgeFade)
            .padding(.bottom, edgeFade + 8)
        }
        .scrollIndicators(.hidden)
        .mask { edgeFadeMask }
        // L'area che scorre si allarga di edgeFade sopra e sotto, così a riposo il layout non cambia.
        .padding(.top, -edgeFade)
        .padding(.bottom, -edgeFade)
    }

    /// Opaca al centro, trasparente ai due bordi.
    private var edgeFadeMask: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [Color.clear, Color.black], startPoint: .top, endPoint: .bottom)
                .frame(height: edgeFade)
            Rectangle().fill(Color.black)
            LinearGradient(colors: [Color.black, Color.clear], startPoint: .top, endPoint: .bottom)
                .frame(height: edgeFade)
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("Nessuna arma", systemImage: "scope")
        } description: {
            Text("Aggiungi le tue armi con il calibro, la matricola e una foto.\nPotrai sceglierle dal tasto dell'arma nella pagina Inserimento.")
        } actions: {
            Button("Aggiungi un'arma") {
                openEditor(nil)
            }
            .glassProminentButton()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
// MARK: - Scheda

struct WeaponCard: View {
    @EnvironmentObject var store: DataStore

    let weapon: Weapon
    let totals: WeaponTotal?
    let onEdit: (CGRect) -> Void
    let onError: (String?) -> Void

    @State private var dropTargeted = false
    @State private var cardFrame: CGRect = .zero

    private var shots: Int { totals?.shots ?? 0 }
    private var sessions: Int { totals?.sessions ?? 0 }

    private var statsText: String {
        if shots == 0 { return "Mai usata" }
        return "\(numText(shots)) colpi · \(sessions) \(sessions == 1 ? "uscita" : "uscite")"
    }

    /// Seconda riga delle statistiche: "Archiviata" (se lo è) e l'ultimo uso.
    private var detailText: String {
        var parts: [String] = []
        if weapon.isArchived { parts.append("Archiviata") }
        if let d = totals?.lastDate { parts.append("Ultimo uso: \(dayText(d))") }
        return parts.joined(separator: " · ")
    }
    /// Calibro: solo la capsula, senza scritta.
    @ViewBuilder
    private var caliberCapsule: some View {
        if !weapon.caliberID.isEmpty {
            CardCapsule(text: store.config.caliberName(weapon.caliberID),
                        tint: Palette.militaryGreen, textColor: Color.white)
        }
    }

    /// Qualifica: solo la capsula, senza scritta (se non è indicata non compare).
    @ViewBuilder
    private var qualificationCapsule: some View {
        if let q = weapon.qualification {
            CardCapsule(text: q.label, tint: Color(white: 0.25), textColor: Color.white)
        }
    }

    /// Matricola: solo la capsula, senza scritta (se non è indicata non compare).
    @ViewBuilder
    private var serialPair: some View {
        if !weapon.serial.isEmpty {
            CardCapsule(text: weapon.serial, tint: Color.white,
                        textColor: Palette.militaryGreen, monospaced: true)
        }
    }

    /// Distanza fra la scheda info e quella della foto: quasi a contatto.
    private let pairGap: CGFloat = 0
    /// Sotto questa distanza il vetro delle due schede si fonde (stesso meccanismo dei tasti dei fogli).
    /// Più alto = fusione più marcata; sotto `pairGap` le due schede tornano separate.
    private let mergeSpacing: CGFloat = 50

    var body: some View {
        VStack(spacing: pairGap) {
            pictureLayout
                .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .onTapGesture { onEdit(cardFrame) }
            infoLayout
                .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .onTapGesture { onEdit(cardFrame) }
        }
        .background { glassLayer }
        .opacity(weapon.isArchived ? 0.6 : 1)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Apre la modifica dell'arma")
        .accessibilityAction { onEdit(cardFrame) }
        .dropDestination(for: URL.self) { urls, _ in
            guard let url = urls.first(where: { $0.isFileURL }) else { return false }
            attach(url)
            return true
        } isTargeted: { targeted in
            dropTargeted = targeted
        }
    }

    // MARK: Le due schede (contenuto) e il loro vetro fuso

    /// Il solo vetro delle due schede, dietro al contenuto. Stanno nello stesso contenitore
    /// (uno per arma), quindi si fondono fra loro ma non con le schede delle altre armi.
    /// Il contenuto delle capsule resta fuori dal contenitore, così le capsule non si fondono nella scheda.
    private var glassLayer: some View {
        GlassEffectContainer(spacing: mergeSpacing) {
            VStack(spacing: pairGap) {
                // Stessa misura della scheda foto (16:10 + bordo 14 pt).
                Color.clear
                    .aspectRatio(16.0 / 10.0, contentMode: .fit)
                    .padding(14)
                    .liquidGlass(cornerRadius: 22)
                // Stessa misura della scheda info, ma invisibile: serve solo a dare la forma al vetro.
                infoLayout
                    .hidden()
                    .liquidGlass(cornerRadius: 22)
            }
        }
    }

    /// Scheda di sopra: nome, capsule, riga e colpi/uscite, tutto centrato (senza vetro, lo dà `glassLayer`).
    /// Larga quanto il suo contenuto e centrata sopra la foto; se il contenuto è troppo largo per la foto
    /// (nome o matricola lunghi) occupa tutta la larghezza, con le capsule su più righe come prima.
    private var infoLayout: some View {
        ViewThatFits(in: .horizontal) {
            infoContent(compact: true)
                .fixedSize(horizontal: true, vertical: false)
            infoContent(compact: false)
                .frame(maxWidth: .infinity)
        }
        .padding(14)
    }

    /// Scheda di sotto: solo la foto, con il bordo di 14 pt su tutti i lati (senza vetro, lo dà `glassLayer`).
    private var pictureLayout: some View {
        picture
            .padding(14)
    }

    private func infoContent(compact: Bool) -> some View {
        VStack(spacing: 12) {
            Text(weapon.name.isEmpty ? "Senza nome" : weapon.name)
                .font(.system(size: 17, weight: .semibold))
                .lineLimit(1)
            if compact {
                HStack(spacing: 8) {
                    caliberCapsule
                    qualificationCapsule
                    serialPair
                }
            } else {
                capsuleRows
            }

            Rectangle()
                .fill(Palette.line)
                .frame(height: 1)

            VStack(spacing: 2) {
                Text(statsText)
                    .font(.system(size: 14, weight: .semibold))
                Text(detailText.isEmpty ? " " : detailText)
                    .font(.caption)
                    .foregroundStyle(Palette.muted)
            }
            .multilineTextAlignment(.center)
        }
    }

    /// Capsule su più righe, per quando non stanno tutte su una (le stesse opzioni di prima).
    private var capsuleRows: some View {
        ViewThatFits(in: .horizontal) {
            // Tutto su una riga: calibro, qualifica e matricola.
            HStack(spacing: 8) {
                caliberCapsule
                qualificationCapsule
                serialPair
            }
            .frame(maxWidth: .infinity, alignment: .center)
            // Riga troppo corta (matricola lunga): matricola sotto, centrata.
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    caliberCapsule
                    Spacer(minLength: 8)
                    qualificationCapsule
                }
                serialPair
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            // Scheda strettissima: una voce per riga, centrate.
            VStack(spacing: 8) {
                caliberCapsule
                qualificationCapsule
                serialPair
            }
            .frame(maxWidth: .infinity, alignment: .center)
        }
    }
    /// La foto, in proporzione 16:10. Il clic è della scheda intera; si può trascinare un file sulla scheda.
    private var picture: some View {
        Color.clear
            .aspectRatio(16.0 / 10.0, contentMode: .fit)
            .overlay {
                WeaponImage(weapon: weapon, maxPixel: 900)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Palette.avg, lineWidth: 2)
                    .opacity(dropTargeted ? 1 : 0)
            }
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .animation(.easeOut(duration: 0.15), value: dropTargeted)
    }

    private func attach(_ url: URL) {
        guard let jpeg = ImagePicking.jpeg(from: url) else {
            onError("Non riesco a leggere quell'immagine.")
            return
        }
        onError(store.saveWeapon(weapon, newImage: jpeg, removeImage: false))
    }
}

/// Capsula di vetro della scheda arma (calibro, qualifica, matricola): lo stesso vetro dei tasti dei fogli,
/// ma senza `interactive`, perché il tocco è della scheda intera.
struct CardCapsule: View {
    let text: String
    let tint: Color?
    let textColor: Color
    var monospaced: Bool = false

    var body: some View {
        let base = Font.system(size: 13, weight: .semibold)
        Text(text)
            .font(monospaced ? base.monospacedDigit() : base)
            .foregroundStyle(textColor)
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, 12)
            .frame(minHeight: 26)
            .glassEffect(tint.map { Glass.regular.tint($0) } ?? Glass.regular, in: Capsule())
    }
}
