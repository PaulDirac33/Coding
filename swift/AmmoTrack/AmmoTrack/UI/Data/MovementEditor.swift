//
//  MovementEditor.swift
//
//  Foglio per creare o modificare un movimento (data, ora facoltativa, tipo, provenienza, calibro,
//  quantità, arma, nota) e per eliminarlo. Prima di ogni modifica o cancellazione il registro
//  viene copiato in Backup/.
//  Stesso disegno del foglio dell'iPhone: righe in un blocco chiaro, tasti di vetro che si fondono al tocco.
//

import SwiftUI

struct MovementEditor: View {
    @EnvironmentObject var store: DataStore

    let onClose: () -> Void
    private func dismiss() { onClose() }

    let original: Movement?

    @State private var kind: MovementKind
    @State private var provenance: Provenance
    @State private var caliberID: String
    @State private var day: Date
    @State private var hasTime: Bool
    @State private var time: Date
    @State private var quantityText: String
    @State private var weaponID: String
    @State private var note: String
    @State private var error: String? = nil
    @State private var confirmDelete = false

    init(original: Movement?, onClose: @escaping () -> Void) {
        self.original = original
        self.onClose = onClose
        let m = original
        _kind = State(initialValue: m?.kind ?? .shot)
        _provenance = State(initialValue: m?.provenance ?? .reloaded)
        _caliberID = State(initialValue: m?.caliberID ?? "")
        _day = State(initialValue: Cal.startOfDay(m?.date ?? Date()))
        _hasTime = State(initialValue: m?.hasTime ?? false)
        _time = State(initialValue: m?.date ?? Date())
        _quantityText = State(initialValue: m.map { String($0.quantity) } ?? "")
        _weaponID = State(initialValue: m?.weaponID ?? "")
        _note = State(initialValue: m?.note ?? "")
    }

    private var allowsReload: Bool {
        store.config.caliber(caliberID)?.allowsReload ?? true
    }

    private var weaponsForCaliber: [Weapon] {
        store.config.weapons.filter { $0.caliberID == caliberID && (!$0.isArchived || $0.id == weaponID) }
    }

    var body: some View {
        VStack(spacing: 0) {
            Text(original == nil ? "Nuovo movimento" : "Modifica movimento")
                .font(.headline)
                .padding(.top, 22)
                .padding(.bottom, 14)

            fields
                .padding(.horizontal, 16)

            if error != nil {
                ErrorLine(text: error)
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
            }

            SheetButtonBar {
                if original != nil {
                    SheetPill("Elimina", tint: Color.white, textColor: Palette.militaryGreen) {
                        confirmDelete = true
                    }
                }
                SheetPill("Annulla") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                SheetPill("Salva", tint: Palette.militaryGreen) { save() }
                    .keyboardShortcut(.defaultAction)
            }
            .padding(.top, 6)
        }
        .frame(width: 460)
        .onAppear {
            if caliberID.isEmpty { caliberID = store.config.calibers.first?.id ?? "" }
        }
        .onChange(of: caliberID) {
            if !allowsReload { provenance = .bought }
            if !weaponID.isEmpty, !weaponsForCaliber.contains(where: { $0.id == weaponID }) { weaponID = "" }
        }
        .confirmationDialog("Eliminare questo movimento?",
                            isPresented: $confirmDelete,
                            titleVisibility: .visible) {
            Button("Elimina", role: .destructive) { remove() }
            Button("Annulla", role: .cancel) {}
        } message: {
            Text("Resta una copia di sicurezza del registro in Backup/.")
        }
    }

    // MARK: Campi

    private var fields: some View {
        VStack(spacing: 0) {
            Group {
                fieldRow {
                    LabeledContent("Tipo") {
                        Picker("Tipo", selection: $kind) {
                            ForEach(MovementKind.allCases) { k in
                                Text(k.label).tag(k)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                    }
                }
                separator
                fieldRow {
                    LabeledContent("Calibro") {
                        Picker("Calibro", selection: $caliberID) {
                            if caliberID.isEmpty { Text("—").tag("") }
                            ForEach(store.config.calibers) { c in
                                Text(c.name).tag(c.id)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                    }
                }
                if allowsReload {
                    separator
                    fieldRow {
                        LabeledContent("Provenienza") {
                            Picker("Provenienza", selection: $provenance) {
                                ForEach(Provenance.allCases) { p in
                                    Text(p.label).tag(p)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                        }
                    }
                }
            }
            Group {
                separator
                fieldRow { DatePicker("Data", selection: $day, displayedComponents: .date) }
                separator
                fieldRow { Toggle("Specifica l'ora", isOn: $hasTime).toggleStyle(.switch) }
                if hasTime {
                    separator
                    fieldRow { DatePicker("Ora", selection: $time, displayedComponents: .hourAndMinute) }
                }
            }
            Group {
                separator
                fieldRow {
                    LabeledContent(kind == .adjustment ? "Quantità (+ o −)" : "Quantità") {
                        TextField("0", text: $quantityText)
                            .textFieldStyle(.plain)
                            .multilineTextAlignment(.trailing)
                    }
                }
                if kind == .shot {
                    separator
                    fieldRow {
                        LabeledContent("Arma") {
                            Picker("Arma", selection: $weaponID) {
                                Text("Nessuna").tag("")
                                ForEach(weaponsForCaliber) { w in
                                    Text(w.name).tag(w.id)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                        }
                    }
                }
                separator
                fieldRow { TextField("Nota", text: $note).textFieldStyle(.plain) }
            }
        }
        .background(Color.white.opacity(0.07), in: .rect(cornerRadius: 20))
    }

    private func fieldRow<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .padding(.horizontal, 16)
            .frame(minHeight: 46)
    }

    private var separator: some View {
        Rectangle()
            .fill(Palette.line)
            .frame(height: 1)
            .padding(.leading, 16)
    }

    // MARK: Azioni

    private func save() {
        guard !caliberID.isEmpty else {
            error = "Scegli un calibro."
            return
        }
        guard let q = NumberParsing.int(quantityText) else {
            error = "Scrivi la quantità come numero intero."
            return
        }
        if kind == .adjustment {
            guard q != 0 else {
                error = "Una rettifica non può essere zero."
                return
            }
        } else {
            guard q > 0 else {
                error = "La quantità deve essere maggiore di zero."
                return
            }
        }

        let dayStart = Cal.cal.startOfDay(for: day)
        let date: Date
        if hasTime {
            let c = Cal.cal.dateComponents([.hour, .minute], from: time)
            date = Cal.at(dayStart, hour: c.hour ?? 0, minute: c.minute ?? 0, second: 0)
        } else {
            date = Cal.stamp(day: dayStart, kind: kind)
        }

        let m = Movement(id: original?.id ?? UUID().uuidString,
                         date: date,
                         hasTime: hasTime,
                         kind: kind,
                         provenance: allowsReload ? provenance : .bought,
                         caliberID: caliberID,
                         quantity: q,
                         weaponID: (kind == .shot && !weaponID.isEmpty) ? weaponID : nil,
                         note: note.trimmingCharacters(in: .whitespaces))

        let failure: String?
        if original == nil {
            failure = store.add(m)
        } else {
            failure = store.update(m)
        }
        if let failure {
            error = failure
        } else {
            dismiss()
        }
    }

    private func remove() {
        guard let id = original?.id else { return }
        if let failure = store.delete(ids: [id]) {
            error = failure
        } else {
            dismiss()
        }
    }
}
