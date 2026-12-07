//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Foundation

// MARK: - Enveloppe

/// Enveloppe commune des réponses de liste d'EnhancedFin : `{ items, total }`.
///
/// Miroir du `ListResponse<T>` côté plugin. Les sept domaines de l'API sortent
/// sous cette forme.
struct EnhancedFinList<Item: Decodable>: Decodable {

    let items: [Item]
    let total: Int
}

// MARK: - Progression

/// Le prochain épisode à voir d'une série — `GET /me/next-up/{mediaKey}`.
struct EnhancedFinNextUp: Decodable {

    let season: Int
    let episode: Int
}

/// La position d'un épisode (ou d'un film : `0`/`0`) — `GET /me/progress/{mediaKey}`.
struct EnhancedFinProgress: Decodable {

    let season: Int
    let episode: Int
    let positionTicks: Int
    let durationTicks: Int

    /// Même règle que le plugin (`SqlIsWatched`) : durée inconnue, ou 90 % atteints.
    var isWatched: Bool {
        durationTicks <= 0 || Self.isFinished(positionTicks: positionTicks, durationTicks: durationTicks)
    }

    /// Vu à partir de 90 %, comme le plugin (`FinishedRatio`) et Jellyfin.
    ///
    /// Parametres :
    /// - positionTicks (Int) : position atteinte
    /// - durationTicks (Int) : durée ; inconnue (0) = pas vu
    ///
    /// Output :
    /// - isFinished (Bool) : vrai si 90 % sont atteints
    static func isFinished(positionTicks: Int, durationTicks: Int) -> Bool {
        durationTicks > 0 && Double(positionTicks) >= Double(durationTicks) * 0.9
    }
}

// MARK: - Notes

/// Une note, telle que renvoyée par `GET /me/ratings`.
///
/// Les noms de propriétés reproduisent **exactement** le fil : le plugin
/// sérialise avec `PropertyNamingPolicy = null`, donc pas de conversion de casse
/// à espérer d'un côté ni de l'autre.
///
/// `ratedAt` reste une `String` plutôt qu'une `Date` volontairement : une date
/// au format inattendu ferait échouer le décodage de **toute la liste**, alors
/// qu'ici elle ne casse que l'affichage d'un item.
struct EnhancedFinRating: Decodable, Hashable, Identifiable {

    let mediaKey: String
    let score: Int
    let ratedAt: String
    let title: String
    let year: Int?
    let posterUrl: String?

    /// Sert à la fiche : sans image de fond, `ItemView` retombe sur son en-tête
    /// simple avant même que l'enrichissement ait eu lieu.
    let backdropUrl: String?
    let inLibrary: Bool
    let jellyfinId: String?

    var id: String { mediaKey }
}

/// Un média vu mais pas encore noté — `GET /me/ratings/pending`.
///
/// Forme distincte d'``EnhancedFinRating`` : côté serveur les deux routes ne
/// renvoient pas les mêmes champs, et on décrit le fil tel qu'il est.
struct EnhancedFinPendingRating: Decodable, Hashable, Identifiable {

    let mediaKey: String
    let mediaType: String
    let title: String
    let year: Int?
    let posterUrl: String?
    let backdropUrl: String?
    let watchedEpisodes: Int
    let lastWatchedAt: String
    let inLibrary: Bool
    let jellyfinId: String?

    var id: String { mediaKey }
}

/// Les trois seules valeurs acceptées par `PUT /me/ratings/{mediaKey}`.
///
/// Le serveur renvoie `400` pour toute autre valeur : ce type rend l'erreur
/// impossible à commettre depuis l'app.
enum EnhancedFinScore: Int, CaseIterable, Hashable {

    case disliked = -1
    case liked = 1
    case loved = 2
}

// MARK: - Watchlist

/// Une entrée de watchlist — `GET /me/watchlist`.
struct EnhancedFinWatchlistItem: Decodable, Hashable, Identifiable {

