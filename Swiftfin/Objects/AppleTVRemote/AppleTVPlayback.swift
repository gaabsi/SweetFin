//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import FactoryKit
import Foundation
import JellyfinAPI

/// SweetFin : « Lire sur <nom de l'Apple TV> ». Réveille l'Apple TV et y ouvre SweetFin (Companion), attend
/// sa session Jellyfin, puis lui envoie « Lire » avec la reprise : l'Apple TV lit avec son
/// propre lecteur, tous formats. Avancement et erreurs en toast (appelé depuis un menu, qui
/// se ferme aussitôt).
@MainActor
enum AppleTVPlayback {

    enum Failure: LocalizedError {
        case otherAccount(device: String, user: String)
        case noSession(device: String)

        var errorDescription: String? {
            switch self {
            case let .otherAccount(device, user):
                String(format: SettingsStrings.appleTVOtherAccount, device, user)
            case let .noSession(device):
                String(format: SettingsStrings.appleTVNoSession, device)
            }
        }
    }

    /// Nom de client annoncé à Jellyfin par SweetFin sur Apple TV (`swiftfinConfiguration`).
    private static let tvClientName = "SweetFin tvOS"

    /// Délai maximal entre le réveil et l'apparition de la session (mesuré : 3-6 s).
    private static let sessionTimeout: Duration = .seconds(15)

    /// Un « Lire sur… » à la fois : un second tap pendant le premier est ignoré.
    private static var isPlaying = false

    /// Lance sur l'Apple TV ce que le lecteur lancerait, en affichant l'avancement.
    ///
    /// L'item est résolu comme par le bouton Lire (`MediaPlayerItemProvider`), en parallèle du
    /// réveil : version et reprise identiques.
    ///
    /// Paramètres :
    /// - resolve (() async -> MediaPlayerItemProvider?) : ce que lancerait le bouton Lire (nil
    ///   si rien n'est lisible)
    /// - device (AppleTVDevice) : une Apple TV appairée
    /// - toast (ToastProxy) : affichage de l'avancement et des erreurs
    static func play(
        _ resolve: @escaping () async -> MediaPlayerItemProvider?,
        on device: AppleTVDevice,
        toast: ToastProxy
    ) async {
        guard !isPlaying else { return }
        isPlaying = true
        defer { isPlaying = false }

        do {
            toast.present(String(format: SettingsStrings.wakingAppleTV, device.name), systemName: "appletv", duration: .untilReplaced)
            async let playable = playableItem(resolve)
            try await AppleTVRemote.shared.wakeAndLaunchSweetFin(on: device)

            toast.present(SettingsStrings.startingPlayback, systemName: "appletv", duration: .untilReplaced)
            let sessionID = try await waitForTVSession(of: device)
            try await sendPlay(try await playable, to: sessionID)

            toast.present(String(format: SettingsStrings.playingOn, device.name), systemName: "appletv.fill")
        } catch {
            toast.present(error.localizedDescription, systemName: "exclamationmark.triangle", duration: .long)
        }
    }

    /// Attend la session SweetFin de l'Apple TV qui peut recevoir une commande.
    ///
    /// ⚠️ Pas de filtre sur la date d'activité : une app déjà ouverte, ramenée au premier plan
    /// par le réveil, ne fait aucune requête (keepalive de socket seulement) et Jellyfin garde
    /// sa date d'avant ; une session vivante était rejetée. `isSupportsRemoteControl` suffit :
    /// Jellyfin le repasse à faux quand la socket se ferme.
    ///
    /// Une session d'un autre compte (visible pour un admin seulement) arrête tout de suite :
    /// la lecture (reprise, « vu ») irait sur le compte de quelqu'un d'autre.
    ///
    /// Paramètres :
    /// - device (AppleTVDevice) : l'Apple TV réveillée (nom d'appareil, message d'erreur)
    ///
    /// Output :
    /// - sessionID (String) : identifiant de la session Jellyfin à commander
    private static func waitForTVSession(of device: AppleTVDevice) async throws -> String {
        guard let userSession = Container.shared.currentUserSession() else { throw AppleTVRemote.Failure.unreachable }
        let parameters = Paths.GetSessionsParameters(controllableByUserID: userSession.user.id)
        let deadline = ContinuousClock.now + sessionTimeout

        while ContinuousClock.now < deadline {
            let sessions = try await userSession.client.send(Paths.getSessions(parameters: parameters)).value
                .filter { $0.client == tvClientName && $0.isSupportsRemoteControl == true }
            let mine = sessions.filter { $0.userID == userSession.user.id }

            if let session = bestMatch(in: mine, for: device), let id = session.id {
                return id
            }
            if let other = sessions.first {
                throw Failure.otherAccount(device: device.name, user: other.userName ?? "?")
            }
            try await Task.sleep(for: .seconds(1))
        }
        throw Failure.noSession(device: device.name)
    }

    /// La session de cette Apple TV parmi celles de l'utilisateur : même nom d'appareil (le
    /// client l'envoie sans accents, `swiftfinConfiguration`), sinon la plus récente.
    ///
    /// Paramètres :
    /// - sessions ([SessionInfoDto]) : sessions SweetFin tvOS de l'utilisateur
    /// - device (AppleTVDevice) : l'Apple TV réveillée
    ///
    /// Output :
    /// - session (SessionInfoDto?) : la session à commander, nil s'il n'y en a pas
    private static func bestMatch(in sessions: [SessionInfoDto], for device: AppleTVDevice) -> SessionInfoDto? {
        let name = device.name.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
        let named = sessions.first {
            $0.deviceName?.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil) == name
        }
        return named ?? sessions.max { ($0.lastActivityDate ?? .distantPast) < ($1.lastActivityDate ?? .distantPast) }
    }

    /// L'item réellement lisible et sa version, tels que le lecteur les obtiendrait.
    ///
    /// Paramètres :
    /// - resolve (() async -> MediaPlayerItemProvider?) : ce que lancerait le bouton Lire
    ///
    /// Output :
    /// - item (MediaPlayerItem) : l'item lisible, sa version et sa position de reprise
    private static func playableItem(_ resolve: () async -> MediaPlayerItemProvider?) async throws -> MediaPlayerItem {
        guard let provider = await resolve() else { throw ErrorMessage(PlayerStrings.nothingToPlay) }
        return try await provider()
    }

    /// Fait lire l'item à la session de l'Apple TV, à la position de reprise.
    ///
    /// Commande générale `PlayMediaSource` : elle porte la version et la position de reprise.
    ///
    /// Paramètres :
    /// - playable (MediaPlayerItem) : l'item lisible et sa version
    /// - sessionID (String) : session Jellyfin de l'Apple TV
    private static func sendPlay(_ playable: MediaPlayerItem, to sessionID: String) async throws {
        guard let userSession = Container.shared.currentUserSession(), let itemID = playable.baseItem.id else { return }
        var arguments = ["ItemId": itemID]
        arguments["MediaSourceId"] = playable.mediaSource.id
        arguments["StartPositionTicks"] = playable.baseItem.userData?.playbackPositionTicks.map(String.init)

        let command = GeneralCommand(arguments: arguments, name: .playMediaSource)
        _ = try await userSession.client.send(Paths.sendFullGeneralCommand(sessionID: sessionID, command))
    }
}
