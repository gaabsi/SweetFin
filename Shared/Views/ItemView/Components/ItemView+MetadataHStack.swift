//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import JellyfinAPI
import SwiftUI

extension ItemView {

    struct MetadataHStack: View {

        let item: BaseItemDto
        /// État de la série selon le plugin, nul pour un film ou sans plugin.
        let seriesStatus: EnhancedFinSeriesStatus?

        /// « En cours » ou « Terminé », rien si l'état est inconnu.
        private var seriesStatusLabel: String? {
            switch seriesStatus {
            case .airing: ItemStrings.airing
            case .ended: L10n.ended
            case .other, nil: nil
            }
        }

        var body: some View {
            // SweetFin (review 1.2, 2026-11-27) : seulement ce que le bloc « infos » de la fiche
            // n'a pas. ❌ Genre et note ici : en double avec le bloc, et la note en deux formats
            // (« ★ 8,1 » ici, « ★ 81 % » dans Notes, étoile grise contre cyan).
            // Grands textes : la durée part la première plutôt qu'un mot coupé en deux.
            ViewThatFits(in: .horizontal) {
                line(showsRuntime: true)
                line(showsRuntime: false)
            }
            .lineLimit(1)
            .font(.caption)
            .fontWeight(.semibold)
            .foregroundStyle(.secondary)
            // VoiceOver : une seule phrase au lieu d'un arrêt par élément.
            .accessibilityElement(children: .combine)
        }

        /// La ligne « année · état · durée · SxEy ».
        ///
        /// Parametres :
        /// - showsRuntime (Bool) : afficher la durée ; jamais pour une série, où Jellyfin
        ///   donne la durée moyenne d'un épisode, trompeuse à côté de l'année
        private func line(showsRuntime: Bool) -> some View {
            DotHStack {
                if let premiereYear = item.premiereDateYear {
                    Text(premiereYear)
                }

                if let seriesStatusLabel {
                    Text(seriesStatusLabel)
                }

                if showsRuntime, item.type != .series, let runtime = item.runtime {
                    Text(runtime, format: .hourMinuteAbbreviated)
                }

                if let seasonEpisodeLabel = item.seasonEpisodeLabel {
                    Text(seasonEpisodeLabel)
                }
            }
        }
    }
}
