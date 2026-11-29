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

        var body: some View {
            // SweetFin (review 1.2, 2026-11-27) : seulement ce que le bloc « infos » de la fiche
            // n'a pas. ❌ Genre et note ici : en double avec le bloc, et la note en deux formats
            // (« ★ 8,1 » ici, « ★ 81 % » dans Notes, étoile grise contre cyan).
            DotHStack {
                if let premiereYear = item.premiereDateYear {
                    Text(premiereYear)
                }

                if let runtime = item.runtime {
                    Text(runtime, format: .hourMinuteAbbreviated)
                }

                if let seasonEpisodeLabel = item.seasonEpisodeLabel {
                    Text(seasonEpisodeLabel)
                }
            }
            .font(.caption)
            .fontWeight(.semibold)
            .foregroundStyle(.secondary)
        }
    }
}
