//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import SwiftUI

/// SweetFin : bouton sans habillage qui se rétracte **dès l'appui** (règle Apple « répondre à
/// l'appui, pas au relâchement »), sans rebond (`Design.Motion`). Petite échelle, pas un déplacement :
/// gardée même avec les animations réduites.
struct PressScaleButtonStyle: ButtonStyle {

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? Design.Motion.pressedScale : 1)
            .animation(Design.Motion.press, value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PressScaleButtonStyle {

    static var pressScale: PressScaleButtonStyle { .init() }
}
