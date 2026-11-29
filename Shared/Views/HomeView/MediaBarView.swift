//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Defaults
import FactoryKit
import JellyfinAPI
import Nuke
import SwiftUI

// ⚠️ **iOS uniquement.** `PageTabViewStyle` et `PageIndexViewStyle` n'existent pas sur
// tvOS, qui a son propre carrousel piloté par le focus (`CinematicMediaBarContentGroup`).
#if os(iOS)

/// Le carrousel d'accueil : une affiche pleine largeur, son logo, et de quoi lancer
/// la lecture.
///
/// Réglages repris du plugin Media Bar (`slideshowpure.js`) — ils sont éprouvés, et
/// les réinventer n'aurait rien apporté.
struct MediaBarView: View {

    /// Durée d'une diapo : le temps de lire un titre sans s'impatienter.
    private static let rotation: Duration = .seconds(15)

    /// Proportion de l'affiche. Plus haute que l'en-tête d'une fiche (1.6) : ici
    /// l'image *est* le contenu, elle n'introduit pas une page.
    ///
    /// 0.88 = 1.1 / 1.25 : 25 % plus haute que la première version. Possible depuis
    /// que la racine de l'onglet n'affiche plus le grand titre « Accueil », que le
    /// logo venait percuter.
    ///
    /// ⚠️ Ne pas remonter au-delà de ~1.3 **sur iPhone portrait** : la diapo devient
    /// alors trop courte pour loger le logo, le bouton et les points.
    private static let compactAspectRatio: CGFloat = 0.88

    /// Sur grand écran (iPad, iPhone en paysage), 0.88 en pleine largeur donnait une
    /// diapo plus haute que l'écran. 1.6 : un peu plus haut que 16:9 (jugé trop plat),
    /// et le même ratio que l'en-tête des fiches (`CompactEnhancedHeaderContentGroup`).
    private static let wideAspectRatio: CGFloat = 1.6

    /// SweetFin : iPad. ❌ 1.6 : 45 % de la hauteur d'un 13" en portrait, les rails
    /// écrasés dessous. ❌ 2.0 : ~36 %, jugée un peu petite. 1.8 : ~40 %.
    private static let padAspectRatio: CGFloat = 1.8

    @Environment(\.horizontalSizeClass)
    private var horizontalSizeClass
    @Environment(\.verticalSizeClass)
    private var verticalSizeClass

    private var aspectRatio: CGFloat {
        if UIDevice.isPad, horizontalSizeClass == .regular { return Self.padAspectRatio }

        return horizontalSizeClass == .regular || verticalSizeClass == .compact
            ? Self.wideAspectRatio
            : Self.compactAspectRatio
    }

    @ObservedObject
    var viewModel: PagingLibraryViewModel<RandomItemsLibrary>

    /// Position dans la fenêtre circulaire — **pas** un indice d'item.
    @State
    private var position: Int = 0

    /// Coupe la rotation dès la première interaction : quelqu'un qui balaye a pris la
    /// main, et se faire déplacer sous le doigt est désagréable.
    @State
    private var hasInteracted = false

    /// La dernière position que **nous** avons posée.
    ///
    /// ⚠️ `TabView` n'expose aucun événement de balayage : la seule façon de savoir
    /// qui a changé de diapo est de comparer avec ce qu'on venait de poser soi-même.
    /// Sans ça, la rotation s'arrête d'elle-même dès le premier pas — elle déclenche
    /// son propre `onChange` et croit à un balayage.
    @State
    private var lastAutoPosition: Int?

    private var items: [BaseItemDto] {
        viewModel.elements.elements
    }

    /// SweetFin : diapos préchargées de chaque côté de celle affichée (fond et logo
    /// décodés en mémoire). `TabView` ne construit une diapo qu'au début du balayage :
    /// son image arrivait floutée. 1 = ~26 Mo ; passer à 2 si des balayages rapides
    /// rattrapent encore le décodage.
    private static let prefetchedNeighbors = 1

    @State
    private var prefetcher = ImagePrefetcher(pipeline: .shared, destination: .memoryCache)

    /// Nombre de copies de la liste dans la fenêtre. Trois : une avant, une visible,
    /// une après — de quoi balayer dans les deux sens sans jamais atteindre un bord.
    private static let cycles = 3

    private var windowSize: Int { items.count * Self.cycles }

    /// L'item affiché à une position donnée.
    private func item(at position: Int) -> BaseItemDto? {
        guard items.isNotEmpty else { return nil }

        return items[position % items.count]
    }

