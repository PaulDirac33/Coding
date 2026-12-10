//
//  AppearanceSettings.swift
//
//  Aspetto della finestra: tipo di sfondo (mimetica come nell'app iOS) e, se vuoi, finestra traslucida
//  con sfocatura del desktop.
//

import SwiftUI
#if os(macOS)
import AppKit
#endif

enum BackgroundStyle {
    case camouflage     // mimetica scura (come sull'iOS): il vetro ci rifrange dentro
    case black          // nero pieno
    case halos          // lo sfondo della versione 8: sfumatura nero → grigio con tre aloni chiari
}

/// Sfondo dell'app: `.camouflage`, `.black` oppure `.halos` (quello vecchio).
let appBackgroundStyle: BackgroundStyle = .camouflage

/// true  = finestra traslucida: dietro la app si vede il desktop, sfocato (lo sfondo sopra prende l'opacità `backgroundTint`).
/// false = sfondo pieno (come sull'iOS). Con la mimetica è la scelta più fedele all'iPhone.
let translucentWindow = false

/// Quanto è "pieno" lo sfondo sopra la sfocatura (0 = quasi trasparente, 1 = opaco). Conta solo con `translucentWindow = true`.
let backgroundTint: Double = 0.66

#if os(macOS)
/// Tipo di sfocatura dietro la finestra. Alternative: .underWindowBackground, .fullScreenUI, .sidebar, .popover
let windowMaterial: NSVisualEffectView.Material = .hudWindow
#endif