    let mediaKey: String
    let addedAt: String
    let mediaType: String
    let title: String
    let year: Int?
    let posterUrl: String?
    let backdropUrl: String?
    /// Ma note sur ce média, s'il est déjà noté.
    let rating: Int?
    let inLibrary: Bool
    let jellyfinId: String?

    /// Identifiants de genre TMDB, qui permettent de répartir la watchlist en
    /// catégories sans la redemander au serveur.
    ///
    /// Optionnel bien que le serveur l'émette toujours : le rendre obligatoire
    /// ferait échouer le décodage de **toute la liste** le jour où il cesserait de
    /// l'émettre, alors qu'ici son absence ne coûte qu'un classement par défaut.
    let genreIds: [Int]?

    var id: String { mediaKey }
}

// MARK: - Recherche

/// Un résultat de `GET /search`.
///
/// Les trois origines (référentiel local, TMDB, bibliothèque seule) partagent ce
/// type ; les champs propres à TMDB sont donc optionnels.
struct EnhancedFinSearchItem: Decodable, Hashable, Identifiable {

    let mediaKey: String
    let mediaType: String
    /// Optionnel bien que le serveur l'émette toujours : personne ne le lit côté
    /// app, et le rendre obligatoire ferait échouer le décodage de **toute la
    /// liste** le jour où le serveur cesserait de l'émettre.
    let tmdbId: Int?
    let title: String
    let originalTitle: String?
    let year: Int?
    let releaseDate: String?
    let overview: String?
    let posterUrl: String?
    let backdropUrl: String?
    let genreIds: [Int]?

    /// Le fichier est sur ce serveur, donc lisible immédiatement.
    let inLibrary: Bool
    let jellyfinId: String?

    let me: EnhancedFinSearchItemMe

    var id: String { mediaKey }
}

/// Mon état sur un résultat de recherche.
struct EnhancedFinSearchItemMe: Decodable, Hashable {

    let rating: Int?
    let inWatchlist: Bool
    let following: Bool
}

/// Les deux seuls types de média manipulés par l'API.
///
/// Le préfixe de `mediaKey` n'est pas décoratif : TMDB a des espaces d'ID
/// séparés, donc `movie:550` et `tv:550` désignent deux œuvres sans rapport.
enum EnhancedFinMediaType: String, CaseIterable, Hashable {

    case movie
    case tv

    /// Type déduit du préfixe d'une clé média.
    ///
    /// Toutes les routes ne renvoient pas `mediaType` — `GET /me/ratings` ne le
    /// porte pas — alors que la clé, elle, est toujours là et commence par le type.
    /// La déduire ici évite de répéter le test de préfixe à chaque point d'usage,
    /// et faisait qu'une série notée s'affichait avec l'icône « film ».
    ///
    /// Parametres :
    /// - mediaKey (String) : clé au format `'{movie|tv}:{tmdb_id}'`
    init?(mediaKey: String) {
        guard let prefix = mediaKey.split(separator: ":", maxSplits: 1).first,
              let type = EnhancedFinMediaType(rawValue: String(prefix))
        else { return nil }

        self = type
    }

    /// Symbole SF de ce type, celui qu'utilisent les tuiles sans affiche.
    var systemImage: String {
        switch self {
        case .movie: "film"
        case .tv: "tv"
        }
    }
}

// MARK: - Tendances

/// Les quatre vues du classement TMDB de la semaine.
///
/// ``all`` est le défaut, comme sur le front web : c'est la seule qui ordonne films
/// et séries **entre eux**, le classement étant commun. Les trois autres sont des
/// découpes de ce même classement, appliquées côté serveur.
enum EnhancedFinTrendingFilter: String, CaseIterable, Identifiable, Hashable {

    case all
    case movie
    case tv
    /// Série d'animation. Un film d'animation reste dans ``movie`` — c'est la règle
    /// du front web, et celle que les gens ont en tête.
    case anime

    var id: String { rawValue }
}

