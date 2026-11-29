//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import SwiftUI

struct ProgressIndicator: View {

    // SweetFin : optionnel — `nil` ne garde que la barre (rail de reprise).
    let title: String?
    let progress: Double
    let posterDisplayType: PosterDisplayType

    /// SweetFin : la barre d'état commune (`StateProgressBar`), plus une barre à l'accent.
    @ViewBuilder
    private var compactView: some View {
        // Hauteur bornée (barre + ombre) : empilée sous le calque des indicateurs, elle
        // en prendrait sinon la moitié.
        StateProgressBar(progress: progress)
            .frame(height: 20)
    }

    @ViewBuilder
    private var regularView: some View {
        VStack(alignment: .leading, spacing: 5) {

            if let title {
                Text(title)
                    .font(.system(.footnote, design: .rounded))
                    .fontWeight(.medium)
            }

            ProgressView(value: progress)
                .progressViewStyle(.playback)
                // SweetFin : couleur d'état, pas l'accent (règle de `Design.Palette`).
                .foregroundStyle(Design.Palette.state)
                .frame(height: 6)
        }
        .padding(.bottom, 5)
        .padding(.horizontal, 5)
        .background(extendedBy: .init(top: 5, leading: 0, bottom: 0, trailing: 0)) {
            Rectangle()
                .fill(Color.black)
                .mask(gradient: .linear) {
                    (location: 0, opacity: 0)
                    (location: 0.5, opacity: 0.7)
                    (location: 1, opacity: 1)
                }
        }
        .colorScheme(.dark)
    }

    var body: some View {
        if posterDisplayType != .landscape {
            compactView
        } else {
            regularView
        }
    }
}
