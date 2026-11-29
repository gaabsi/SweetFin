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
    let action: (Namespace.ID) -> Void

    init(
        item: Item,
        displayType: PosterDisplayType,
        size: PosterDisplayType.Size = .small,
        action: @escaping (Namespace.ID) -> Void
    ) {
        self.item = item
        self.displayType = displayType
        self.size = size
        self.action = action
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
            posterImage(overlay: overlay)

            item.posterLabel
                .frame(maxWidth: .infinity)
                .allowsHitTesting(false)
        }
    }

    var body: some View {
        Button {
            action(namespace)
        } label: {
            // Layout required for tvOS focused offset label behavior
            #if os(tvOS)
            posterImage(overlay: item.posterOverlay(for: displayType))

            item.posterLabel
                .frame(maxWidth: .infinity, alignment: .leading)
            #else
            buttonLabel(overlay: item.posterOverlay(for: displayType))
                .trackingSize($posterSize)
            #endif
        }
        .environment(\.posterDisplayType, displayType)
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