/// Une page de tendances — `GET /trending`.
///
/// Pas de `total` : le classement n'a pas de cardinalité connue, et ``nextCursor``
/// porte la seule information utile. Absent, il n'y a plus rien à charger.
///
/// ⚠️ ``nextCursor`` désigne une **page TMDB**, pas un rang. Le serveur en consomme
/// parfois plusieurs pour remplir un filtre rare, d'où des sauts de cinq d'un appel
/// à l'autre. Le renvoyer tel quel est la seule façon de reprendre au bon endroit.
struct EnhancedFinTrendingPage: Decodable {

    let items: [EnhancedFinSearchItem]
    let nextCursor: Int?
    /// `false` quand l'admin a désactivé les tendances ; absent (plugin plus ancien) :
    /// activées.
    let enabled: Bool?
}

// MARK: - Suivis

/// Un média suivi — `GET /me/follows`.
///
/// Suivre un média fait entrer ses sorties au calendrier. La liste n'avait jusqu'ici
/// aucun écran : on pouvait suivre depuis une fiche, mais pas voir ce qu'on suivait.
struct EnhancedFinFollow: Decodable, Hashable, Identifiable {

    let mediaKey: String
    let addedAt: String
    let mediaType: String
    let title: String
    let year: Int?
    let posterUrl: String?

    /// Prochaine diffusion connue, au format `AAAA-MM-JJ`.
    ///
    /// ⚠️ **Nulle** pour une série terminée, ou dont la suite n'est pas encore
    /// annoncée — ce qui est fréquent. Le dire explicitement vaut mieux qu'une ligne
    /// qui semble incomplète.
    let nextAirDate: String?

    /// Le fichier est sur ce serveur : la fiche native est ouvrable.
    ///
    /// Rendus depuis la correction de `GET /me/follows` côté plugin — c'était la
    /// seule route de liste à ne pas les porter.
    let inLibrary: Bool
    let jellyfinId: String?

    var id: String { mediaKey }
}

// MARK: - Reprise

/// Une lecture en cours — `GET /me/continue-watching`.
///
/// ⚠️ **Cette route ne voit PAS ce que Jellyfin sait.** Elle lit la table `playback`
/// du plugin (`PUT /me/progress`), pas l'historique Jellyfin. La reprise des items du
/// serveur vient, elle, des routes Jellyfin natives.
///
/// C'est pour ça que l'Accueil fusionne trois sources plutôt qu'une, et que la
/// fusion déduplique par identifiant TMDB : un même média peut être en cours des
/// deux côtés, avec des identifiants qui n'ont aucun rapport entre eux.
struct EnhancedFinContinueWatching: Decodable, Hashable, Identifiable {

    let mediaKey: String
    let mediaType: String
    let title: String
    let year: Int?
    let posterUrl: String?
    let backdropUrl: String?

    /// Logo de la série ou du film, posé sur la tuile. Absent sur un serveur plus ancien
    /// ou quand TMDB n'en a pas : la tuile affiche alors le nom.
    let logoUrl: String?

    /// `0` pour un film : le serveur range les films en `season 0, episode 0`.
    let season: Int
    let episode: Int

    let positionTicks: Int
    let durationTicks: Int

    /// Avancement, déjà calculé et arrondi par le serveur. Absent quand la durée
    /// est inconnue — on ne peut alors pas dessiner de barre de progression.
    let progress: Double?

    /// Dernière activité, ISO-8601. Reste une `String` : une date au format
    /// inattendu ferait échouer le décodage de **toute** la liste.
    let updatedAt: String

    /// Épisode seulement : son nom (TMDB). Absent sur un serveur plus ancien.
    let episodeName: String?

    var id: String { mediaKey }
}

// MARK: - Masquage

/// Un item masqué de « Continuer de regarder » — `GET /me/hidden`.
///
/// Le plugin filtre lui-même ses reprises ; les reprises Jellyfin, elles, sont
/// filtrées par `ContinueWatchingLibrary`.
struct EnhancedFinHiddenItem: Decodable {

