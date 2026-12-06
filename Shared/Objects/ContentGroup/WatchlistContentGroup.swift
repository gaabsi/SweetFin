//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import SwiftUI

/// SweetFin : « Ma liste » sur l'Accueil (`HomeSection.watchlist`), son seul emplacement.
///
/// Comme la Watchlist de l'app Apple TV : **toute la liste en une rangée**, mélangée,
/// affiches sans libellé. L'en-tête « Ma liste › » ouvre `WatchlistPage`, où le
/// sélecteur segmenté filtre par catégorie.
/// ❌ Filtre sur l'Accueil (segmenté dessous ou dans le titre, menu déroulant) : trop
/// chargé (2026-11-29).
///
/// La liste est chargée par `HomeContentGroupProvider`, qui met Mes médias à la place
/// si elle est vide : un seul appel décide de la rangée et la remplit.
struct WatchlistContentGroup: ContentGroup {

    let id: String = "home-watchlist"
    let viewModel: HomeWatchlistViewModel

    init(items: [EnhancedFinWatchlistItem]) {
        self.viewModel = .init(items: items)
    }

    var _shouldBeResolved: Bool {
        viewModel.items.isNotEmpty
    }

    func body(with viewModel: HomeWatchlistViewModel) -> some View {
        _Body(viewModel: viewModel)
    }

    /// Une vue à part pour observer le view model (rafraîchissement).
    private struct _Body: View {

        @Router
        private var router

        @ObservedObject
        var viewModel: HomeWatchlistViewModel

        var body: some View {
            ContentGroupSection {
                PosterHStack(
                    elements: viewModel.items,
                    displayType: .portrait,
                    size: .small
                ) { item, namespace in
                    router.openEnhancedFin(item, in: namespace)
                }
            } header: {
                ExplorerSectionHeader(title: ExplorerStrings.watchlistSection) {
                    router.route(to: .watchlist(viewModel: viewModel))
                }
            }
        }
    }
}

@MainActor
final class HomeWatchlistViewModel: ViewModel, WithRefresh {

    @Published
    private(set) var items: [EnhancedFinWatchlistItem]

    init(items: [EnhancedFinWatchlistItem]) {
        self.items = items
        super.init()

        // SweetFin : un retrait disparaît tout de suite ; un ajout relit la liste (le
        // serveur a déjà confirmé). Liste devenue vide : l'Accueil se reconstruit (Mes
        // médias reprend la place, voir `HomeContentGroupProvider`).
        Notifications[.didChangeWatchlist].publisher
            .sink { [weak self] change in
                guard let self else { return }
                if change.isInWatchlist {
                    refresh()
                } else {
                    withAnimation(Design.Motion.adaptive(Design.Motion.standard, reduceMotion: UIAccessibility.isReduceMotionEnabled)) {
                        self.items.removeAll { $0.mediaKey == change.mediaKey }
                    }
                    if self.items.isEmpty { Notifications[.didRequestGlobalRefresh].post() }
                }
            }
            .store(in: &cancellables)
    }

    func refresh() {
        Task { await refresh() }
    }

    /// Relit la liste (retour d'une fiche, « tirer pour rafraîchir »). Un échec garde
    /// la liste affichée.
    func refresh() async {
        guard let client = userSession?.enhancedFinClient,
              let fresh = try? await client.watchlist().items
        else { return }
        items = fresh
    }
}

/// Toute la watchlist en grille, avec le sélecteur segmenté pour la filtrer. Partage le modèle
/// de la rangée de l'Accueil et le relit à chaque réapparition (retour d'une fiche où un titre
/// a été retiré). ❌ Copie figée de la liste : le titre retiré restait affiché.
struct WatchlistPage: View {

    @ObservedObject
    var viewModel: HomeWatchlistViewModel

    @State
    private var filter: WatchlistFilter = .all

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                ExplorerFilterPicker(title: ExplorerStrings.watchlistSection, selection: $filter)

                ExplorerPosterGrid(items: viewModel.items.filter(filter.accepts))
            }
            .padding(.vertical)
        }
        .onAppear { viewModel.refresh() }
        .navigationTitle(ExplorerStrings.watchlistSection)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }
}

extension NavigationRoute {

    /// La watchlist complète (« Ma liste › » de l'Accueil).
    ///
    /// Le modèle de la rangée : la page s'ouvre sur la liste déjà chargée (pas d'écran vide le
    /// temps d'une requête) et suit ses mises à jour.
    @MainActor
    static func watchlist(viewModel: HomeWatchlistViewModel) -> NavigationRoute {
        NavigationRoute(id: "watchlist") {
            WatchlistPage(viewModel: viewModel)
        }
    }
}
