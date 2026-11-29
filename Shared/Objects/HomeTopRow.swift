//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Defaults
import Foundation

/// SweetFin : ce que montre la rangée sous la media bar de l'Accueil, au choix de chaque
/// compte (Réglages → Avancé).
enum HomeTopRow: String, CaseIterable, Displayable, Storable {

    /// Les bibliothèques du serveur.
    case myMedia
    /// Une tuile par catégorie de la watchlist. Watchlist vide → Mes médias, sinon un
    /// nouveau compte ne verrait que la media bar.
    case watchlist
    case hidden

    var displayTitle: String {
        switch self {
        case .myMedia:
            HomeStrings.myMedia
        case .watchlist:
            HomeStrings.myList
        case .hidden:
            HomeStrings.hidden
        }
    }

    /// Le choix du compte ; à défaut l'ancien interrupteur « Mes médias » (activé → Mes
    /// médias, désactivé → masquée) ; à défaut Ma liste, ou Mes médias sans le plugin
    /// (pas de watchlist).
    static var current: HomeTopRow {
        if let choice = Defaults[.Customization.Home.topRow] {
            return choice
        }
        let legacy = Defaults.Keys.Customization.Home.legacyShowLibraries
        if let showLibraries = legacy.suite.object(forKey: legacy.name) as? Bool {
            return showLibraries ? .myMedia : .hidden
        }
        return Defaults[.enhancedFinAvailable] == true ? .watchlist : .myMedia
    }
}
