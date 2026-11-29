//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import SwiftUI

struct PlayedIndicator: View {

    /// SweetFin : taille sur une affiche, partagée par toutes les affiches (même coche partout).
    static let posterSize: CGFloat = UIDevice.isTV ? 45 : 25

    var body: some View {
        Image(systemName: "checkmark.circle.fill")
            .resizable()
            .symbolRenderingMode(.palette)
            // SweetFin : couleur d'état (règle de `Design.Palette`), ❌ l'accent du thème.
            .foregroundStyle(Design.Palette.onState, Design.Palette.state)
    }
}
