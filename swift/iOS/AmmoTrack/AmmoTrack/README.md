# AmmoTrack

Registro delle cartucce per **iPhone e iPad** (iOS / iPadOS 26, Liquid Glass). Sostituisce il foglio Numbers:
si registrano sparate e aggiunte (ricaricate o comprate) con pochi tocchi, e l'app ricalcola da sola i saldi
per calibro, li confronta con le cartucce denunciate e disegna i grafici.

Versione 0.10.6 · solo iOS / iPadOS · solo framework di sistema (SwiftUI, Swift Charts, UIKit, ImageIO):
nessuna dipendenza esterna, nessuna connessione di rete, nessun account.

## In breve

- **Inserimento veloce**: una casella, la tastiera numerica, due tasti (↑ sparate, ↓ aggiunte).
- **Registro e grafici** con filtri per calibro, periodo, arma e tipo di movimento.
- **Saldi sempre ricalcolati** dai movimenti: correggere o inserire una riga vecchia aggiorna tutto.
- **Armi** con foto, logo, matricola e colpi sparati.
- **Dati tuoi**: due file leggibili (`movimenti.csv` e `armi.json`) in una cartella che scegli tu
  (di norma iCloud Drive ▸ Documenti ▸ ARMI), con copie di sicurezza automatiche.
- **Importazione** dal foglio Numbers (con controllo riga per riga) e dai CSV esportati dall'app.

## Le quattro pagine

La barra delle pagine è in basso (la `TabView` di sistema, Liquid Glass): **Inserimento · Dati · Armi · Impostazioni**.

### Inserimento

- **Casella dell'importo** al centro, con cifre grandi e cursore lampeggiante. La tastiera numerica compare **solo toccando
  la casella** e si chiude toccando fuori: non si apre mai da sola. Al massimo 6 cifre, senza zeri iniziali.
  Dietro la casella c'è un campo di testo UIKit invisibile (`DigitsInput.swift`), senza la barra di sistema sopra la tastiera;
  le cifre arrivano anche dalla tastiera fisica dell'iPad.
- **Due tasti tondi**: ↑ registra «sparate», ↓ registra «aggiunte».
- **Ricaricate / Comprate**: selettore con la bolla di vetro (`ProvenanceSelector.swift`); simbolo e scritta si colorano
  (oro / rosso) solo sotto la bolla. Per i calibri che non si ricaricano (il .22 LR) al selettore subentra la scritta
  «non si ricarica» e la provenienza è sempre «comprate».
