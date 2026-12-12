//
//  ImportSheet.swift
//
//  Importa il CSV esportato dal foglio Numbers (File ▸ Esporta ▸ CSV): si sceglie il calibro del foglio e il file,
//  l'app mostra i movimenti che ricava e CONTROLLA riga per riga che rifacciano la colonna TOTALE del foglio.
//  Solo se ti torna, premi "Importa". Importare di nuovo lo stesso foglio sostituisce la precedente importazione
//  di quel calibro (non duplica); i movimenti inseriti a mano non vengono toccati.
//

import SwiftUI
import UniformTypeIdentifiers

struct ImportSheet: View {
    @EnvironmentObject var store: DataStore
    @Environment(\.dismiss) private var dismiss
    @State private var caliberOpen = false
    @State private var caliberID = ""
    @State private var choosing = false
    
    @State private var fileName = ""
    @State private var sheetText: String? = nil
    @State private var report: NumbersImportReport? = nil
    @State private var error: String? = nil

    private var manualCount: Int {
        guard let r = report else { return 0 }
        return store.movements.filter { $0.caliberID == r.caliberID && !$0.id.hasPrefix(r.idPrefix) }.count
    }

    private var existingImportCount: Int {
        guard let r = report else { return 0 }
        return store.movements.filter { $0.id.hasPrefix(r.idPrefix) }.count
    }

