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
import SwiftUI

/// SweetFin : le rail des saisons d'une série, et la feuille de ses épisodes.
///
/// Même rendu pour une série du serveur et une série de découverte : la source est
/// cachée derrière ``SeasonEpisodesViewModel``. Un tap sur une saison ouvre la liste
/// verticale de ses épisodes, où l'on marque ce qu'on a vu — repris de la modale
/// `episode_modal_core.js` du front web. Même vue sur tvOS, en plein écran.
struct SeasonsContentGroup: ContentGroup {

    let id: String
    let viewModel: SeasonEpisodesViewModel

    var _shouldBeResolved: Bool {
        viewModel.seasons.isNotEmpty
    }

    /// Parametres :
    /// - id (String) : identifiant de la série, pour distinguer les groupes
    /// - backend (SeasonEpisodesViewModel.Backend) : source des saisons
    init(id: String, backend: SeasonEpisodesViewModel.Backend) {
        self.id = "\(id)-seasons"
        self.viewModel = SeasonEpisodesViewModel(backend: backend)
    }

    func body(with viewModel: SeasonEpisodesViewModel) -> some View {
        SeasonsRail(viewModel: viewModel)
    }
}

/// SweetFin : tailles des images des saisons et des épisodes, selon l'écran.
/// ``SeasonEpisodesViewModel`` les demande au serveur à cette taille : plus petites,
/// elles seraient floues ; plus grandes, redimensionnées pour rien.
enum SeasonsLayout {

    #if os(tvOS)
    static let poster = CGSize(width: 200, height: 300)
    static let thumbnail = CGSize(width: 320, height: 180)
    static let railSpacing: CGFloat = 40
    #else
    static let poster = CGSize(width: 120, height: 180)
    static let thumbnail = CGSize(width: 128, height: 72)
    static let railSpacing: CGFloat = 12
    #endif
}

// MARK: - Rail

private struct SeasonsRail: View {

    @ObservedObject
    var viewModel: SeasonEpisodesViewModel

    @State
    private var isPresentingEpisodes = false

    var body: some View {
        ContentGroupSection {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: SeasonsLayout.railSpacing) {
                    ForEach(viewModel.seasons) { season in
                        Button {
                            isPresentingEpisodes = true
                            Task { await viewModel.select(season: season.number) }
                        } label: {
                            SeasonCard(season: season)
                        }
                        #if os(tvOS)
                        // `.plain` n'a aucun effet de focus sur tvOS : on ne verrait
                        // pas quelle saison est visée.
                        .buttonStyle(.borderless)
                        #else
                        .buttonStyle(.plain)
                        #endif
                    }
                }
                .edgePadding(.horizontal)
                #if os(tvOS)
                .padding(.vertical, 20)
                #endif
            }
            #if os(tvOS)
            // Le focus agrandit l'affiche : le rail ne doit pas la rogner.
            .scrollClipDisabled()
            #endif
        } header: {
            Text(L10n.seasons)
                .font(.title3)
                .fontWeight(.semibold)
                .edgePadding(.horizontal)
                .accessibilityAddTraits(.isHeader)
        }
        .seasonEpisodesSheet(isPresented: $isPresentingEpisodes, viewModel: viewModel)
    }
}

private struct SeasonCard: View {

    // Alignement du libellé décidé par le thème, comme sous les autres affiches.
    @Default(.appearance)
    private var appearance

    let season: SeasonRow

    /// Tous les épisodes sortis sont vus.
    private var isWatched: Bool {
        season.progress == 1
    }

    /// Pastille de l'affiche : l'année, ou « En cours ».
    private var subtitle: String? {
        season.isAiring ? ItemStrings.airing : season.year.map(String.init)
    }

