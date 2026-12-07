//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import SwiftUI

private struct ItemActionButtonLabelStyle: LabelStyle {

    private var iconSize: CGFloat {
        UIDevice.isTV ? 40 : 24
    }

    /// SweetFin : même tuile allumé ou éteint ; l'état se lit à l'icône (`ItemStateSymbols`).
    /// ❌ Tuile à la couleur de la note / de l'action (vert, cyan, violet), ❌ `activeColor`.
    private let tint = Color.gray.opacity(0.15)

    func makeBody(configuration: Configuration) -> some View {
        Label(configuration)
            .labelStyle(.iconOnly)
            .font(UIDevice.isTV ? .system(size: 30) : .title3)
            .frame(width: iconSize, height: iconSize)
            .padding(UIDevice.isTV ? 16 : 8)
            .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity)
            .backport
            .glassEffect(
                .regular.selection(
                    tint: tint,
                    foregroundColor: .primary
                ),
                in: .capsule
            )
    }
}

struct ItemActionButtons: View {

    static let maximumButtons = 4

    @ObservedObject
    var provider: ItemContentGroupProvider

    let buttons: [ItemActionButton]
    let overflowButtons: [ItemActionButton]
    let menuButtons: [ItemActionButton]
    let focusedButton: FocusState<String?>.Binding

    private static func isAvailable(
        _ button: ItemActionButton,
        for provider: ItemContentGroupProvider
    ) -> Bool {
        switch button {
        case .played:
            // SweetFin : même règle que l'appui long (`canBeMarkedPlayed`).
            provider.item.canBeMarkedPlayed
        case .playback:
            provider.item.presentPlayButton && provider.mediaPlayerItemProvider?.mediaSource != nil
        case .refresh:
            provider.item.canEditMetadata
        case .subtitles:
            provider.item.canEditSubtitles
        case .delete:
            provider.item.canDelete == true
        #if os(iOS)
        case .editMetadata:
            provider.item.canEditMetadata
        #endif
        case .enhancedFinRating, .enhancedFinWatchlist:
            // La clé vient de TMDB, un film natif l'a aussi : il faut le plugin en plus.
            EnhancedFinClient.isAvailable && provider.item.enhancedFinMediaKey != nil
        case .enhancedFinFollow:
            // Films compris : le plugin enregistre la date de sortie d'un film au
            // calendrier, comme une série y enregistre ses épisodes.
            EnhancedFinClient.isAvailable && provider.item.enhancedFinMediaKey != nil
        #if os(iOS)
        case .download:
            provider.downloadTarget != nil
        #endif
        }
    }

    private static func availableButtons(
        _ buttons: [ItemActionButton],
        for provider: ItemContentGroupProvider
    ) -> [ItemActionButton] {
        buttons.filter { isAvailable($0, for: provider) }
    }

    static func resolvedButtons(
        bar: [ItemActionButton],
        menu: [ItemActionButton],
        for provider: ItemContentGroupProvider
    ) -> (visible: [ItemActionButton], overflow: [ItemActionButton], menu: [ItemActionButton]) {
        let bar = availableButtons(bar, for: provider)
        let menu = availableButtons(menu, for: provider)

        let hasBarMenu = UIDevice.isTV
            && (menu.isNotEmpty || bar.count > maximumButtons || MenuContent.hasSituationalEntries(for: provider))
        let visible = Array(bar.prefix(hasBarMenu ? maximumButtons - 1 : maximumButtons))
        let overflow = Array(bar.dropFirst(visible.count))

        return (
            visible: visible,
            overflow: overflow,
            menu: menu.subtracting(overflow)
        )
    }

    @ViewBuilder
    static func view(for button: ItemActionButton) -> some View {
        Group {
            switch button {
            case .played:
                Played()
            case .playback:
                Playback()
            case .refresh:
                Refresh()
            case .subtitles:
                Subtitles()
            case .delete:
                Delete()
            #if os(iOS)
            case .editMetadata:
                Edit()
            #endif
            case .enhancedFinRating, .enhancedFinWatchlist, .enhancedFinFollow:
                EnhancedFinButton(button: button)
            #if os(iOS)
            case .download:
                Download()
            #endif
            }
        }
        .symbolRenderingMode(.monochrome)
        .foregroundStyle(.primary, .secondary)
    }

