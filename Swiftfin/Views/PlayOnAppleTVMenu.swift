//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import SwiftUI

/// SweetFin : entrée « Lire sur <nom de l'Apple TV> » d'un menu (fiche, tuiles de reprise). Une Apple TV
/// appairée = une entrée à son nom ; plusieurs = sous-menu « Lire sur l'Apple TV » ; aucune =
/// rien (l'appairage se fait dans Réglages → Apple TV). ❌ Feuille « Lire sur… » : un écran de
/// plus pour un choix souvent unique, et un libellé qui ne disait pas où ça jouait.
struct PlayOnAppleTVMenu: View {

    @ObservedObject
    private var remote = AppleTVRemote.shared

    @Toaster
    private var toastProxy

    /// Ce que lancerait le bouton Lire, résolu au tap seulement.
    let resolve: () async -> MediaPlayerItemProvider?

    var body: some View {
        switch remote.pairedDevices.count {
        case 0:
            EmptyView()
        case 1:
            button(for: remote.pairedDevices[0])
        default:
            Menu(SettingsStrings.playOnAppleTV, systemImage: "appletv") {
                ForEach(remote.pairedDevices, content: button(for:))
            }
        }
    }

    /// « Lire sur <nom> » : lance la lecture sur cette Apple TV.
    ///
    /// Paramètres :
    /// - device (AppleTVDevice) : l'Apple TV visée
    private func button(for device: AppleTVDevice) -> some View {
        Button(String(format: SettingsStrings.playOnDevice, device.name), systemImage: "appletv") {
            Task {
                await AppleTVPlayback.play(resolve, on: device, toast: toastProxy)
            }
        }
    }
}