    var body: some View {
        VStack(alignment: appearance.tokens.posterLabelAlignment, spacing: 6) {
            // Pastille année / « En cours » en haut à gauche de l'affiche, nom seul dessous
            // (2026-11-29). Historique : maquette H (2026-11-27) l'avait retirée (seule affiche
            // datée ainsi). ❌ « 21/26 vus » en texte : comptait les
            // épisodes à venir. ❌ Ligne « Ép. 6 dimanche » : chargeait le visuel.
            FixedImage(source: season.poster, size: SeasonsLayout.poster)
                .overlay(alignment: .topLeading) { badge }
                .overlay(alignment: .bottom) { progressBar }
                .overlay(alignment: .bottomTrailing) { watchedMark }
                // La barre suit l'arrondi de l'image.
                .clipShape(.rect(cornerRadius: FixedImage.cornerRadius))

            // Même style que la ligne de Continuer de regarder.
            Text(season.name)
                .font(.footnote)
                .fontWeight(.medium)
                .foregroundStyle(Design.Palette.secondaryLabel)
                .lineLimit(1)
        }
        .frame(width: SeasonsLayout.poster.width)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    /// Pastille aux couleurs d'état, comme la coche « vu » (un état, pas une action : pas
    /// d'accent). ❌ Noir translucide, texte blanc : autre code que la coche.
    @ViewBuilder
    private var badge: some View {
        if let subtitle {
            Text(subtitle)
                .font(.caption2)
                .fontWeight(.semibold)
                .foregroundStyle(Design.Palette.onState)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Design.Palette.state, in: .capsule)
                .padding(6)
        }
    }

    /// Avancement sur les épisodes sortis, la barre des autres affiches ; rien si rien de
    /// vu, la coche à la place quand tout l'est.
    @ViewBuilder
    private var progressBar: some View {
        if let progress = season.progress, progress > 0, !isWatched {
            StateProgressBar(progress: progress)
        }
    }

    @ViewBuilder
    private var watchedMark: some View {
        if isWatched {
            PlayedIndicator()
                .frame(width: PlayedIndicator.posterSize, height: PlayedIndicator.posterSize)
                .padding(3)
        }
    }

    /// « Saison 3, En cours, 3/5 vus » : la barre ne dit rien à VoiceOver.
    private var accessibilityText: String {
        [
            season.name,
            subtitle,
            season.releasedCount.map { ItemStrings.watchedCount(season.watchedCount, of: $0) },
        ]
        .compactMap(\.self)
        .joined(separator: ", ")
    }
}

// MARK: - Feuille des épisodes

/// SweetFin : la feuille des épisodes, et la lecture qui en part.
///
/// Le lecteur ne s'ouvre qu'**une fois la feuille fermée** : SwiftUI refuse deux
/// présentations à la fois, et le lecteur est présenté par le coordinateur, sous la
/// feuille. Un seul endroit pour les deux qui ouvrent la feuille (rail, carte « + »).
private struct SeasonEpisodesSheetModifier: ViewModifier {

    @Binding
    var isPresented: Bool

    let viewModel: SeasonEpisodesViewModel

    @Router
    private var router

    @State
    private var pendingPlayback: MediaPlayerItemProvider?

    func body(content: Content) -> some View {
        #if os(tvOS)
        // Une `sheet` tvOS est une petite carte flottante : trop étroite pour la liste.
        content.fullScreenCover(isPresented: $isPresented, onDismiss: playPending, content: episodes)
        #else
        content.sheet(isPresented: $isPresented, onDismiss: playPending, content: episodes)
        #endif
    }

    private func episodes() -> some View {
        SeasonEpisodesSheet(viewModel: viewModel) { provider in
            pendingPlayback = provider
            isPresented = false
        }
    }

    private func playPending() {
        guard let provider = pendingPlayback else { return }
        pendingPlayback = nil

        router.play(provider)
    }
}

private extension View {

    func seasonEpisodesSheet(isPresented: Binding<Bool>, viewModel: SeasonEpisodesViewModel) -> some View {
        modifier(SeasonEpisodesSheetModifier(isPresented: isPresented, viewModel: viewModel))
    }
}

private struct SeasonEpisodesSheet: View {

    @Default(.appearance)
    private var appearance

    @Environment(\.dismiss)
    private var dismiss

    @ObservedObject
    var viewModel: SeasonEpisodesViewModel

    /// SweetFin : un épisode à lire est prêt ; celui qui présente la feuille la ferme
    /// puis ouvre le lecteur.
    let onPlay: (MediaPlayerItemProvider) -> Void

    @State
    private var isSelecting = false
    @State
    private var selection: Set<String> = []

    /// SweetFin : ce qu'il faut télécharger pour un épisode (iPhone, compte autorisé à
    /// télécharger) : l'épisode du serveur, ou l'épisode lisible hors médiathèque, demandé
    /// au serveur au tap et rangé sous l'id de la ligne ; `nil` sinon.
    private func download(_ episode: EpisodeRow) -> EpisodeDownload? {
        #if os(iOS)
        guard Container.shared.currentUserSession()?.user.data.policy?.enableContentDownloading == true else { return nil }
        if let jellyfinID = episode.jellyfinID {
            return EpisodeDownload(item: viewModel.provisionalItem(for: episode, id: jellyfinID), storageID: nil, resolve: nil)
        }
        guard let resolve = viewModel.downloadResolver(for: episode) else { return nil }
        return EpisodeDownload(item: viewModel.provisionalItem(for: episode, id: episode.id), storageID: episode.id, resolve: resolve)
        #else
        return nil
        #endif
    }