- **Tasto dell'arma**: si allunga e diventa un banner con le armi, raggruppate per calibro. Il calibro è quello dell'arma.
  La scelta è una bolla di vetro che si trascina in verticale, con una vibrazione leggera a ogni voce. La voce **«Senza arma»**
  serve per le entrate (acquisti e ricariche non hanno un'arma) e per lo storico importato. Le armi si aggiungono dalla pagina Armi.
- **Data**: toccando la data si apre un calendario con i tasti **Oggi** e **Fine**.
  - *Oggi*: il movimento prende data e ora di adesso.
  - *Giorno passato*: dal tasto Oggi esce il tasto **Orario**, che permette di scegliere l'ora esatta con una ruota.
    Senza orario, il movimento riceve un'ora convenzionale che serve solo a ordinare i movimenti dello stesso giorno
    (00:00 saldo iniziale, 09:00 entrate, 12:00 rettifiche, 18:00 spari). Tornando a «Oggi» il tasto Orario si ritira.
- **Annulla / Ripeti**: due tasti tondi ai lati del selettore. Annullano e ripetono le ultime modifiche, da qualunque pagina:
  movimenti inseriti, modificati, eliminati o importati, ma anche armi e impostazioni. Le pile si azzerano cambiando cartella.
- **Ultimo movimento** e **saldi**: per ogni calibro ricaricate, comprate e totale, con la barra del limite denunciato;
  con più calibri c'è anche la riga del totale generale.
- **Regole**:
  - uno sparo che porterebbe sotto zero un saldo viene **rifiutato** (la casella trema e lampeggia di rosso), anche se
    la data è passata e lo sparo farebbe finire in negativo un movimento successivo;
  - con un'arma scelta non si aggiungono cartucce: va scelto «Senza arma»;
  - se un'aggiunta supera il limite di un calibro o il limite complessivo compare un avviso (non blocca).

### Dati

Il registro e i grafici, con i controlli **in basso**, sopra la barra delle pagine. Dall'alto verso il basso:

1. **Filtro armi** e **contatore `#N`**, centrati (solo nel Registro). Il filtro propone: *Filtro non attivo*, *Solo spari*,
   *Solo ricariche*, *Solo acquisti* e le singole armi (anche quelle archiviate). Il contatore mostra quante righe si vedono
   e, toccato, apre il menù: **Nuovo movimento**, **Importa da CSV**, **Esporta in CSV**. Sono menù di sistema.
2. **Registro / Grafici** e, accanto, il **filtro per calibro**.
3. **Periodo**: 3 mesi · 6 mesi · 1 anno · Tutto.

I tre selettori sono `GlassSegmented`: bolla di vetro vera (`UISegmentedControl`), con simbolo o scritta verdi solo sotto la
bolla e bianchi altrove. Su iPad stanno tutti e tre su una sola riga.

Calibro e periodo valgono per Registro e Grafici; il filtro armi / tipo vale solo per il Registro. L'esportazione CSV segue
i filtri attivi.

**Registro**: una riga per movimento, con le colonne *Data · Calibro · Tipo · Qtà · Arma · Ricaric. · Compr. · Totale · Nota*.
I tre saldi sono quelli del calibro **dopo** quel movimento, come nel foglio Numbers. Le righe in cui l'uscita porta un saldo
sotto zero sono in rosso (di solito manca un movimento). Un tocco seleziona, **doppio tocco** apre la modifica, e col tocco
prolungato compare il menù *Modifica… / Elimina…*. Quando un filtro riduce le righe, quelle escluse si richiudono sfumando
invece di sparire di colpo. Su iPhone la tabella è più larga dello schermo e scorre di lato.

**Modifica di un movimento**: data, ora facoltativa, tipo, provenienza, calibro, quantità, arma e nota, più il tasto per
eliminarlo. L'editor non blocca i saldi negativi: la riga diventa rossa. Prima di ogni modifica o cancellazione il registro
viene copiato in `Backup/`.

**Grafici**, per calibro e periodo scelti:

- riquadri riassuntivi: colpi sparati, uscite, ultima uscita, autonomia (stimata in mesi dal ritmo degli spari);
- giacenza nel tempo, con la linea del limite denunciato;
- colpi sparati per mese (con la media) e cartucce aggiunte per mese;
- colpi per arma;
- distribuzione dei colpi per uscita (una «uscita» è un giorno con almeno uno sparo; la dimensione delle classi si sceglie).

Toccando un grafico compaiono i valori.

### Armi

Una scheda di vetro per arma con foto, nome, matricola, calibro e colpi sparati. Un tocco sulla scheda apre la modifica;
si può anche trascinare un file immagine sulla scheda per cambiare la foto. Il tasto «+» crea un'arma nuova.
L'interruttore *Mostra archiviate* include le armi archiviate.

**Modifica di un'arma**: nome, calibro, qualifica (sportiva, comune, da caccia), matricola, note, foto (JPEG, lato maggiore
fino a 1200 px) e logo della casa (PNG con trasparenza, fino a 512 px). Il calibro è incorporato nell'arma e non si cambia
se ci sono già movimenti: per un kit di conversione si crea un'arma separata. Un'arma con movimenti non si elimina:
si **archivia**; sparisce dai selettori ma conserva lo storico.

### Impostazioni

- **Cartella dei dati**: dove stanno i file, con *Cambia cartella…*.
- **Cartucce denunciate (limiti)** per calibro e totale. Sono promemoria personali: l'app avvisa quando una giacenza si
  avvicina al limite o lo supera, ma non sostituiscono gli obblighi di legge.
- **Calibri**: aggiunta, interruttore *Ricaricabile* per ciascuno (il .22 LR non lo è) ed eliminazione, possibile solo se
  nessun movimento né arma usa quel calibro.
- **Importazione** da CSV.
- **Sicurezza dei dati**: riepilogo di scrittura atomica e backup.

Al primo avvio, finché non c'è una cartella dei dati, compare a tutto schermo la scelta della cartella.

## Come si calcolano i saldi

I saldi **non si salvano mai**: si ricalcolano dal registro a ogni lettura (`Core/Ledger.swift`).

- Ogni movimento ha un tipo: **saldo iniziale**, **aggiunta** (entrata), **sparo** (uscita) o **rettifica** (correzione
  con segno). La quantità è sempre positiva, tranne nelle rettifiche; il verso lo decide il tipo.
- Si tengono tre numeri per calibro: ricaricate, comprate e totale.
- I movimenti si ordinano per data e ora; a parità di istante vengono prima il saldo iniziale, poi le entrate, le rettifiche
  e le uscite.
- Le settimane partono da lunedì (`Core/DateHelpers.swift`).

## I dati su disco

Una cartella scelta una volta dall'app File (di norma iCloud Drive ▸ Documenti ▸ ARMI):

```
ARMI/
  movimenti.csv     il registro: una riga per movimento
  armi.json         calibri, limiti, armi e matricole
  Immagini/         foto e loghi delle armi
  Backup/           copie di sicurezza datate
```