    var body: some View {
        let hasBarMenu = UIDevice.isTV && MenuContent(
            provider: provider,
            buttons: overflowButtons,
            menuButtons: menuButtons
        ).hasContent

        if buttons.isNotEmpty || hasBarMenu {
            HStack(alignment: .center, spacing: UIDevice.isTV ? 24 : 8) {
                ForEach(buttons) { button in
                    Self.view(for: button)
                        .labelStyle(ItemActionButtonLabelStyle())
                        .focused(focusedButton, equals: button.id)
                }

                if hasBarMenu {
                    Menu {
                        MenuContent(
                            provider: provider,
                            buttons: overflowButtons,
                            menuButtons: menuButtons
                        )
                    } label: {
                        Label(L10n.menu, systemImage: "ellipsis")
                    }
                    .menuStyle(.button)
                    .labelStyle(ItemActionButtonLabelStyle())
                    .symbolRenderingMode(.monochrome)
                    .foregroundStyle(.primary, .secondary)
                    .focused(focusedButton, equals: ItemView.Component.menu)
                }
            }
            .frame(height: UIDevice.isTV ? 75 : 44)
            .environmentObject(provider)
            .buttonBorderShape(.capsule)
            .buttonStyle(BasicHoverButtonStyle())
            .font(.title3)
            .fontWeight(.semibold)
        }
    }
}

extension ItemActionButtons {

    struct Configuration: DynamicProperty {

        func resolvedButtons(
            for provider: ItemContentGroupProvider
        ) -> (visible: [ItemActionButton], overflow: [ItemActionButton], menu: [ItemActionButton]) {
            // SweetFin : listes imposées, pas de réglage par compte.
            ItemActionButtons.resolvedButtons(
                bar: ItemActionButton.barButtons,
                menu: ItemActionButton.menuButtons,
                for: provider
            )
        }
    }

    struct MenuContent: View {

        @Router
        private var router

        @ObservedObject
        var provider: ItemContentGroupProvider

        let buttons: [ItemActionButton]
        let menuButtons: [ItemActionButton]

        /// Le menu a au moins une entrée : boutons de la liste ou entrées de situation.
        /// Sans ces dernières, une série sans bouton disponible perdait tout son « ⋯ »
        /// (iOS et tvOS).
        var hasContent: Bool {
            buttons.isNotEmpty || menuButtons.isNotEmpty || Self.hasSituationalEntries(for: provider)
        }

        /// Entrées hors liste de boutons (Apple TV, suite de la série, Seerr) : mêmes
        /// conditions que `body`, à tenir synchronisées.
        ///
        /// Parametres :
        /// - provider (ItemContentGroupProvider) : la fiche
        ///
        /// Output :
        /// - hasEntries (Bool) : au moins une de ces entrées s'affiche
        static func hasSituationalEntries(for provider: ItemContentGroupProvider) -> Bool {
            if seerrMedia(for: provider) != nil {
                return true
            }
            #if os(iOS)
            let canPlayOnAppleTV = provider.mediaPlayerItemProvider != nil
                && AppleTVRemote.shared.pairedDevices.isNotEmpty
            return canPlayOnAppleTV || provider.canDownloadSeason
            #else
            return false
            #endif
        }

        /// Média à demander sur Seerr, s'il peut l'être depuis cette fiche.
        ///
        /// Parametres :
        /// - provider (ItemContentGroupProvider) : la fiche
        ///
        /// Output :
        /// - media (EnhancedFinMedia?) : le média, `nil` si la demande n'a pas de sens
        private static func seerrMedia(for provider: ItemContentGroupProvider) -> EnhancedFinMedia? {
            guard let media = provider.enhancedFinMedia,
                  media.canRequestOnSeerr(isNative: !EnhancedFinSyntheticItem.isSynthetic(provider.item.id))
            else { return nil }
            return media
        }

        var body: some View {
            Group {
                ForEach(
                    buttons,
                    content: ItemActionButtons.view(for:)
                )

                if buttons.isNotEmpty, menuButtons.isNotEmpty {
                    Divider()
                }

                ForEach(
                    menuButtons,
                    content: ItemActionButtons.view(for:)
                )

                #if os(iOS)
                // SweetFin : lire sur une Apple TV appairée (réveil, ouverture de SweetFin,
                // lecture), le même item que le bouton Lire. Rien sans Apple TV appairée.
                if let playable = provider.mediaPlayerItemProvider {
                    PlayOnAppleTVMenu { playable }
                }

                // SweetFin : la suite de la série (fin de saison, saisons suivantes),
                // téléchargée d'un coup. La feuille fait choisir les épisodes.
                if provider.canDownloadSeason {
                    Button(DownloadStrings.downloadNext, systemImage: "square.and.arrow.down.on.square") {
                        router.route(to: .seasonDownload(series: provider.item))
                    }
                }
                #endif

                // SweetFin : demander le média sur Seerr, quand la fiche est
                // incomplète ou de découverte. Hors de la liste configurable des
                // boutons : ce n'est pas une préférence, c'est une situation.
                // `plus.circle` et non une flèche vers le bas : une demande à l'admin,
                // pas un téléchargement (refus App Store 5.2.3, 2026-10-24).
                if let media = Self.seerrMedia(for: provider) {
                    Divider()

                    Button(SeerrStrings.requestOnSeerr, systemImage: "plus.circle") {
                        router.route(to: .seerrRequest(media: media))
                    }
                }
            }
            .environmentObject(provider)
            .withViewContext(.isInMenu)
            .symbolRenderingMode(.monochrome)
            .foregroundStyle(.primary)
        }
    }
}