    private var seasonIndex: Int? {
        viewModel.seasons.firstIndex { $0.number == viewModel.selectedSeason }
    }

    private var currentSeason: SeasonRow? {
        seasonIndex.map { viewModel.seasons[$0] }
    }

    private var watchedIDs: Set<String> {
        Set(viewModel.episodes.filter(\.isWatched).map(\.id))
    }

    /// Ce que « Valider » enverra : les coches ajoutées marquent vu, les coches
    /// retirées démarquent. Vide = rien n'a changé.
    private var changes: (toMark: Set<String>, toUnmark: Set<String>) {
        (selection.subtracting(watchedIDs), watchedIDs.subtracting(selection))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    controls
                        .padding(.bottom, UIDevice.isTV ? 30 : 12)

                    if viewModel.isLoadingEpisodes {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                            .padding(.top, 40)
                    } else {
                        ForEach(viewModel.episodes) { episode in
                            EpisodeRowView(
                                episode: episode,
                                isSelecting: isSelecting,
                                isSelected: selection.contains(episode.id),
                                availability: viewModel.availability(of: episode),
                                toggleSelection: { toggleSelection(episode) },
                                play: { play(episode) },
                                download: download(episode)
                            )

                            #if os(iOS)
                            // tvOS : chaque ligne est une carte, le focus la détache déjà.
                            Divider()
                            #endif
                        }
                    }
                }
                .edgePadding(.horizontal)
                #if os(tvOS)
                // Colonne centrée : en pleine largeur, le synopsis se lirait mal de loin.
                .frame(maxWidth: 1400)
                .frame(maxWidth: .infinity)
                #endif
            }
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    seasonSwitcher
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.close, systemImage: "xmark") { dismiss() }
                }
            }
            #endif
            .themeContainerBackground(appearance.tokens.background)
            #if os(tvOS)
            // Le plein écran tvOS est transparent : la fiche se lisait à travers la
            // liste. Flou épais et assombri — on la devine, elle ne gêne plus.
            .background {
                Rectangle()
                    .fill(.thickMaterial)
                    .overlay(Color.black.opacity(0.5))
                    .ignoresSafeArea()
            }
            #endif
        }
        // Changer de saison sort du mode sélection : la sélection ne vaut que pour
        // les épisodes affichés.
        .onChange(of: viewModel.selectedSeason) { _, _ in exitSelection() }
    }

    /// « ‹ Saison 1 › » : les flèches mènent aux saisons voisines, si elles existent.
    private var seasonSwitcher: some View {
        HStack(spacing: 16) {
            Button(L10n.previous, systemImage: "chevron.backward") { move(by: -1) }
                .disabled((seasonIndex ?? 0) == 0)

            Text(currentSeason?.name ?? "")
                .font(.headline)
                .lineLimit(1)

            Button(L10n.next, systemImage: "chevron.forward") { move(by: 1) }
                .disabled((seasonIndex ?? 0) >= viewModel.seasons.count - 1)
        }
        .labelStyle(.iconOnly)
    }

    @ViewBuilder
    private var controls: some View {
        HStack {
            #if os(tvOS)
            // Pas de barre du haut atteignable à la télécommande : le sélecteur passe
            // sur la ligne des actions (le bouton retour ferme la vue).
            seasonSwitcher
            #endif

            if isSelecting {
                Button(L10n.selectAll) {
                    // Les épisodes à venir ne se marquent pas : ils gardent leur coche actuelle.
                    selection.formUnion(viewModel.episodes.filter { !$0.isUpcoming }.map(\.id))
                }

                Spacer()

                Button(L10n.cancel, action: exitSelection)

                Button(ItemStrings.validate) {
                    let (toMark, toUnmark) = changes
                    exitSelection()
                    Task {
                        await viewModel.setWatched(toMark, watched: true)
                        await viewModel.setWatched(toUnmark, watched: false)
                    }
                }
                .buttonStyle(.borderedProminent)
                // SweetFin : le style système écrit en blanc, illisible sur un accent clair.
                .foregroundStyle(appearance.tokens.accent.overlayColor)
                .disabled(changes.toMark.isEmpty && changes.toUnmark.isEmpty)
            } else {
                Spacer()

                Button(ItemStrings.markAsWatched) {
                    // Comme le web : les épisodes déjà vus arrivent cochés. Les
                    // décocher les démarque — c'est le seul chemin pour ça.
                    selection = watchedIDs
                    isSelecting = true
                }
                .disabled(viewModel.episodes.isEmpty)
            }
        }
        .font(.subheadline)
    }

    private func move(by offset: Int) {
        guard let index = seasonIndex, viewModel.seasons.indices.contains(index + offset) else { return }

        Task { await viewModel.select(season: viewModel.seasons[index + offset].number) }
    }

    private func toggleSelection(_ episode: EpisodeRow) {
        if selection.contains(episode.id) {
            selection.remove(episode.id)
        } else {
            selection.insert(episode.id)
        }
    }

    /// Lit un épisode : la feuille se ferme et le lecteur s'ouvre tout de suite, la
    /// résolution se fait dedans.
    ///
    /// Parametres :
    /// - episode (EpisodeRow) : épisode touché
    private func play(_ episode: EpisodeRow) {
        onPlay(viewModel.playbackProvider(for: episode))
    }

    private func exitSelection() {
        isSelecting = false
        selection = []
    }
}