L'app ricorda la cartella con un *security-scoped bookmark*: funziona con l'ID Apple gratuito, senza capability.
Se la cartella viene spostata o l'app reinstallata l'accesso si perde e va scelta di nuovo (Impostazioni ▸ Cambia cartella).

### movimenti.csv

Le colonne si leggono **per nome** (l'ordine non conta e se ne possono aggiungere altre senza rompere niente):

```
id,data,ora,tipo,provenienza,calibro,quantita,arma,arma_nome,nota
```

| Colonna | Contenuto |
|---|---|
| `data` | `AAAA-MM-GG` |
| `ora` | `HH:MM:SS`; vuota per i movimenti di cui si conosce solo il giorno |
| `tipo` | `iniziale` · `aggiunta` · `sparo` · `rettifica` |
| `provenienza` | `ricaricate` · `comprate` |
| `calibro` | id del calibro (es. `9x21`, `22lr`) |
| `quantita` | numero intero |
| `arma` | id dell'arma (vuoto se senza arma) |
| `arma_nome` | solo informativa, per leggere il file in Numbers |

### armi.json

```json
{
  "version": 1,
  "totalLimit": 1000,
  "calibers": [
    { "id": "9x21", "name": "9×21", "limit": 600, "allowsReload": true,  "fullName": "9 × 21 mm IMI" },
    { "id": "22lr", "name": "22 LR", "limit": 400, "allowsReload": false, "fullName": ".22 Long Rifle" }
  ],
  "weapons": [
    { "id": "…", "name": "Pistola A", "caliberID": "9x21", "qualification": "sportiva",
      "serial": "", "notes": "", "isArchived": false }
  ]
}
```

Al primo avvio, se `armi.json` non esiste, si parte da 9×21 (600) e .22 LR (400), totale 1000. I calibri che compaiono nel CSV
ma non in `armi.json` vengono registrati da soli, senza limite.

### Sicurezza dei dati

- **Scrittura atomica**: il nuovo contenuto va in un file temporaneo e sostituisce l'originale in un solo passaggio;
  non resta mai un file a metà.
- **Copie di sicurezza** in `Backup/`: prima di ogni modifica, cancellazione o importazione, e una volta al giorno prima del
  primo inserimento. Si tengono le ultime 60 copie di `movimenti.csv` e le ultime 30 di `armi.json`.
- **File illeggibili**: se un file non si riesce a leggere, l'app **non lo sovrascrive mai** e mostra l'errore in rosso.
- **Rilettura continua**: ogni scrittura rilegge prima il file da disco, applica la modifica e lo riscrive (così non si perdono
  righe aggiunte altrove); inoltre l'app controlla i file ogni secondo, quindi le modifiche fatte da fuori (iCloud, Numbers,
  terminale) compaiono subito.
- **iCloud**: un file non ancora scaricato non viene considerato assente né ricreato: l'app avvia il download e aspetta.

## Importare ed esportare

**Esporta in CSV** (Dati ▸ `#N` ▸ Esporta) scrive le righe filtrate, con i saldi dopo ogni movimento:

```
data, ora, calibro, tipo, provenienza, variazione, arma, matricola,
saldo_ricaricate, saldo_comprate, saldo_totale, nota
```

**Importa da CSV** (Dati ▸ `#N` ▸ Importa, oppure Impostazioni ▸ Importazione) apre un foglio con due schede:

- **Importa da Excel/Numbers**: il CSV del foglio con le colonne RICARICATE, COMPRATE, AGGIUNTE, SPARATE e TOTALE, un file per
  calibro. Dal foglio si prendono solo le date e i movimenti; le colonne dei saldi servono al **controllo**: l'app rifà la catena
  dai movimenti e la confronta riga per riga con il foglio, segnalando ogni numero che non torna. Il saldo di partenza diventa un
  movimento «saldo iniziale». Importare di nuovo lo stesso foglio **sostituisce** l'importazione precedente di quel calibro
  senza duplicare; i movimenti inseriti a mano non si toccano. Le date si leggono in vari formati (`18 December 2022`,
  `21 Nov 2025`, `1 Mar 26`, `15/03/2026`, ISO).
- **Importa CSV di AmmoTrack**: il file generato dall'esportazione. I calibri e le armi non ancora presenti vengono creati e i
  movimenti identici a quelli già nel registro non si duplicano. Per Annulla sono due passi: prima i movimenti, poi le armi.

## Struttura del codice

```
App/        AmmoTrackApp, RootView (barra delle pagine in basso, avvisi di lettura/scrittura, scelta cartella)
Core/       logica pura (solo Foundation): modelli, registro e saldi, CSV, importazioni, statistiche, annulla/ripeti
Storage/    DataStore (lo stato dell'app), ArchiveFiles (file e backup), FolderAccess (la cartella scelta)
Design/     stile del vetro, sfondo con mimetica, icone disegnate a codice, selettori, palette, layout
Features/   Entry · Data · Weapons · Settings
```

