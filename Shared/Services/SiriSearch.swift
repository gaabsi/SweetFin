//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

#if os(tvOS)
import AppIntents
import SwiftUI

// SweetFin : recherche Siri sur Apple TV. Un appui court sur le bouton Siri, app ouverte,
// affiche la dictée d'Apple et passe le texte à cet intent au lieu de la recherche
// globale de l'Apple TV (tvOS 17.2+). ❌ Phrases « Cherche X dans SweetFin » (App
// Shortcuts) : sans effet sur Apple TV, donc aucune n'est déclarée.

/// Boîte aux lettres entre Siri et l'interface : l'intent y dépose le terme, l'onglet de
/// recherche le retire. Le terme attend tant que personne ne l'a lu, ce qui couvre aussi
/// le lancement à froid (intent exécuté avant que l'interface n'existe).
@MainActor
final class SiriSearch: ObservableObject {

    static let shared = SiriSearch()

    @Published
    private(set) var query: String?

    private init() {}

    /// Dépose un terme dicté (ignoré s'il est vide).
    ///
    /// Paramètres :
    /// - term (String) : texte dicté à Siri
    func post(_ term: String) {
        query = term.trimmingCharacters(in: .whitespacesAndNewlines).nilIfBlank
    }

    /// Retire le terme en attente, pour qu'il ne soit appliqué qu'une fois.
    ///
    /// Output :
    /// - query (String?) : le terme, ou nil s'il n'y en a pas
    func consume() -> String? {
        defer { query = nil }
        return query
    }
}

extension View {

    /// Applique un terme dicté à Siri dès qu'il arrive (ou s'il attend déjà), en le
    /// retirant de la boîte : un seul onglet l'applique, une seule fois.
    ///
    /// Paramètres :
    /// - apply ((String) -> Void) : pose le terme dans le champ de recherche de la vue
    func onSiriSearch(_ apply: @escaping (String) -> Void) -> some View {
        onReceive(SiriSearch.shared.$query) { query in
            guard query != nil else { return }
            // ⚠️ Retrait reporté : `@Published` prévient *avant* d'enregistrer la valeur.
            // Vidée ici, la boîte serait relue vide puis réécrite avec le terme.
            Task { @MainActor in
                guard let term = SiriSearch.shared.consume() else { return }
                apply(term)
            }
        }
    }
}

/// Intent système de recherche dans l'app : tvOS le reconnaît sans phrase ni réglage.
struct SearchInSweetFinIntent: ShowInAppSearchResultsIntent {

    static let title = LocalizedStringResource("Search in SweetFin", table: "SweetFin")

    static let searchScopes: [StringSearchScope] = [.general, .movies, .tv]

    @Parameter(title: LocalizedStringResource("Search", table: "SweetFin"))
    var criteria: StringSearchCriteria

    @MainActor
    func perform() async throws -> some IntentResult {
        SiriSearch.shared.post(criteria.term)
        return .result()
    }
}
#endif