private struct EpisodeRowView: View {

    let episode: EpisodeRow
    let isSelecting: Bool
    let isSelected: Bool
    /// SweetFin : seul un épisode lisible ouvre le lecteur.
    let availability: EpisodeAvailability
    let toggleSelection: () -> Void
    let play: () -> Void
    /// SweetFin : ce qu'il faut proposer au téléchargement (appui long), `nil` = pas de menu.
    let download: EpisodeDownload?

    /// Durée au format de toute l'app (« 24 min », « 1 h 05 », comme l'en-tête de fiche).
    /// ❌ « 24m » en pastille sur la vignette : seul format de ce genre, et il occupait le
    /// coin de la coche « vu ».
    private var runtimeLabel: String? {
        guard let runtime = episode.runtime, runtime.components.seconds >= 60 else { return nil }
        return runtime.formatted(.hourMinuteAbbreviated)
    }

    /// « 2 juil. 2026 · 24 min » : date et durée sur une ligne.
    private var dateLine: String? {
        let date = episode.airDate.map { $0.formatted(date: .abbreviated, time: .omitted) }
        let parts = [date, runtimeLabel].compactMap(\.self)
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// Sorti mais non lisible : vignette en noir et blanc, titre atténué. Pas d'opacité,
    /// qui veut déjà dire « vu » ici ; un épisode à venir garde sa pastille de date.
    private var isGreyed: Bool {
        availability == .unavailable && !episode.isUpcoming
    }

    var body: some View {
        #if os(tvOS)
        // Seul un bouton reçoit le focus : un geste de tap serait hors d'atteinte.
        Button(action: handleTap) {
            content
                .padding(.horizontal, 20)
        }
        .buttonStyle(.card)
        .padding(.vertical, 10)
        #else
        content
            .contentShape(Rectangle())
            .onTapGesture(perform: handleTap)
            // SweetFin : appui long → télécharger, comme sur les affiches.
            .contextMenu {
                if let download, !isSelecting, !episode.isUpcoming {
                    DownloadButton(item: download.item, storageID: download.storageID, resolve: download.resolve)
                }
            }
        #endif
    }

    private var content: some View {
        HStack(alignment: .center, spacing: 12) {
            if isSelecting {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
            }

            thumbnail

            VStack(alignment: .leading, spacing: 3) {
                if let name = episode.name {
                    Text(name)
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .lineLimit(2)
                        .foregroundStyle(isGreyed ? .secondary : .primary)
                }

                // SweetFin : pas encore diffusé = un état, donc neutre (règle de
                // `Design.Palette`) ; l'icône calendrier le distingue. ❌ En couleur d'accent.
                if episode.isUpcoming, let airDate = episode.airDate {
                    Label(ItemStrings.upcoming(airDate.formatted(.dateTime.day().month())), systemImage: "calendar")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundStyle(.secondary)
                        .padding(.bottom, 2)
                } else if let dateLine {
                    // Distincte du synopsis par la graisse. ❌ Italique : seul de l'app.
                    Text(dateLine)
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundStyle(.secondary)
                        .padding(.bottom, 2)
                }

                if let overview = episode.overview {
                    Text(overview)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(3)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 12)
    }

    /// Hors mode sélection, un tap ouvre le lecteur, seulement pour un épisode lisible
    /// (`availability`) : jamais de lecteur ouvert pour rien. Un épisode à venir ne se
    /// lit ni ne se marque, mais marqué vu par erreur il doit pouvoir se décocher.
    private func handleTap() {
        if isSelecting {
            guard !episode.isUpcoming || episode.isWatched else { return }
            toggleSelection()
        } else {
            guard !episode.isUpcoming, availability == .playable else { return }
            play()
        }
    }

    /// Vu : vignette atténuée et coche dans son coin. Sur la vignette et non en bout
    /// de ligne, pour ne rien prendre à la largeur du synopsis.
    private var thumbnail: some View {
        FixedImage(source: episode.thumbnail, size: SeasonsLayout.thumbnail)
            .grayscale(isGreyed ? 1 : 0)
            .opacity(episode.isWatched && !isSelecting ? 0.6 : 1)
            // La coche de toutes les affiches, à sa place (bas à droite). ❌ Violette en haut.
            .overlay(alignment: .bottomTrailing) {
                if episode.isWatched, !isSelecting {
                    PlayedIndicator()
                        .frame(width: PlayedIndicator.posterSize, height: PlayedIndicator.posterSize)
                        .padding(3)
                        .accessibilityLabel(L10n.played)
                }
            }
            #if os(iOS)
            // SweetFin : disponible hors connexion.
            .overlay(alignment: .bottomLeading) {
                if let itemID = episode.jellyfinID, !isSelecting {
                    DownloadedBadge(itemID: itemID)
                }
            }
            #endif
    }
}

#if os(iOS)
/// SweetFin : pastille « disponible hors connexion » d'un épisode.
///
/// Seule à observer le gestionnaire de téléchargements : la feuille entière se
/// redessinait sinon à chaque pour-cent d'un téléchargement en cours.
private struct DownloadedBadge: View {

    @ObservedObject
    private var manager = Container.shared.downloadManager()

    let itemID: String

    private var isDownloaded: Bool {
        guard let userID = Container.shared.currentUserSession()?.user.id else { return false }
        return manager.state(of: itemID, userID: userID) == .done
    }

    var body: some View {
        if isDownloaded {
            // « Téléchargé » = un état : couleurs d'état, comme la coche « vu ».
            Image(systemName: "arrow.down.circle.fill")
                .font(.body)
                .symbolRenderingMode(.palette)
                .foregroundStyle(Design.Palette.onState, Design.Palette.state)
                .padding(4)
                .accessibilityLabel(DownloadStrings.downloaded)
        }
    }
}
#endif

/// Une image dans un cadre **fixe**, remplie et découpée.
///
/// ⚠️ Le cadre d'abord, l'image ensuite : avec `posterStyle` puis `.frame(width:)`,
/// une vignette au format inattendu (4:3 au lieu de 16:9) imposait sa propre taille
/// et débordait sous le texte voisin.
///
/// ⚠️ Le fond gris n'est dessiné que **sans image** (absente, en chargement, en
/// échec) : posé dessous, il dépassait d'un pixel sur les coins arrondis — un liseré
/// clair bien visible sur tvOS, où ce fond est un matériau translucide.
private struct FixedImage: View {

    static let cornerRadius: CGFloat = 8

    let source: ImageSource?
    let size: CGSize

    private var placeholder: some View {
        Rectangle().fill(.complexSecondary)
    }

    var body: some View {
        Group {
            if let source {
                ImageView(source)
                    .image { $0.aspectRatio(contentMode: .fill) }
                    .placeholder { _ in placeholder }
                    .failure { placeholder }
            } else {
                placeholder
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: Self.cornerRadius))
    }
}

/// SweetFin : un épisode à proposer au téléchargement (feuille des épisodes, « Télécharger
/// la suite »). Série connue par sa clé : `item` est l'épisode tel que la liste le connaît,
/// rangé sous `storageID`, et `resolve` demande au serveur l'item à télécharger.
struct EpisodeDownload: Identifiable {
    let item: BaseItemDto
    let storageID: String?
    let resolve: (() async throws -> BaseItemDto)?

    /// L'identifiant du téléchargement (état, dossier).
    var id: String {
        storageID ?? item.id ?? ""
    }

    /// Taille du fichier, connue seulement pour un épisode de la médiathèque.
    var size: Int? {
        item.mediaSources?.first?.size
    }
}

/// SweetFin : une saison de « Télécharger la suite » et ses épisodes proposés.
struct RemainingSeason {
    let number: Int
    var episodes: [EpisodeDownload]
}
