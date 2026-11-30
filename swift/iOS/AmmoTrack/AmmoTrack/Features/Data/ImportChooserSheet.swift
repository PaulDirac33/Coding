//
//  ImportChooserSheet.swift
//  AmmoTrack
//
//  Created by  Riccardo on 11/19/26.
//


//
//  ImportChooserSheet.swift
//
//  Il tasto "Importa CSV" apre questo foglio: due schede, una per tipo di file, ognuna con una mini anteprima
//  del formato. Scegliendone una, il foglio passa alla schermata di importazione (con "Indietro").
//

import SwiftUI

struct ImportChooserSheet: View {
    @Environment(\.dismiss) private var dismiss
    
    enum Mode {
        case numbers
        case ammotrack
    }
    
    @State private var mode: Mode? = nil
    @State private var sheetHeight: CGFloat = 520
    @State private var chooserHeight: CGFloat = 0

    /// Stessa curva per lo scorrimento delle pagine e per l'altezza del foglio.
    private let pageAnimation = Animation.smooth(duration: 0.45)

    var body: some View {
        ZStack(alignment: .top) {
            switch mode {
            case nil:
                chooser
                    .onPreferenceChange(SheetHeightKey.self) { pageHeight($0, for: nil) }
                    .transition(.move(edge: .leading).combined(with: .opacity))
            case .numbers?:
                withBack(ImportSheet())
                    .onPreferenceChange(SheetHeightKey.self) { pageHeight($0, for: .numbers) }
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            case .ammotrack?:
                withBack(AmmoTrackImportSheet())
                    .onPreferenceChange(SheetHeightKey.self) { pageHeight($0, for: .ammotrack) }
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .ignoresSafeArea(.container, edges: .bottom)
        .presentationDetents([.height(sheetHeight)])
    }

    /// Cambia pagina: le voci nuove scorrono dentro e il foglio cambia altezza con la stessa animazione.
    private func go(_ new: Mode?) {
        withAnimation(pageAnimation) {
            mode = new
            if new == nil, chooserHeight > 0 { sheetHeight = chooserHeight }
        }
    }

    /// Ogni pagina comunica la propria altezza; solo quella visibile comanda il foglio.
    private func pageHeight(_ h: CGFloat, for page: Mode?) {
        guard h > 0 else { return }
        let firstMeasure = (page == nil && chooserHeight == 0)
        if page == nil { chooserHeight = h }
        guard page == mode else { return }
        if firstMeasure {
            sheetHeight = h                                  // apertura del foglio: nessuna animazione extra
        } else {
            withAnimation(pageAnimation) { sheetHeight = h }
        }
    }
    
    // MARK: Scelta
    
    private var chooser: some View {
        VStack(spacing: 0) {
            Text("Importa movimenti")
                .font(.headline)
                .padding(.top, 22)
                .padding(.bottom, 14)
                .reportHeight()
            
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Che tipo di file CSV vuoi importare?")
                        .font(.callout)
                        .foregroundStyle(Palette.muted)
                    
                    ImportOptionCard(
                        title: "Importa da Excel/Numbers",
                        detail: "Il foglio con le colonne RICARICATE, COMPRATE, AGGIUNTE, SPARATE e TOTALE. Un file per calibro: l'app controlla i saldi riga per riga.",
                        headers: ["Denunciate:\n600", "RICARICATE", "COMPRATE", "AGGIUNTE\n(RICARICATE)",
                                  "AGGIUNTE\n(COMPRATE)", "SPARATE\n(RICARICATE)", "SPARATE\n(COMPRATE)", "TOTALE"],
                        rows: [["1 Apr 76", "0", "0", "", "200", "", "", "200"],
                               ["24 Jan 84", "0", "200", "", "", "", "100", "100"],
                               ["9 Jan 07", "0", "100", "100", "", "", "", "200"]]
                    ) { go(.numbers) }
                    
                    ImportOptionCard(
                        title: "Importa CSV di AmmoTrack",
                        detail: "Il file generato dall'esportazione di AmmoTrack (pagina Dati ▸ Esporta), con ora, arma e matricola. Le armi non ancora registrate vengono create; i movimenti già presenti non si duplicano.",
                        headers: ["data", "ora", "calibro", "tipo", "provenienza", "variazione", "arma", "matricola", "…"],
                        rows: [["1976-04-01", "", "9×21", "Ricarica", "ricaricate", "200", "", "", "…"],
                               ["2007-01-09", "09:41:00", "9×21", "Sparo", "ricaricate", "-50", "Beretta 92", "0123", "…"]]
                    ) { go(.ammotrack) }
                    
                }
                .padding(.horizontal, 16)
                .reportHeight()
            }
            .scrollBounceBehavior(.basedOnSize)
            
            GlassEffectContainer(spacing: 12) {
                Button { dismiss() } label: {
                    Text("Annulla")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 10)
                        .frame(minWidth: 64, minHeight: 30)
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .glassEffect(Glass.regular.interactive(), in: Capsule())
                .keyboardShortcut(.cancelAction)
            }
            .focusEffectDisabled()
            .frame(maxWidth: .infinity)               // il pulsante resta centrato
            .padding(.top, 8)
            .padding(.bottom, 20)
            .reportHeight()
        }
    }
    
    /// La schermata scelta, con "Indietro" sopra.
    private func withBack<V: View>(_ inner: V) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                go(nil)
            } label: {
                Label("Indietro", systemImage: "chevron.left")
            }
            .buttonStyle(.plain)
            .font(.callout)
            .foregroundStyle(Palette.muted)
            .padding(.leading, 22)
            .padding(.top, 16)
            .reportHeight()
            inner
        }
    }
    
    // MARK: - Scheda con anteprima
    
    private struct ImportOptionCard: View {
        let title: String
        let detail: String
        let headers: [String]
        let rows: [[String]]
        let action: () -> Void
        
        var body: some View {
            Button(action: action) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(title)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Color.white)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Palette.muted)
                    }
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(Palette.muted)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    FormatPreview(headers: headers, rows: rows)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.white.opacity(0.06)))
                .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)
        }
    }
    
    /// Piccola tabella di esempio: le intestazioni in grigio, poche righe.
    private struct FormatPreview: View {
        let headers: [String]
        let rows: [[String]]
        
        var body: some View {
            ScrollView(.horizontal, showsIndicators: false) {
                Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 3) {
                    GridRow {
                        ForEach(headers.indices, id: \.self) { i in
                            Text(headers[i])
                                .foregroundStyle(Palette.muted)
                        }
                    }
                    ForEach(rows.indices, id: \.self) { r in
                        GridRow {
                            ForEach(rows[r].indices, id: \.self) { c in
                                Text(rows[r][c])
                                    .foregroundStyle(Color.white.opacity(0.85))
                            }
                        }
                    }
                }
                .font(.system(size: 9, weight: .medium, design: .monospaced))
                .fixedSize()
                .padding(10)
            }
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.black.opacity(0.25)))
        }
    }
}
