//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import SwiftUI

/// SweetFin : **le** titre de section cliquable de l'app (rangées de bibliothèques, Casting,
/// Explorer et Ma liste via `ExplorerSectionHeader`).
///
/// - iOS : en-tête entier tappable, chevron nu **en bout de ligne** (code iOS « ouvre une
///   page », comme une ligne de Réglages), retour d'appui `.pressScale`. ❌ Chevron collé au
///   titre : trop discret, et deux dessins pour la même action ; ❌ pastille « › » (se lit
///   « faire défiler ») ; ❌ grille (« changer l'affichage ») ; ❌ « Tout voir », « + », « … ».
/// - tvOS : le titre seul ; au focus, pastille de verre et chevron. ❌ Le style de bouton
///   par défaut de tvOS : un pavé gris, sans rapport avec les en-têtes de l'Accueil.
struct SectionHeaderButton<Title: View>: View {

    let action: () -> Void

    @ViewBuilder
    let title: Title

    var body: some View {
        Button(action: action) {
            #if os(tvOS)
            title
            #else
            HStack(alignment: .firstTextBaseline) {
                title

                Spacer(minLength: 12)

                Image(systemName: "chevron.right")
                    .font(.body)
                    .fontWeight(.semibold)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
            #endif
        }
        .foregroundStyle(.primary, .secondary)
        #if os(tvOS)
        .buttonStyle(TVHeaderButtonStyle())
        #else
        .buttonStyle(.pressScale)
        #endif
    }
}

#if os(tvOS)
private struct TVHeaderButtonStyle: ButtonStyle {

    @Environment(\.isFocused)
    private var isFocused

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 3) {
            configuration.label

            if isFocused {
                Image(systemName: "chevron.forward")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .transition(.opacity)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .backport
        .glassEffect(isFocused ? .regular : .identity, in: .capsule)
        .animation(.easeInOut(duration: 0.15), value: isFocused)
        // La pastille déborde à gauche : le titre reste aligné sur le rail.
        .offset(x: -16)
        .scaleEffect(configuration.isPressed ? 0.97 : 1)
        .opacity(configuration.isPressed ? 0.8 : 1)
        .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}
#endif