    var body: some View {
        TabView(selection: $position) {
            ForEach(0 ..< windowSize, id: \.self) { slot in
                if let item = item(at: slot) {
                    // ⚠️ `.id(item.id)` : une case garde son identité (`slot`) quand la
                    // liste aléatoire est renouvelée (rafraîchissement de l'Accueil au
                    // retour d'une fiche). `ImageView` garde ses sources en `@State` :
                    // sans ce `.id`, la diapo affichait l'**ancien** média et un tap
                    // ouvrait le nouveau.
                    MediaBarSlide(item: item, aspectRatio: aspectRatio)
                        .id(item.id)
                        .tag(slot)
                }
            }
        }
        // Pastilles natives désactivées : la fenêtre circulaire contient trois fois
        // la liste, elles en afficheraient donc trois fois trop. Les nôtres comptent
        // les items réels.
        .tabViewStyle(.page(indexDisplayMode: .never))
        .aspectRatio(aspectRatio, contentMode: .fit)
        .frame(maxWidth: .infinity)
        // Une carte aux coins arrondis collée aux bords de l'écran ne se lit pas comme
        // une carte : il lui faut de la marge pour que l'arrondi ait un sens. Visible
        // surtout sur un fond coloré, où le bord à bord donnait l'impression que la
        // barre débordait de l'écran.
        .edgePadding(.horizontal)
        .overlay(alignment: .bottom) {
            pageIndicator
                .padding(.bottom, 12)
        }
        .onChange(of: position) { _, newValue in
            if newValue != lastAutoPosition { hasInteracted = true }

            recenterIfNeeded(from: newValue)
        }
        .task(id: items.count) {
            await rotate()
        }
        // SweetFin : le média affiché, pour le fond de l'Accueil. Sur
        // l'identifiant : un recentrage de la fenêtre circulaire garde le même média.
        .onChange(of: item(at: position)?.id, initial: true) {
            Container.shared.homeBackdrop().item = item(at: position)
            prefetchNeighbors(of: position)
        }
        .accessibilityLabel(HomeStrings.mediaBar)
    }

    /// SweetFin : prépare en mémoire les images des diapos voisines (voir
    /// `prefetchedNeighbors`), celles d'avant annulées.
    ///
    /// Parametres :
    /// - position (Int) : position affichée dans la fenêtre circulaire
    private func prefetchNeighbors(of position: Int) {
        guard windowSize > 0 else { return }

        let urls = (1 ... Self.prefetchedNeighbors)
            .flatMap { [position - $0, position + $0] }
            .compactMap { item(at: ($0 + windowSize) % windowSize) }
            .flatMap { MediaBarSlide.imageSources(of: $0, aspectRatio: aspectRatio, isRegular: horizontalSizeClass == .regular) }
            .compactMap(\.url)

        prefetcher.stopPrefetching()
        prefetcher.startPrefetching(with: urls)
    }

    /// Un point par média réel, celui en cours mis en avant.
    @ViewBuilder
    private var pageIndicator: some View {
        if items.count > 1 {
            HStack(spacing: 8) {
                ForEach(0 ..< items.count, id: \.self) { index in
                    Circle()
                        .fill(.white)
                        .opacity(index == position % items.count ? 1 : 0.35)
                        .frame(width: 7, height: 7)
                }
            }
            .animation(.easeInOut(duration: 0.2), value: position)
            .accessibilityHidden(true)
        }
    }

    /// Ramène la position au cycle du milieu quand elle s'approche d'un bord.
    ///
    /// C'est ce qui rend le défilement **infini** : `TabView` ne boucle pas, on lui
    /// donne donc trois copies de la liste et on le repositionne discrètement d'une
    /// copie dès qu'il entre dans la première ou la dernière. Le saut porte sur un
    /// item identique à l'écran, il est donc invisible.
    ///
    /// ⚠️ **Sans animation**, sinon le saut se voit comme un défilement éclair. Et
    /// ⚠️ **en mémorisant la position posée**, sinon le recentrage passe pour un
    /// balayage et arrête la rotation.
    private func recenterIfNeeded(from position: Int) {
        guard items.count > 1 else { return }

        let middle = items.count
        let recentered: Int

        if position < middle {
            recentered = position + items.count
        } else if position >= middle * 2 {
            recentered = position - items.count
        } else {
            return
        }

        withTransaction(.noAnimation) {
            select(recentered)
        }
    }

