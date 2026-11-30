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

struct PosterIndicatorsOverlay: View {

    // SweetFin : pas de temps restant dans un rail de reprise, voir plus bas.
    @Environment(\.viewContext)
    private var viewContext

    let item: BaseItemDto
    let posterDisplayType: PosterDisplayType

    // SweetFin : indicateurs imposés — progression et « vu », jamais « non vu ».
    private var showsProgressIndicator: Bool {
        item.progressLabel != nil &&
            item.userData?.isPlayed != true
    }

    var body: some View {
        // SweetFin : les tuiles de « Continuer de regarder » ont leur propre habillage.
        if viewContext.contains(.isInContinueWatching) {
            // Toucher la tuile lance la lecture.
            ResumeTileOverlay(item: item, progress: showsProgressIndicator ? item.progressPercentage ?? 0 : nil)
        } else {
            standardOverlay
        }
    }

    private var standardOverlay: some View {
        VStack(spacing: 0) {
            ZStack {
                HStack(spacing: 5) {
                    if item.canBePlayed,
                       !item.isLiveStream,
                       item.userData?.isPlayed == true
                    {
                        PlayedIndicator()
                            .frame(width: PlayedIndicator.posterSize, height: PlayedIndicator.posterSize)
                    }
                }
                .padding(3)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .zIndex(10)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if showsProgressIndicator {
                ProgressIndicator(
                    // SweetFin : pas de temps restant dans un rail de reprise, la
                    // barre suffit à dire où on en est.
                    title: viewContext.contains(.isInResume) ? nil : item.progressLabel,
                    progress: item.progressPercentage ?? 0,
                    posterDisplayType: posterDisplayType
                )
                .zIndex(5)
            }
        }
    }
}

/// SweetFin : habillage d'une tuile de « Continuer de regarder », neutre quel que soit
/// le thème — barre gris clair sur une ombre courte et rond de lecture centré sur toute
/// la tuile (même place, barre ou non). Le contour est celui de toutes les affiches
/// (`themePosterBorder`).
private struct ResumeTileOverlay: View {

    let item: BaseItemDto

    /// Avancement, `nil` = pas de barre (épisode suivant).
    let progress: Double?

    var body: some View {
        ZStack {
            // Le logo se pose toujours sur du sombre, quel que soit le fond : dégradé
            // depuis le coin bas-gauche, invisible en tant qu'effet. ❌ Flou partiel :
            // bord dur ou bavure sur une si petite tuile, et coûteux en défilement.
            LinearGradient(
                colors: [.black.opacity(0.6), .black.opacity(0)],
                startPoint: .bottomLeading,
                endPoint: UnitPoint(x: 0.65, y: 0.3)
            )

            if let progress {
                StateProgressBar(progress: progress)
            }

            ResumePlayIndicator()

            // Logo de la série / du film en bas à gauche (le ▶ garde le centre), à la place
            // du nom sous la tuile (2026-11-29). Même hauteur, barre ou non : le
            // logo ne saute pas d'une tuile à l'autre.
            ResumeTileLogo(item: item)
                .padding(.leading, 8)
                .padding(.bottom, 16)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        }
        // Toute la tuile, barre ou non : sinon, sans barre, le calque se réduit au rond.
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// SweetFin : **la** barre de progression des affiches (reprise, affiches, saisons) : barre
/// fine à la couleur d'état, cernée de sombre, sur une ombre courte qui la détache de l'image.
/// ❌ Deux barres (celle-ci grise, `ProgressIndicator` à l'accent) : incohérent.
struct StateProgressBar: View {

    let progress: Double

    private let fill = Design.Palette.state

    var body: some View {
        Capsule()
            .fill(.white.opacity(0.35))
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Capsule()
                        .fill(fill)
                        .frame(width: proxy.size.width * clamp(progress, min: 0, max: 1))
                }
            }
            .frame(height: 5)
            .padding(1)
            .background(.black.opacity(0.35), in: .capsule)
            .padding([.horizontal, .bottom], 5)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .background(alignment: .bottom) {
                LinearGradient(colors: [.black.opacity(0.55), .clear], startPoint: .bottom, endPoint: .top)
                    .frame(height: 14)
            }
    }
}

private struct ResumePlayIndicator: View {

    var body: some View {
        Image(systemName: "play.fill")
            .font(.system(size: 16, weight: .bold))
            .foregroundStyle(.white.opacity(0.9))
            // Le triangle est plus lourd à gauche : décalé pour paraître centré.
            .offset(x: 1.5)
            .frame(width: 40, height: 40)
            .background(.black.opacity(0.35), in: .circle)
            .overlay {
                Circle()
                    .strokeBorder(.white.opacity(0.3), lineWidth: 1)
            }
            .accessibilityHidden(true)
    }
}

struct PosterSelectionOverlay: View {

    @Default(.accentColor)
    private var accentColor

    @Environment(\.isSelected)
    private var isSelected

    var body: some View {
        if isSelected {
            ContainerRelativeShape()
                .stroke(accentColor, lineWidth: UIDevice.isTV ? 12 : 8)
                .clipped()
        }
    }
}

/// Logo sur une tuile de Continuer de regarder : celui de la série d'un épisode, sinon du
/// média lui-même. Pas de logo → le nom en gras, au même endroit.
private struct ResumeTileLogo: View {

    let item: BaseItemDto

    private var name: String {
        item.seriesName ?? item.displayTitle
    }

    /// Logo de la série (épisode) ou du film. Item du plugin : URL TMDB envoyée avec la
    /// reprise (`logoUrl`) et rangée dans `EnhancedFinImageRegistry`, que lit `imageSource`.
    /// ❌ Une requête `media` par tuile : logo en retard, N appels.
    private var sources: [ImageSource] {
        let options = ImageSourceOptions(maxWidth: 240)
        return [item.imageSource(itemID: item.seriesID ?? item.id, .logo, environment: options)]
    }

    var body: some View {
        Group {
            if sources.first?.url == nil {
                fallback
            } else {
                ImageView(sources)
                    .image { image in
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .shadow(color: .black.opacity(0.6), radius: 6)
                    }
                    // Rien pendant le chargement : le nom ne s'affiche qu'en cas d'échec.
                    // ❌ Nom en attente : chaque tuile montrait son nom, puis sautait au logo.
                    .placeholder { _ in
                        Color.clear
                    }
                    .failure {
                        fallback
                    }
                    .id(sources.first?.url)
            }
        }
        .frame(maxWidth: 96, maxHeight: 34, alignment: .bottomLeading)
        .accessibilityLabel(name)
    }

    private var fallback: some View {
        Text(name)
            .font(.footnote)
            .fontWeight(.bold)
            .foregroundStyle(.white)
            .multilineTextAlignment(.leading)
            .lineLimit(2)
            .shadow(color: .black.opacity(0.8), radius: 4)
    }
}
