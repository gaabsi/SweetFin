//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Defaults
import JellyfinAPI
import SwiftUI

struct PosterButton<Item: Poster>: View {

    // SweetFin : l'alignement du libellé est un token de thème.
    @Default(.appearance)
    private var appearance

    @Environment(\.viewContext)
    private var viewContext

    @Namespace
    private var namespace

    @State
    private var posterSize: CGSize = .zero

    let item: Item
    let displayType: PosterDisplayType
    let size: PosterDisplayType.Size
    /// SweetFin : titre et année sous l'affiche. Par défaut, **pas** pour une affiche
    /// portrait qui porte déjà le titre (`Poster.hasTitledArtwork`) ; `true` pour les
    /// forcer (résultats de recherche : homonymes, remakes). Un paramètre et non
    /// l'environnement : `CollectionHStack` mesure ses cellules hors de
    /// l'environnement, la rangée garderait la hauteur du libellé.
    let showsPosterLabel: Bool

    let action: (Namespace.ID) -> Void

    init(
        item: Item,
        displayType: PosterDisplayType,
        size: PosterDisplayType.Size = .small,
        showsLabel: Bool? = nil,
        action: @escaping (Namespace.ID) -> Void
    ) {
        self.item = item
        self.displayType = displayType
        self.size = size
        self.showsPosterLabel = showsLabel ?? !(displayType == .portrait && item.hasTitledArtwork)
        self.action = action
    }

    /// Titre lu par VoiceOver quand le libellé est masqué ou ne porte pas le nom (reprise) ;
    /// `nil` sinon (le libellé affiché fait foi).
    private var hiddenLabelTitle: String? {
        // Tuile de reprise : le nom est un logo, le libellé ne dit que saison et épisode.
        if viewContext.contains(.isInContinueWatching), let item = item as? BaseItemDto {
            return item.continueWatchingAccessibilityLabel
        }
        return showsPosterLabel ? nil : item.displayTitle
    }

    // SweetFin : même règle que `PosterCornerRadiusModifier` (casting en ronds).
    private var isCirclePerson: Bool {
        item is BaseItemPerson && displayType == .square
    }

    @ViewBuilder
    private var contextMenuPreview: some View {
        buttonLabel()
            .frame(width: posterSize.width)
            .padding(20)
            .backport
            .glassEffect(in: .rect(cornerRadius: 10))
    }

    @ViewBuilder
    private func posterImage(overlay: some View) -> some View {
        // SweetFin : le contour est porté par le calque des indicateurs, posé sur
        // l'image : tout en haut, l'ombre de la barre de reprise ne le masque pas ; et
        // une seule fois (image et calque l'avaient chacun, tracé en double).
        PosterImage(
            item: item,
            type: displayType,
            size: size
        )
        .showsBorder(false)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay { overlay.posterStyle(displayType) }
        .contentShape(.contextMenuPreview, Rectangle())
        .matchedTransitionSource(id: "item", in: namespace)
        .subtleShadow()
        .hoverEffect(.highlight)
    }

    @ViewBuilder
    private func buttonLabel(overlay: some View = EmptyView()) -> some View {
        // SweetFin : alignement décidé par le thème, voir `ThemeTokens`.
        VStack(alignment: appearance.tokens.posterLabelAlignment) {
            // Proportion fixée : `CollectionHStack` mesure une cellule hors environnement
            // (libellé différent, ou absent), et l'image prendrait sinon toute la hauteur
            // mesurée, débordant sur ses voisines.
            posterImage(overlay: overlay)
                .posterAspectRatio(displayType, contentMode: .fit)

            if showsPosterLabel {
                item.posterLabel
                    .frame(maxWidth: .infinity)
                    .allowsHitTesting(false)
            }
        }
        // Cellule mesurée plus haute que son contenu : l'image reste calée en haut,
        // alignée sur ses voisines, le reste du vide passe sous le libellé.
        .frame(maxHeight: .infinity, alignment: .top)
    }

    var body: some View {
        Button {
            action(namespace)
        } label: {
            // Layout required for tvOS focused offset label behavior
            #if os(tvOS)
            posterImage(overlay: item.posterOverlay(for: displayType))

            if showsPosterLabel {
                item.posterLabel
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            #else
            buttonLabel(overlay: item.posterOverlay(for: displayType))
                .trackingSize($posterSize)
            #endif
        }
        .environment(\.posterDisplayType, displayType)
        // Libellé masqué : sans ça, VoiceOver lirait un bouton sans nom.
        .accessibilityLabel(hiddenLabelTitle)
        // Les pastilles (note, vu, avancement), muettes une fois le libellé remplacé.
        .accessibilityValue(item.accessibilityStateValue ?? "")
        // Une tuile de reprise lance la lecture, là où une affiche ouvre la fiche.
        .accessibilityHint(viewContext.contains(.isInContinueWatching) ? L10n.play : "")
        .foregroundStyle(.primary, .secondary)
        #if os(tvOS)
        .buttonStyle(.borderless)
        #else
        // SweetFin : se rétracte dès l'appui (règle Apple), comme tous les boutons maison.
        // ❌ `.borderless` : simple assombrissement, autre geste que le reste de l'app.
        .buttonStyle(.pressScale)
        #endif
        // SweetFin : sur tvOS, le style de bouton découpe l'image à sa forme et
        // écrasait le rond du casting.
        .buttonBorderShape(isCirclePerson ? .circle : .roundedRectangle)
        #if os(tvOS)
        .focusedValue(\.focusedPoster, AnyPoster(item))
        #endif
        .posterContextMenu(for: item) {
            contextMenuPreview
                .withViewContext(viewContext)
        }
    }
}

private extension View {

    /// `accessibilityLabel` seulement si un titre est donné.
    @ViewBuilder
    func accessibilityLabel(_ title: String?) -> some View {
        if let title {
            accessibilityLabel(Text(title))
        } else {
            self
        }
    }
}
