//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import FactoryKit
import Foundation
import JellyfinAPI

/// L'Accueil du fork : la media bar, puis les sections choisies par le compte, dans son
/// ordre (`HomeSection`, Réglages → Accueil).
///
/// | Section | Source |
/// |---|---|
/// | Continuer de regarder | reprise + épisode suivant + entrées du plugin |
/// | Ma liste | watchlist du plugin, mélangée |
/// | Mes médias | bibliothèques du serveur |
/// | Ajoutés récemment | toutes bibliothèques confondues |
///
/// Remplace le `DefaultContentGroupProvider` d'upstream. Le branchement tient en un
/// mot dans `MainTabView`.
///
/// Ce que l'Accueil upstream montrait et qu'on ne montre plus : « Next Up » en section
/// autonome (fusionnée dans Continuer de regarder), les N rails « Derniers ajouts dans
/// <bibliothèque> » (fusionnés dans Ajoutés récemment), « Lus récemment » et « En ce
/// moment » (TV en direct).
struct HomeContentGroupProvider: ContentGroupProvider {

    let displayTitle: String = L10n.home
    let id: String = "home-content-group-provider"

    @ContentGroupBuilder
    func makeGroups(environment: Empty) async throws -> [any ContentGroup] {

        // La media bar, fixe : carrousel à balayer sur iOS, sélecteur cinématique (le
        // fond suit le focus) sur tvOS. Même tirage aléatoire des deux côtés.
        #if os(iOS)
        MediaBarContentGroup()
        #else
        CinematicMediaBarContentGroup()
        #endif

        await sections()
    }

    /// Les sections activées, dans l'ordre du compte. Ma liste vide ou illisible → Mes
    /// médias à sa place (si elle n'est pas déjà là) : un compte neuf ne verrait sinon
    /// que la media bar.
    private func sections() async -> [any ContentGroup] {
        let enabled = HomeSectionSetting.current
            .filter { $0.isEnabled && $0.isAvailable }
            .map(\.section)

        let client = Container.shared.currentUserSession()?.enhancedFinClient
        let listed = enabled.contains(.watchlist) ? (try? await client?.watchlist().items) ?? [] : []

        var groups: [any ContentGroup] = []
        for section in enabled {
            switch section {
            case .continueWatching:
                groups.append(ContinueWatchingContentGroup())
            case .myMedia:
                groups.append(UserViewsContentGroup())
            case .recentlyAdded:
                groups.append(PosterGroup(
                    library: HomeRecentlyAddedLibrary(),
                    environment: .init(isHeaderButtonEnabled: false)
                ))
            case .watchlist:
                if listed.isNotEmpty {
                    groups.append(WatchlistContentGroup(items: listed))
                } else if !enabled.contains(.myMedia) {
                    groups.append(UserViewsContentGroup())
                }
            }
        }
        return groups
    }
}
