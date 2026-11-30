//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Defaults
import Foundation

/// SweetFin : une section de l'Accueil, sous la media bar (fixe). Chaque compte choisit
/// lesquelles et dans quel ordre (Réglages → Accueil, `HomeSettingsView`).
///
/// ⚠️ La page de réglages est générée depuis `allCases` : une section ajoutée ici y
/// apparaît seule, à la fin de l'ordre déjà enregistré (`HomeSectionSetting.current`).
enum HomeSection: String, CaseIterable, Displayable, Storable {

    // L'ordre des cas est l'ordre par défaut de l'Accueil.
    case continueWatching
    case watchlist
    case myMedia
    case recentlyAdded

    var displayTitle: String {
        switch self {
        case .continueWatching:
            HomeStrings.continueWatching
        case .watchlist:
            ExplorerStrings.watchlistSection
        case .myMedia:
            HomeStrings.myMedia
        case .recentlyAdded:
            HomeStrings.recentlyAdded
        }
    }

    /// Absente des réglages et de l'Accueil sans le plugin EnhancedFin.
    var needsEnhancedFin: Bool {
        self == .watchlist
    }

    /// Tant que le compte n'a rien réglé. Mes médias et Ajoutés récemment reprennent les
    /// interrupteurs de la 1.1.
    var isEnabledByDefault: Bool {
        switch self {
        case .continueWatching, .watchlist:
            true
        case .myMedia:
            Defaults[.Customization.Home.legacyShowLibraries]
        case .recentlyAdded:
            Defaults[.Customization.Home.legacyShowRecentlyAdded]
        }
    }
}

/// Une ligne du réglage : la section et son interrupteur. L'ordre est celui du tableau.
struct HomeSectionSetting: Hashable, Identifiable, Storable {

    let section: HomeSection
    var isEnabled: Bool

    var id: HomeSection { section }

    /// Le réglage du compte, complété des sections qu'il ne connaît pas encore (ajoutées
    /// à la fin, à leur valeur par défaut).
    static var current: [HomeSectionSetting] {
        let saved = Defaults[.Customization.Home.sections] ?? []
        let missing = HomeSection.allCases.filter { section in
            !saved.contains { $0.section == section }
        }
        return saved + missing.map { HomeSectionSetting(section: $0, isEnabled: $0.isEnabledByDefault) }
    }

    /// Ce que ce serveur peut afficher : sans le plugin, pas de Ma liste.
    var isAvailable: Bool {
        !section.needsEnhancedFin || EnhancedFinClient.isAvailable
    }
}