    /// Fait tourner le carrousel tant que l'écran est visible.
    ///
    /// ⚠️ **Dans un `.task` et non un `Timer`** : la tâche est annulée dès que la vue
    /// disparaît, donc le carrousel ne tourne pas en fond ni sur les autres onglets.
    /// Un `Timer.publish` continuerait, à réveiller le processeur pour rien.
    ///
    /// ⚠️ **Rien ne bouge si les animations sont réduites.** Un mouvement automatique
    /// est précisément ce que ce réglage d'accessibilité demande d'éviter.
    private func rotate() async {
        guard items.isNotEmpty else { return }

        // Départ au cycle du milieu : on peut alors balayer vers l'arrière dès la
        // première diapo.
        // ⚠️ **Seulement si on n'y est pas déjà.** La tâche redémarre à chaque retour
        // sur l'Accueil (elle est annulée quand il disparaît) : un `select` sans
        // condition ramenait le carrousel à la première diapo au retour d'une fiche.
        if !(items.count ..< items.count * 2).contains(position) {
            select(items.count)
        }

        // ⚠️ **Une seule diapo ne tourne pas.** `recenterIfNeeded` sort sur
        // `items.count > 1`, donc rien ne ramènerait la position dans la fenêtre :
        // elle sortirait des trois tags existants et le carrousel deviendrait blanc,
        // sans retour possible. Le cas arrive pour de vrai — `RandomItemsLibrary`
        // filtre sur non-vu, logo *et* synopsis.
        guard items.count > 1 else { return }

        guard !UIAccessibility.isReduceMotionEnabled else { return }

        while !Task.isCancelled, !hasInteracted {
            try? await Task.sleep(for: Self.rotation)

            guard !Task.isCancelled, !hasInteracted else { return }

            withAnimation {
                select(position + 1)
            }
        }
    }

    /// Change de diapo **de notre fait**. L'ordre compte : mémoriser d'abord, poser
    /// ensuite, sinon `onChange` nous prend pour l'utilisateur.
    private func select(_ newPosition: Int) {
        lastAutoPosition = newPosition
        position = newPosition
    }
}

// MARK: - Une diapo

private struct MediaBarSlide: View {

    @Router
    private var router

    @Namespace
    private var namespace

    let item: BaseItemDto
    let aspectRatio: CGFloat

    @Environment(\.horizontalSizeClass)
    private var horizontalSizeClass

    /// Cadre maximal du logo. ❌ 80 pt de haut sur iPad aussi : minuscule sur une
    /// diapo deux fois plus large. La largeur est plafonnée sur iPad : sans elle, un
    /// logo très large (« A Silent Voice ») couvrait toute la diapo et le bouton.
    private var logoSize: CGSize {
        Self.logoSize(isRegular: horizontalSizeClass == .regular)
    }

    private static func logoSize(isRegular: Bool) -> CGSize {
        isRegular ? CGSize(width: 520, height: 150) : CGSize(width: CGFloat.infinity, height: 80)
    }

    /// SweetFin : les images d'une diapo, fond puis logo. Partagées avec le préchargement
    /// de `MediaBarView` : mêmes URL, donc mêmes entrées de cache.
    ///
    /// Parametres :
    /// - item (BaseItemDto) : le média de la diapo
    /// - aspectRatio (CGFloat) : ratio de la diapo
    /// - isRegular (Bool) : grand écran (iPad)
    ///
    /// Output :
    /// - sources ([ImageSource]) : fond, puis logo
    static func imageSources(of item: BaseItemDto, aspectRatio: CGFloat, isRegular: Bool) -> [ImageSource] {
        [
            // Carte portrait (iPhone), le fond est calé sur sa hauteur : ~800 pt de large
            // suffisent. `imageURL` multiplie par la densité (×3).
            item.imageSource(.backdrop, environment: ImageSourceOptions(maxWidth: aspectRatio < 1 ? 800 : 1320)),
            item.imageSource(.logo, environment: ImageSourceOptions(maxHeight: logoSize(isRegular: isRegular).height + 10)),
        ]
    }

    private var sources: [ImageSource] {
        Self.imageSources(of: item, aspectRatio: aspectRatio, isRegular: horizontalSizeClass == .regular)
    }