    let mediaKey: String

    /// ISO 8601, avec ou sans fraction de seconde selon l'origine de la ligne.
    let hiddenAt: String
}

// MARK: - Calendrier

/// Réponse de `GET /me/calendar`.
///
/// Les sorties sont **déjà regroupées par jour et triées** par le serveur : le front
/// JS faisait ce travail lui-même, et il aurait fallu le réécrire en Swift puis une
/// troisième fois pour tvOS.
struct EnhancedFinCalendar: Decodable {

    let days: [EnhancedFinCalendarDay]
}

/// Les sorties d'un jour.
struct EnhancedFinCalendarDay: Decodable, Hashable, Identifiable {

    /// Jour au format `AAAA-MM-JJ`, tel que le serveur l'émet.
    let date: String

    let releases: [EnhancedFinRelease]

    var id: String { date }
}

/// Une sortie : un épisode, ou un film le jour de sa sortie.
struct EnhancedFinRelease: Decodable, Hashable, Identifiable {

    let mediaKey: String
    let mediaType: String

    /// ⚠️ Valent **0 pour un film** : le serveur stocke sa sortie en saison 0 /
    /// épisode 0, pour que le calendrier n'ait pas à distinguer les deux. Ne jamais
    /// formater « S0E00 » — tester ``mediaType`` d'abord.
    let season: Int
    let episode: Int

    /// Nul pour un film, dont ``title`` porte déjà le nom.
    let episodeName: String?

    let title: String
    let posterUrl: String?
    let inLibrary: Bool
    let jellyfinId: String?

    /// ⚠️ La clé média ne suffit pas : une série sort souvent plusieurs épisodes le
    /// même jour, et deux identifiants identiques feraient disparaître des lignes
    /// d'un `ForEach`.
    var id: String { "\(mediaKey)|\(season)|\(episode)" }
}

// MARK: - Fiche média

/// Réponse de `GET media/{mediaKey}/playable` : le média est-il lisible sur le
/// serveur, et quel item Jellyfin lancer. `itemId` est absent quand rien n'est
/// lisible — optionnel donc, sans quoi chaque réponse négative échouerait au décodage.
struct EnhancedFinPlayable: Decodable, Hashable {

    let playable: Bool
    let itemId: String?
}

/// Réponse de `GET /media/{mediaKey}/seasons/{season}/playable` : seuls les épisodes
/// lisibles y figurent. `itemId` facultatif : sinon,
/// la route de l'épisode le donne.
struct EnhancedFinPlayableSeason: Decodable, Hashable {

    struct Episode: Decodable, Hashable {

        let episode: Int
        let itemId: String?
    }

    let season: Int
    let episodes: [Episode]
}

/// Réponse de `GET /media/{mediaKey}`.
///
/// `genres` porte les **identifiants TMDB numériques**, `genreNames` les libellés,
/// que le serveur résout désormais depuis son référentiel. Les deux listes sortent
/// dans le même ordre, celui de `genre_id` — c'est `genreNames` qu'on affiche,
/// `genres` restant pour le front JS historique.
struct EnhancedFinMedia: Decodable, Hashable {

    let mediaKey: String
    let mediaType: String
    let tmdbId: Int
    let title: String
    let year: Int?
    let posterUrl: String?
    let backdropUrl: String?
    let logoUrl: String?
    let genres: [Int]?

    /// Noms des genres, résolus par le serveur depuis son référentiel TMDB.
    ///
    /// Peut être plus courte que ``genres`` : un genre dont le nom n'a jamais été
    /// vu est écarté plutôt que rendu comme un trou. L'ordre, lui, est le même.
    let genreNames: [String]?

    /// Note TMDB sur 10. Absente quand personne n'a voté : le serveur ne stocke
    /// pas un 0 qui se lirait comme un mauvais film.
    let voteAverage: Double?

    let me: EnhancedFinMediaMe
    let detail: EnhancedFinMediaDetail?

