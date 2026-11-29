//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Foundation

/// Libellés propres à la fiche média, hors de `L10n` comme tous ceux du fork (voir `ExplorerStrings`).
enum ItemStrings {

    /// Remplace `L10n.castAndCrew`, traduit « Distribution des rôles & équipe
    /// technique » : trop long pour un titre de rail.
    static let cast = String(localized: "Cast", table: "SweetFin")

    // Bloc « infos » (`ItemFactsContentGroup`).
    static let facts = String(localized: "Info", table: "SweetFin")
    static let releaseDate = String(localized: "Release Date", table: "SweetFin")
    static let firstAired = String(localized: "First Aired", table: "SweetFin")
    static let directedBy = String(localized: "Directed By", table: "SweetFin")
    static let createdBy = String(localized: "Created By", table: "SweetFin")
    static let ratings = String(localized: "Ratings", table: "SweetFin")

    /// Bouton Lire d'une fiche dont le serveur n'a rien à lire (`PlayButton`).
    static let unavailable = String(localized: "Unavailable", table: "SweetFin")

    // Saisons et épisodes (`SeasonsContentGroup`).
    static let markAsWatched = String(localized: "Mark as Watched", table: "SweetFin")
    static let validate = String(localized: "Confirm", table: "SweetFin")

    static func upcoming(_ date: String) -> String {
        String(localized: "Upcoming · \(date)", table: "SweetFin")
    }

    /// TMDB écrit les rôles de doublage « Elma (voice) », en anglais même en français.
    static let voiceRole = String(localized: "(voice)", table: "SweetFin")

    /// Rôle avec « (voice) » traduit.
    ///
    /// Parametres :
    /// - role (String) : le rôle tel que TMDB le donne
    ///
    /// Output :
    /// - (String) : le rôle, « (voice) » remplacé par sa traduction
    static func localizedRole(_ role: String) -> String {
        role.replacingOccurrences(of: "(voice)", with: voiceRole, options: .caseInsensitive)
    }

    /// Pastille d'une saison en cours de diffusion.
    static let airing = String(localized: "Airing", table: "SweetFin")

    /// Lu par VoiceOver sur une carte de saison (la barre ne dit rien).
    static func watchedCount(_ watched: Int, of total: Int) -> String {
        String(localized: "\(watched)/\(total) watched", table: "SweetFin")
    }
}