    var body: some View {
        // ⚠️ **Le backdrop ne doit PAS dicter la taille de la diapo.** En `.fill` il
        // est plus large que l'écran ; posé dans un `ZStack`, c'est lui qui impose sa
        // largeur au conteneur, et le contenu se retrouve mis en page contre une
        // largeur qui dépasse — les logos larges sortent alors de l'écran des deux
        // côtés, malgré `edgePadding` et `clipped()`, qui ne masquent que l'image.
        //
        // D'où un `Color.clear` au bon format comme seul élément dimensionnant : le
        // fond passe en `.background`, le contenu en `.overlay`, et ni l'un ni l'autre
        // n'influence plus la taille.
        Color.clear
            .aspectRatio(aspectRatio, contentMode: .fit)
            .background {
                backdrop
            }
            // Coins arrondis comme les tuiles : à angles vifs, le carrousel était le
            // seul élément carré d'un écran qui ne l'est nulle part ailleurs.
            // `clipShape` remplace `clipped()`, qui rognait au rectangle.
            .clipShape(.rect(cornerRadius: 20))
            // Le contour des affiches, sur la même forme : la carte ne se fond plus
            // dans le fond sombre, comme les tuiles en dessous. La forme se déclare
            // **après** le contour : elle ne s'applique qu'à ce qu'elle englobe.
            .themePosterBorder()
            .containerShape(.rect(cornerRadius: 20))
            .overlay(alignment: .bottom) {
                VStack(spacing: 16) {
                    logo

                    MediaBarPlayButton(item: item)
                        .frame(maxWidth: 220)
                }
                .edgePadding(.horizontal)
                .padding(.bottom, 40)
            }
            .contentShape(.rect)
            // Geste et non `Button` : la carte contient déjà le bouton Lire (pas de bouton
            // dans un bouton). Annoncée comme bouton à VoiceOver.
            .onTapGesture {
                router.route(to: .item(item: item), in: namespace)
            }
            .accessibilityAddTraits(.isButton)
            .colorScheme(.dark)
    }

    /// L'image de fond, assombrie vers le bas pour que le logo et le bouton restent
    /// lisibles quelle que soit l'affiche.
    ///
    /// ⚠️ **Le voile doit couvrir la bande du logo, pas seulement le bas.** Beaucoup
    /// de logos sont en lettres **noires** — « NOUS FINIRONS ENSEMBLE » — et se
    /// perdent sur une affiche claire si l'assombrissement ne commence qu'en dessous
    /// d'eux. C'est le cas qu'on rate en ne testant que des logos blancs.
    @ViewBuilder
    private var backdrop: some View {
        ImageView(sources[0])
        .failure {
            Color.secondarySystemFill
        }
        .aspectRatio(contentMode: .fill)
        .overlay {
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0),
                    .init(color: .black.opacity(0.25), location: 0.3),
                    .init(color: .black.opacity(0.6), location: 0.55),
                    .init(color: .black.opacity(0.9), location: 1),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .accessibilityHidden(true)
    }

    /// Le logo du média.
    ///
    /// Pas de repli sur le titre : ``RandomItemsLibrary`` filtre sur
    /// `imageTypes=Logo,Backdrop`, donc un média sans logo n'arrive jamais ici. Le
    /// `failure` ne couvre qu'un échec de téléchargement.
    @ViewBuilder
    private var logo: some View {
        ImageView(sources[1])
        // ⚠️ **Redimensionner l'image explicitement est indispensable.** `ImageView`
        // ne porte pas de ratio intrinsèque : un `.aspectRatio(contentMode: .fit)`
        // posé par-dessus n'a rien sur quoi s'appuyer, le cadre ne contraint alors
        // que la hauteur, et un logo large — « THE BIG SHORT, LE CASSE DU SIÈCLE » —
        // sort de l'écran des deux côtés. Un logo presque carré comme Shrek passait,
        // ce qui rend le défaut facile à manquer.
        .image { (image: UIImage) in
            Image(uiImage: image)
                .resizable()
                .aspectRatio(contentMode: .fit)
        }
        .placeholder { _ in
            EmptyView()
        }
        .failure {
            Text(item.displayTitle)
                .font(.title)
                .fontWeight(.semibold)
                .lineLimit(2)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: logoSize.width, maxHeight: logoSize.height)
        .accessibilityLabel(item.displayTitle)
        .accessibilityRemoveTraits(.isImage)
    }
}

// MARK: - Le bouton Lire

/// Lance la lecture depuis le carrousel.
///
/// ⚠️ **La cible n'est pas l'item affiché.** Pour une série, il faut trouver l'épisode
/// à lire — épisode suivant, sinon reprise en cours, sinon le premier disponible. Cette
/// logique vit dans `ItemContentGroupProvider`, en privé. On l'**appelle** plutôt que
/// de la recopier : une copie ne produirait aucune erreur de compilation en divergeant,
/// juste un bouton qui lance le mauvais épisode.
///
/// ⚠️ **Résolu au tap, pas à chaque diapo.** Précharger demanderait une requête à chaque
/// diapo, pour une lecture qu'on ne lancera presque jamais.
private struct MediaBarPlayButton: View {

    @Default(.accentColor)
    private var accentColor

    @Router
    private var router

    let item: BaseItemDto

    var body: some View {
        Button {
            // Le lecteur s'ouvre aussitôt et affiche lui-même le chargement.
            router.play(item)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "play.fill")

                Text(L10n.play)
            }
            .font(.callout)
            .fontWeight(.semibold)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(accentColor, in: .capsule)
            .foregroundStyle(accentColor.overlayColor)
        }
        .buttonStyle(.pressScale)
    }
}

#endif