    /// Notes Rotten Tomatoes, seulement avec `?detail=true`. Absentes si le plugin
    /// n'a pas de clé MDBList ou si MDBList ne connaît pas le média.
    let scores: EnhancedFinScores?

    /// Film ou série, seulement si Seerr a répondu.
    let seerr: EnhancedFinSeerr?

    /// Série en cours ou terminée selon TMDB, seulement avec `?detail=true`. Absent pour
    /// un film, un statut que TMDB ne donne pas, ou un plugin plus ancien.
    let seriesStatus: EnhancedFinSeriesStatus?

    /// SweetFin : « Demander sur Seerr » a un sens pour ce média.
    ///
    /// `isNative` : la fiche est un item du serveur, pas une fiche de découverte. Le
    /// média est donc déjà là, quoi qu'en dise Seerr, qui ne connaît que ce que sa
    /// synchro a vu (média ajouté hors Seerr, synchro en retard) :
    ///
    /// - film natif : jamais ;
    /// - série native : seulement s'il lui manque des saisons selon Seerr ;
    /// - série de découverte : tant qu'elle n'est pas entièrement disponible — la
    ///   fenêtre de demande grise ensuite, saison par saison, le déjà demandé ;
    /// - film de découverte : seulement s'il n'est ni demandé, ni en cours, ni disponible.
    ///
    /// Faux si Seerr n'a pas répondu (serveur sans Seerr) : pas de proposition à tort.
    func canRequestOnSeerr(isNative: Bool) -> Bool {
        guard let seerr else { return false }

        if mediaType == EnhancedFinMediaType.tv.rawValue {
            return isNative
                ? seerr.status == .partiallyAvailable
                : seerr.status != .available
        }

        return !isNative && (seerr.status ?? .unknown) == .unknown
    }
}

/// Disponibilité d'un média selon Seerr (`mediaInfo.status`).
///
/// Une valeur inconnue (Jellyseerr ajoute « blacklisté », « supprimé »…) se lit
/// ``unknown`` : un statut nouveau ne doit pas faire échouer le décodage de la fiche.
enum SeerrStatus: Int, Decodable {

    /// Jamais demandé.
    case unknown = 1
    /// Demandé, en attente d'approbation.
    case pending = 2
    /// Approuvé, en cours de téléchargement.
    case processing = 3
    case partiallyAvailable = 4
    case available = 5

    init(from decoder: any Decoder) throws {
        self = try Self(rawValue: decoder.singleValueContainer().decode(Int.self)) ?? .unknown
    }
}

/// État d'une série selon TMDB, réduit par le plugin (annulée = terminée).
///
/// Une valeur inconnue se lit ``other`` : un statut nouveau ne doit pas faire échouer
/// le décodage de la fiche.
enum EnhancedFinSeriesStatus: String, Decodable {

    case airing
    case ended
    case other

    init(from decoder: any Decoder) throws {
        self = try Self(rawValue: decoder.singleValueContainer().decode(String.self)) ?? .other
    }
}

struct EnhancedFinSeerr: Decodable, Hashable {

    /// Nul : Seerr ne suit pas le média.
    let status: SeerrStatus?
}

/// Statut Seerr détaillé — `GET /seerr/{mediaKey}` : de quoi remplir la fenêtre de
/// demande.
struct EnhancedFinSeerrDetail: Decodable {

    let status: SeerrStatus?
    /// Vide pour un film. Sans les spéciaux (saison 0), que Seerr ne demande pas.
    let seasons: [EnhancedFinSeerrSeason]
}

struct EnhancedFinSeerrSeason: Decodable, Identifiable {

    let number: Int
    let name: String?
    let episodeCount: Int
    /// `AAAA-MM-JJ`.
    let airDate: String?
    let status: SeerrStatus

    var id: Int { number }

    /// Déjà disponible, en attente ou en cours : rien à demander.
    var isLocked: Bool {
        status != .unknown
    }
}

/// Notes Rotten Tomatoes d'un média, en pourcentage.
struct EnhancedFinScores: Decodable, Hashable {