    private var caliberPicker: some View {
        Button {
            withAnimation(.smooth(duration: 0.25)) { caliberOpen.toggle() }
        } label: {
            HStack(spacing: 8) {
                Text(store.config.caliber(caliberID)?.name ?? "Calibro")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color.black.opacity(0.75))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Palette.militaryGreen)
            }
            .padding(.horizontal, 14)
            .frame(height: 32)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .glassEffect(Glass.regular.tint(Palette.desert).interactive(), in: Capsule())
        .anchorPreference(key: CaliberAnchorKey.self, value: .bounds) { $0 }
    }

    /// La bolla con i calibri: larga quanto il suo contenuto, di vetro, senza freccia.
    private var caliberBubble: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(store.config.calibers) { c in
                Button {
                    caliberID = c.id
                    closeCaliberList()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Palette.desert)
                            .opacity(c.id == caliberID ? 1 : 0)
                        Text(c.displayName)
                            .font(.system(size: 14, weight: c.id == caliberID ? .semibold : .medium))
                            .foregroundStyle(Color.white)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity, minHeight: 34, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(6)
        .fixedSize()
        .glassEffect(.regular, in: .rect(cornerRadius: 22))
    }

    private func closeCaliberList() {
        withAnimation(.smooth(duration: 0.25)) { caliberOpen = false }
    }

    /// Testo + calibro. Un testo nascosto, uguale a quello della pagina AmmoTrack, fa da misura:
    /// finché non scegli il file questa parte è alta come lì, e i due fogli hanno la stessa altezza.
    private var intro: some View {
        ZStack(alignment: .top) {
            Text(AmmoTrackImportSheet.introText)
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
                .hidden()

            VStack(spacing: 10) {
                Text("In Numbers: File ▸ Esporta ▸ CSV, un file per calibro. Scegli calibro e file: l'app controlla i saldi con la colonna TOTALE.")
                    .font(.callout)
                    .foregroundStyle(Palette.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                caliberPicker
                fileLabel
            }
        }
    }

    @ViewBuilder
    private var fileLabel: some View {
        if !fileName.isEmpty {
            Text(fileName)
                .font(.caption)
                .foregroundStyle(Palette.muted)
                .lineLimit(1)
                .truncationMode(.middle)
        }
    }

    private var canImport: Bool {
        guard let r = report else { return false }
        return r.fatalError == nil && !r.movements.isEmpty
    }

    var body: some View {
        VStack(spacing: 0) {
            Text("Importa dal foglio Numbers")
                .font(.headline)
                .padding(.top, 10)
                .padding(.bottom, 14)
                .reportHeight()

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    intro

                    if let r = report {
                        reportView(r)
                    }

                    ErrorLine(text: error)
                }
                .padding(.horizontal, 16)
                .reportHeight()
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollBounceBehavior(.basedOnSize)

            SheetButtonBar {
                SheetPill(fileName.isEmpty ? "Scegli file…" : "Cambia file…",
                          tint: Color.white, textColor: Palette.militaryGreen) { choosing = true }
                SheetPill("Annulla") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                SheetPill(importTitle,
                          tint: (report?.isConsistent ?? true) ? Palette.militaryGreen : Palette.warning) { runImport() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canImport)
            }
        }
        .overlayPreferenceValue(CaliberAnchorKey.self) { anchor in
            GeometryReader { proxy in
                if caliberOpen, let anchor {
                    let pill = proxy[anchor]
                    ZStack(alignment: .topLeading) {
                        Color.clear                                   // tocco fuori dalla bolla: la chiude
                            .contentShape(Rectangle())
                            .onTapGesture { closeCaliberList() }
                        caliberBubble
                            .alignmentGuide(.leading) { $0.width / 2 }    // centrata sulla pillola
                            .alignmentGuide(.top) { $0.height + 8 }       // si apre sopra, a 8 pt
                            .offset(x: pill.midX, y: pill.minY)
                            .transition(.scale(scale: 0.9, anchor: .bottom).combined(with: .opacity))
                    }
                }
            }
        }
        .onAppear {
            if caliberID.isEmpty { caliberID = store.config.calibers.first?.id ?? "" }
        }
        .onChange(of: caliberID) { reparse() }
        .fileImporter(isPresented: $choosing,
                      allowedContentTypes: [.commaSeparatedText, .plainText, .text]) { result in
            switch result {
            case .success(let url):
                load(url)
            case .failure(let failure):
                error = failure.localizedDescription
            }
        }
    }
    private var importTitle: String {
        guard let r = report, canImport else { return "Importa" }
        return r.isConsistent ? "Importa" : "Importa comunque"
    }

    // MARK: Risultato del controllo

    @ViewBuilder
    private func reportView(_ r: NumbersImportReport) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if let fatal = r.fatalError {
                ErrorLine(text: fatal)
            } else {
                verdict(r)
                summaryLines(r)
                preview(r)
                if existingImportCount > 0 {
                    note("C'è già un'importazione di questo calibro (\(existingImportCount) movimenti): verrà sostituita.")
                }
                if manualCount > 0 {
                    note("Nel registro ci sono già \(manualCount) movimenti di questo calibro inseriti a mano: restano e si sommano ai nuovi.")
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white.opacity(0.06)))
    }

    private func note(_ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: "info.circle")
            Text(text)
        }
        .font(.caption)
        .foregroundStyle(Palette.warning)
    }

    @ViewBuilder
    private func verdict(_ r: NumbersImportReport) -> some View {
        if r.issues.isEmpty {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.seal.fill")
                    .foregroundStyle(Color.green)
                Text("Controllo superato: tutte le \(r.rowsChecked) righe con TOTALE tornano con i movimenti.")
                    .font(.system(size: 13, weight: .semibold))
            }
        } else {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(Palette.warning)
                    Text("\(r.issues.count) differenze fra i movimenti e il foglio")
                        .font(.system(size: 13, weight: .semibold))
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(Array(r.issues.enumerated()), id: \.offset) { _, text in
                            Text("• \(text)")
                                .font(.caption)
                                .foregroundStyle(Palette.warning)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
                .frame(maxHeight: 90)
            }
        }
    }

    private func summaryLines(_ r: NumbersImportReport) -> some View {
        let b = r.finalBalance
        var lines: [String] = []
        lines.append("\(r.rowsRead) righe lette → \(r.movements.count) movimenti")
        if let a = r.firstDate, let z = r.lastDate {
            lines.append("dal \(dayText(a)) al \(dayText(z))")
        }
        var saldo = "Saldo finale: ricaricate \(numText(b.reloaded)) · comprate \(numText(b.bought)) · totale \(numText(b.total))"
        if let t = r.sheetFinalTotal {
            saldo += t == b.total ? " (uguale al TOTALE del foglio)" : " (il foglio dice \(numText(t)))"
        }
        return VStack(alignment: .leading, spacing: 2) {
            Text(lines.joined(separator: " · "))
            Text(saldo)
        }
        .font(.caption)
        .foregroundStyle(Palette.muted)
    }

    private func preview(_ r: NumbersImportReport) -> some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(r.movements) { m in
                    HStack(spacing: 10) {
                        Text(dayText(m.date))
                            .frame(width: 100, alignment: .leading)
                        Text(m.title)
                            .frame(width: 110, alignment: .leading)
                        Text(m.provenance.label.lowercased())
                            .foregroundStyle(m.provenance.color)
                        Spacer()
                        Text(m.delta > 0 ? "+\(numText(m.delta))" : numText(m.delta))
                            .fontWeight(.semibold)
                    }
                    .font(.system(size: 12).monospacedDigit())
                    .padding(.vertical, 3)
                }
            }
        }
        .frame(height: 170)
    }

    // MARK: Azioni

    private func load(_ url: URL) {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
                error = "Il file non è un testo leggibile."
                return
            }
            fileName = url.lastPathComponent
            sheetText = text
            error = nil
            reparse()
        } catch {
            self.error = error.localizedDescription
        }
    }

    /// Rifà l'analisi (anche quando cambi il calibro dopo aver scelto il file).
    private func reparse() {
        guard let text = sheetText, let caliber = store.config.caliber(caliberID) else { return }
        report = NumbersImport.parse(text: text, caliber: caliber)
    }

    private func runImport() {
        guard let r = report, canImport else { return }
        if let failure = store.importMovements(r.movements, replacingPrefix: r.idPrefix) {
            error = failure
        } else {
            dismiss()
        }
    }
}
/// Posizione della pillola del calibro, per mettere la bolla della scelta sopra di essa.
nonisolated struct CaliberAnchorKey: PreferenceKey {
    static var defaultValue: Anchor<CGRect>? { nil }
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = value ?? nextValue()
    }
}
