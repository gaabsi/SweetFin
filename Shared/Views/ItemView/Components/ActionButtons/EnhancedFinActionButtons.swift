//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import SwiftUI

// Boutons EnhancedFin de la barre d'actions : noter, watchlist, suivre.
//
// Ils apparaissent sur toute fiche dont le média a une clé EnhancedFin, qu'il soit
// sur le serveur ou non : noter un film qu'on possède a autant de sens que d'en
// mettre un en watchlist avant de l'avoir.

extension ItemActionButtons {

    /// Aiguillage depuis `ItemActionButtons.view(for:)`.
    ///
    /// Cette indirection est nécessaire : `view(for:)` est statique et ne connaît
    /// que le type de bouton. La clé du média vit sur le provider, injecté par
    /// l'environnement — il faut donc une vue pour le lire avant de pouvoir la
    /// transmettre.
    struct EnhancedFinButton: View {

        @EnvironmentObject
        private var provider: ItemContentGroupProvider

        let button: ItemActionButton

        var body: some View {
            // `isAvailable` a déjà filtré les items sans clé ; ce garde ne couvre
            // que le cas où la fiche change d'item sous la vue.
            if let mediaKey = provider.item.enhancedFinMediaKey {
                let state = EnhancedFinItemStateStore.shared.state(for: mediaKey)

                switch button {
                case .enhancedFinRating:
                    RatingButton(state: state)
                case .enhancedFinWatchlist:
                    WatchlistButton(state: state)
                case .enhancedFinFollow:
                    FollowButton(state: state)
                default:
                    EmptyView()
                }
            }
        }
    }

    /// Note : les trois valeurs du référentiel, plus le retrait.
    ///
    /// Un menu et non un interrupteur — il y a trois valeurs distinctes, qu'un
    /// bouton à deux états ne saurait pas exprimer.
    struct RatingButton: View {

        @ObservedObject
        var state: EnhancedFinItemState

        /// Taps sur « J'adore ! » : fait rebondir le cœur (`RatingSymbol.bounce`).
        @State
        private var bounce = 0

        var body: some View {
            Menu {
                // Pas d'entrée « retirer » : reposer la note déjà en place la retire,
                // en poser une autre la remplace. Un seul geste, deux effets.
                ForEach(EnhancedFinScore.allCases, id: \.self) { score in
                    Button {
                        // « J'adore ! » mérite d'être plus franc sous le doigt que
                        // les deux autres : c'est le geste qu'on pose rarement.
                        if score == .loved, score != state.rating {
                            UIDevice.impact(.heavy)
                            bounce += 1
                        }
                        Task { await state.setRating(score == state.rating ? nil : score) }
                    } label: {
                        // Le même cœur que le bouton (deux cœurs pour « J'adore »).
                        Label {
                            Text(score.displayTitle)
                        } icon: {
                            RatingSymbol.menuImage(for: score)
                        }
                    }
                }

            } label: {
                // SweetFin : le niveau se lit à la forme (`RatingSymbol`), sans couleur.
                Label {
                    Text(ExplorerStrings.rate)
                } icon: {
                    RatingSymbol(score: state.rating, bounce: bounce)
                }
            }
            // VoiceOver : « Noter, J'adore ! » (libellé fixe, note en valeur). ❌ La note en
            // libellé : rien ne disait que le bouton sert à noter.
            .accessibilityValue(state.rating?.displayTitle ?? "")
            .isSelected(state.rating != nil)
            .task { await state.load() }
        }
    }

    /// Watchlist : interrupteur simple.
    struct WatchlistButton: View {

        @ObservedObject
        var state: EnhancedFinItemState

        @Environment(\.accessibilityReduceMotion)
        private var reduceMotion

        var body: some View {
            Button {
                Task { await state.toggleWatchlist() }
            } label: {
                Label {
                    Text(state.isInWatchlist ? ExplorerStrings.removeFromWatchlist : ExplorerStrings.addToWatchlist)
                } icon: {
                    WatchlistSymbol(isOn: state.isInWatchlist)
                        .animation(Design.Motion.adaptive(Design.Motion.quick, reduceMotion: reduceMotion), value: state.isInWatchlist)
                }
            }
            .isSelected(state.isInWatchlist)
            .task { await state.load() }
        }
    }

    /// Suivi : les prochaines sorties de la série entrent au calendrier.
    struct FollowButton: View {

        @ObservedObject
        var state: EnhancedFinItemState

        /// Activations par tap : fait trembler la cloche (`FollowSymbol.wiggle`).
        @State
        private var wiggle = 0

        var body: some View {
            Button {
                if !state.isFollowing { wiggle += 1 }
                Task { await state.toggleFollow() }
            } label: {
                Label {
                    Text(state.isFollowing ? ExplorerStrings.unfollow : ExplorerStrings.follow)
                } icon: {
                    FollowSymbol(isOn: state.isFollowing, wiggle: wiggle)
                }
            }
            .isSelected(state.isFollowing)
            .task { await state.load() }
        }
    }
}

extension EnhancedFinScore: Displayable {

    var displayTitle: String {
        switch self {
        case .disliked: ExplorerStrings.disliked
        case .liked: ExplorerStrings.liked
        case .loved: ExplorerStrings.loved
        }
    }

    /// - Note: SF Symbols n'a **pas** de cœur brisé (`brokenheart` n'existe pas).
    ///   `heart.slash.fill`, le cœur barré, est le plus lisible pour « pas pour moi ».
    ///   Un vrai cœur brisé demanderait un `.symbolset` maison.
    var systemImage: String {
        switch self {
        case .disliked: "heart.slash.fill"
        case .liked, .loved: "heart.fill"
        }
    }
}