    /// Tomatometer : la critique.
    let rtCritics: Int?

    /// Popcornmeter : le public.
    let rtAudience: Int?
}

/// Mon état sur un média.
struct EnhancedFinMediaMe: Decodable, Hashable {

    let rating: Int?
    let inWatchlist: Bool
    let following: Bool
    let hidden: Bool

    /// Dernière progression connue. Pour un film, dit s'il est vu.
    let progress: EnhancedFinMediaProgress?
}

/// Dernière progression sur un média, telle que `GET /media` la rend.
struct EnhancedFinMediaProgress: Decodable, Hashable {

    /// Calculé par le serveur (`SqlIsWatched`) : ne pas le redéduire des ticks.
    let watched: Bool?
}

// MARK: - Saisons et épisodes (fiche de découverte)

/// Une saison, telle que `GET /media/{key}/seasons` la rend.
struct EnhancedFinSeason: Decodable, Hashable {

    let number: Int
    let name: String?

    /// Son nom, à défaut « Saison N ».
    var displayName: String {
        name ?? "\(L10n.season) \(number)"
    }
    let episodeCount: Int?
    let posterUrl: String?

    /// Épisodes que j'ai marqués vus dans cette saison.
    let watchedCount: Int?

    /// Année du premier épisode.
    let year: Int?

    /// Saison du prochain épisode annoncé, déjà commencée.
    let airing: Bool?

    /// Épisodes déjà sortis (heure exacte pour la saison en cours).
    let airedCount: Int?
}

struct EnhancedFinSeasons: Decodable {

    let items: [EnhancedFinSeason]
}

/// Les épisodes d'une saison, `GET /media/{key}/seasons/{n}`.
struct EnhancedFinSeasonDetail: Decodable {

    let number: Int
    let name: String?
    let episodes: [EnhancedFinEpisode]
}

struct EnhancedFinEpisode: Decodable, Hashable {

    let number: Int
    let name: String?
    let overview: String?
    let stillUrl: String?

    /// `AAAA-MM-JJ`.
    let airDate: String?

    /// En minutes.
    let runtime: Int?
    let watched: Bool?

    /// Déjà diffusé : date connue et passée (le jour même compte). Sans date (« à
    /// annoncer »), pas encore.
    var isAired: Bool {
        airDate.flatMap(DateFormatter.calendarDay.date(from:)).map { $0 <= .now } ?? false
    }
}

/// Champs disponibles seulement avec `?detail=true`.
///
/// Tous facultatifs : un média peuplé paresseusement depuis TMDB n'a souvent que
/// son synopsis, le casting n'étant renseigné que par la migration ou un
/// rafraîchissement.
struct EnhancedFinMediaDetail: Decodable, Hashable {

    let overview: String?

    /// Les vingt premiers rôles, dans l'ordre d'affiche de TMDB.
    let cast: [EnhancedFinCastMember]?

    /// Date de sortie d'un film, ou de première diffusion d'une série, `AAAA-MM-JJ`.
    let releaseDate: String?

    /// Réalisation d'un film, ou créateurs d'une série, déjà joints (« A, B »).
    let directors: String?

    /// Durée d'un film en minutes, absente pour une série ou si TMDB ne la connaît pas.
    let runtime: Int?

    private enum CodingKeys: String, CodingKey {
        case overview
        case cast
        case releaseDate
        case directors
        case runtime
    }

