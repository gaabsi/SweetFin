//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Combine
import Foundation
import JellyfinAPI

@MainActor
@Stateful
final class ContentGroupViewModel<Provider: ContentGroupProvider>: ViewModel {

    @CasePathable
    enum Action {
        case refresh

        var transition: Transition {
            .to(.refreshing, then: .content)
                .whenBackground(.refreshing)
        }
    }

    enum BackgroundState {
        case refreshing
    }

    enum State {
        case content
        case error
        case initial
        case refreshing
    }

    @Published
    private(set) var groups: [any ContentGroup] = []

    private var candidateGroups: [any ContentGroup] = []
    private var lastRefreshDate = Date.distantPast
    private var lastRefreshSignalDate = Date.distantPast

    private var hasPendingRefreshSignals: Bool {
        lastRefreshSignalDate > lastRefreshDate
    }

    var provider: Provider

    init(provider: Provider) {
        self.provider = provider
        super.init()

        Publishers.Merge(
            Notifications[.itemUserDataDidChange].publisher.map { _ in () },
            Notifications[.itemMetadataDidChange].publisher.map { _ in () }
        )
        .sink { [weak self] _ in
            self?.lastRefreshSignalDate = Date.now
        }
        .store(in: &cancellables)

        // SweetFin : une lecture qui s'arrête, un item marqué vu ou masqué change ce qu'il
        // y a à reprendre (Continuer de regarder). Rafraîchi tout de suite, en
        // arrière-plan, sans repartir de zéro : le lecteur plein écran
        // ne fait pas « disparaître » la page, qui ne verrait donc jamais un signal en
        // attente à son retour. ⚠️ Ne recharge que les sections, pas `makeGroups` : le
        // bouton Lire d'une fiche de découverte a son propre abonnement
        // (`ExplorerItemProvider`).
        Notifications[.didChangeWatchState].publisher
            .sink { [weak self] in
                self?.background.refresh()
            }
            .store(in: &cancellables)

        // SweetFin : premier titre ajouté à une « Ma liste » vide. La rangée n'existait pas
        // (Mes médias à sa place) : il faut reconstruire les sections. Les autres cas, la
        // rangée s'en occupe (`HomeWatchlistViewModel`).
        Notifications[.didChangeWatchlist].publisher
            .sink { [weak self] change in
                guard let self, change.isInWatchlist, provider is HomeContentGroupProvider,
                      !candidateGroups.contains(where: { $0 is WatchlistContentGroup })
                else { return }
                refresh()
            }
            .store(in: &cancellables)

        // SweetFin : reconstruit les sections quand on change ce qu'elles affichent
        // (interrupteurs de l'Accueil, `HomeSettingsView`). Sans lui, un réglage ne
        // s'appliquait qu'au prochain « tirer pour rafraîchir ».
        Notifications[.didRequestGlobalRefresh].publisher
            .sink { [weak self] in
                self?.refresh()
            }
            .store(in: &cancellables)
    }

    func refreshIfNeeded(
        sinceLastDisappear interval: TimeInterval,
        staleThreshold: TimeInterval = 60
    ) {
        guard interval > staleThreshold || hasPendingRefreshSignals else { return }

        background.refresh()
    }

    func refreshIfPendingChanges() {
        guard hasPendingRefreshSignals else { return }

        refresh()
    }

    @Function(\Action.Cases.refresh)
    private func _refresh() async throws {
        if StateTask.isBackground {
            try await backgroundRefresh()
        } else {
            try await fullRefresh()
        }

        lastRefreshDate = Date.now
    }

    private func getViewModel(for group: some ContentGroup) -> any WithRefresh {
        group.viewModel
    }

    private func resolveGroups() {
        groups = candidateGroups
            .filter(\._shouldBeResolved)
    }

    private func refreshViewModels(
        for groups: [any ContentGroup],
        inBackground: Bool
    ) async throws {
        let viewModels = groups.map { getViewModel(for: $0) }
            .uniqued { ObjectIdentifier($0 as AnyObject) }

        try await withThrowingTaskGroup(of: Void.self) { group in
            for viewModel in viewModels {
                group.addTask {
                    if inBackground {
                        await viewModel.background.refresh()
                    } else {
                        await viewModel.refresh()
                    }
                }
            }

            try await group.waitForAll()
        }
    }

    private func backgroundRefresh() async throws {
        try await refreshViewModels(
            for: candidateGroups,
            inBackground: true
        )

        resolveGroups()
    }

    private func fullRefresh() async throws {
        // SweetFin : fin du premier chargement de l'Accueil, en succès comme en erreur
        // (l'écran de lancement attend ce signal).
        defer {
            if provider is HomeContentGroupProvider { LaunchSplash.shared.homeReady() }
        }

        self.groups = []
        self.candidateGroups = []

        let newGroups = try await provider.makeGroups(environment: provider.environment)

        try await refreshViewModels(
            for: newGroups,
            inBackground: false
        )

        candidateGroups = newGroups
        resolveGroups()
    }
}