| Cartella | File principali |
|---|---|
| `Core` | `Models` (movimento, calibro, arma, configurazione) · `Ledger` (registro e saldi) · `MovementCSV` · `CSV` · `NumbersImport` · `AmmoTrackImportReport` · `Statistics` · `UndoSupport` · `DateHelpers` · `ImageTools` |
| `Storage` | `DataStore` (legge e scrive i file, espone movimenti, registro e configurazione, gestisce Annulla/Ripeti) · `ArchiveFiles` · `FolderAccess` |
| `Design` | `GlassStyle` (modificatori del vetro) · `GlassSegmented` (selettore generico) · `AppBackground` e `CamoBackground` · `BerettaIcon` e `CartridgeIcon` (vettoriali) · `IconCache` · `Layout` · `Palette` · `UIExtensions` · `AppearanceSettings` |
| `Features/Entry` | `EntryView` e `EntryView+Input` · `DigitsInput` (tastiera) · `ProvenanceSelector` · `WeaponPicker` (banner armi) · `BalanceCard` |
| `Features/Data` | `DataView` · `RegistryView` · `ChartsView` e `ChartCards` · `MovementEditor` · `ImportChooserSheet`, `ImportSheet`, `AmmoTrackImportSheet` · `CSVDocument` |
| `Features/Weapons` | `WeaponsView` · `WeaponEditor` |
| `Features/Settings` | `SettingsView` · `FolderSetupView` |

## Da regolare

- **`Design/AppearanceSettings.swift`**
  - `appBackgroundStyle`: `.camouflage` (mimetica scura) o `.black`.
  - `weaponPickerUsesOverlay`: `true` apre il banner armi con una finestra UIKit animata da Core Animation (fluida);
    `false` torna al popover di sistema, come ripiego.
- **`Design/Palette.swift`**: `militaryGreen` (tasti principali, più chiaro della mimetica) e `militaryGreenLight`
  (tinta generale: barra delle pagine, interruttori, voci sotto la bolla dei selettori); oro e rosso per ricaricate e comprate.
- **`Features/Entry/ProvenanceSelector.swift`**: `provenanceLensGray`, `provenanceLensOpacity`, `provenanceZoomPressed`,
  `provenanceZoomAtRest` regolano alone e ingrandimento della bolla, anche per `GlassSegmented`.
- **`Design/CamoBackground.swift`**: colori e dimensioni delle chiazze (`CamoPainter.layers`).
- **`Design/CartridgeIcon.swift`**: quote e scelte di disegno delle cartucce (`CartridgeSpec`).
- **`Features/Data/RegistryView.swift`**: larghezze delle colonne del registro (`Col`).

## Compilare con Xcode

Nello zip ci sono solo i sorgenti, senza il file di progetto.

1. Crea un progetto *iOS ▸ App* (SwiftUI) chiamato `AmmoTrack`, e togli i file di esempio (`ContentView` e l'app generata).
2. Trascina nel progetto le cartelle `App`, `Core`, `Design`, `Features` e `Storage` (*Copy items if needed*,
   *Create groups*, target dell'app spuntato). Per aggiornare una versione vecchia, elimina prima i gruppi con lo stesso
   nome (*Move to Trash*).
3. Impostazioni: solo iPhone e iPad, **iOS 26.0**, iPhone in verticale. Nessuna capability da aggiungere
   (niente iCloud container: la cartella si sceglie dall'app File).
4. Per giudicare la fluidità usa **Release** (*Product ▸ Scheme ▸ Edit Scheme ▸ Run ▸ Build Configuration ▸ Release*):
   in Debug SwiftUI è molto più lento.

## Note per chi legge il codice

- I tipi del `Core` sono marcati `nonisolated`, così funzionano con qualunque impostazione di *Default Actor Isolation*
  (Xcode 26 usa `MainActor` per i nuovi progetti).
- Le parti che passano da UIKit sono: la tastiera dell'Inserimento (`DigitsInput`), i selettori con la bolla
  (`GlassSegmented`, `ProvenanceSelector`, che avvolgono `UISegmentedControl`) e la presentazione del banner armi
  (`PickerPresenter` in `WeaponPicker.swift`).
- Il banner armi è animato con Core Animation e non con la trasformazione del vetro in SwiftUI
  (`GlassEffectContainer` + `glassEffectID`), che scattava anche in Release. La spiegazione è nell'intestazione di
  `WeaponPicker.swift`.
- Le icone pesanti (Beretta e cartucce) si disegnano una volta sola e poi si mostrano come immagini (`IconCache.swift`).

## Privacy

Le matricole sono dati sensibili. L'app non usa la rete né servizi di terze parti: i dati restano nella cartella scelta
(locale o iCloud privato). **Tieni quella cartella fuori dal repository Git.**