    /// Décodage écrit à la main pour **isoler** le casting.
    ///
    /// Le serveur filtre désormais les castings hérités de l'ancien plugin, mais on
    /// ne veut pas que ce filtre soit la seule protection : un casting illisible ne
    /// doit jamais faire tomber son parent. Décodé par l'init synthétisé, un seul
    /// `id` en chaîne faisait échouer ``EnhancedFinMediaDetail``, donc
    /// ``EnhancedFinMedia`` en entier — la fiche perdait logo, image de fond,
    /// genres, note et synopsis, sans aucun message.
    ///
    /// `try?` ici et pas ailleurs : c'est le seul champ dont l'absence est
    /// préférable à l'échec.
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        overview = try container.decodeIfPresent(String.self, forKey: .overview)
        cast = try? container.decodeIfPresent([EnhancedFinCastMember].self, forKey: .cast)
        releaseDate = try container.decodeIfPresent(String.self, forKey: .releaseDate)
        directors = try container.decodeIfPresent(String.self, forKey: .directors)
        // Même isolement que le casting : une durée illisible ne coûte que la durée.
        runtime = (try? container.decodeIfPresent(Int.self, forKey: .runtime)) ?? nil
    }
}

/// Un rôle du casting.
struct EnhancedFinCastMember: Decodable, Hashable, Identifiable {

    let id: Int
    let name: String?
    let character: String?
    let profileUrl: String?
}

// MARK: - Personne

/// Une personne et sa filmographie complète — `GET /person/{tmdbId}`.
///
/// Rien n'est stocké côté serveur : la réponse est construite à la demande depuis
/// TMDB, enrichie de ce que porte la bibliothèque et de mon état.
struct EnhancedFinPerson: Decodable, Hashable {

    let tmdbId: Int
    let name: String
    let profileUrl: String?
    let biography: String?

    /// Dates au format `AAAA-MM-JJ`, telles que TMDB les rend.
    let birthday: String?
    let deathday: String?
    let placeOfBirth: String?

    let credits: [EnhancedFinPersonCredit]
    let total: Int
}

/// Un média auquel la personne a participé.
struct EnhancedFinPersonCredit: Decodable, Hashable, Identifiable, EnhancedFinPosterItem {

    let mediaKey: String
    let mediaType: String
    let title: String
    let year: Int?
    let posterUrl: String?

    /// Le personnage joué, ou le poste occupé pour l'équipe technique.
    let role: String?

    let inLibrary: Bool
    let jellyfinId: String?
    let rating: Int?

    /// Score TMDB. Renvoyé par le serveur pour que le tri par popularité se fasse
    /// sur la donnée réelle, sans nouvel appel.
    let popularity: Double

    var id: String { mediaKey }

    var posterRatingScore: Int? { rating }

    /// Le rôle prime sur l'année : sur une filmographie, savoir *ce qu'il y jouait*
    /// est plus utile que la date, déjà donnée par l'ordre chronologique.
    var subtitle: String? { role.map(ItemStrings.localizedRole) ?? year.map(String.init) }
}

// MARK: - SyncPlay

/// Un compte de `GET syncplay/invitable` : la photo se demande à Jellyfin par l'identifiant.
struct SyncPlayInvitableUser: Decodable {
    let id: String
    let name: String
}

// MARK: - Erreurs

/// Erreur renvoyée par le plugin.
///
/// `status` vient toujours de la réponse HTTP ; `title` et `detail` du corps
/// `ProblemDetails` (RFC 7807) quand le serveur en fournit un — ce qui est le cas
/// de toutes les erreurs métier, via le helper `problem()` du controller de base.
struct EnhancedFinProblem: Error, Hashable, LocalizedError {

    let status: Int
    let title: String?
    let detail: String?

    /// Ce que verra l'utilisateur. Le `detail` du serveur est déjà rédigé pour
    /// être lisible (« score doit valoir -1, 1 ou 2 »), autant s'en servir.
    var errorDescription: String? {
        detail ?? title ?? "EnhancedFin: HTTP \(status)"
    }

    /// Corps `ProblemDetails`, décodé séparément : tous ses champs sont
    /// facultatifs, donc il ne peut pas servir de type d'erreur à lui seul —
    /// un JSON quelconque s'y décoderait avec des `nil` partout.
    struct Body: Decodable {
        let title: String?
        let detail: String?
    }

    init(status: Int, body: Body? = nil) {
        self.status = status
        self.title = body?.title
        self.detail = body?.detail
    }
}
