//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Defaults
import FactoryKit
import SwiftUI

/// SweetFin : propose la mise à jour quand l'App Store publie une version plus récente.
///
/// Demande à Apple la version publiée (`itunes.apple.com/lookup`, par identifiant d'app :
/// rien sur l'utilisateur n'est envoyé). Conseillée seulement : « Plus tard » la fait taire
/// 24 h, comme « Mettre à jour » (si l'on revient sans avoir mis à jour). Jamais pendant une
/// lecture, jamais avant l'Accueil, jamais dans la session où l'app demande la permission des
/// notifications (une demande à la fois). iOS seulement : Apple ne renvoie pas la version
/// tvOS, et l'Apple TV met ses apps à jour toute seule par défaut.
@MainActor
final class AppUpdateCheck: ObservableObject {

    /// Une version publiée sur l'App Store, telle que la renvoie Apple.
    struct StoreRelease: Decodable, Equatable {
        let version: String
        let trackViewUrl: URL
        let minimumOsVersion: String
    }

    private struct LookupResponse: Decodable {
        let results: [StoreRelease]
    }

    static let shared = AppUpdateCheck()

    /// La version à proposer, nil s'il n'y a rien à proposer.
    @Published
    private(set) var available: StoreRelease?

    /// Écart minimal entre deux demandes à Apple : le lancement et chaque retour au premier
    /// plan vérifient, mais un va-et-vient entre apps ne relance pas la requête.
    private static let minimumInterval: TimeInterval = 3600

    /// Silence après « Plus tard ».
    private static let postponeInterval: TimeInterval = 24 * 3600

    private var lastCheck: Date = .distantPast

    /// Demande à Apple la version publiée et la propose si elle est plus récente.
    func check() async {
        await LaunchSplash.shared.homeShown()
        guard !PushNotifications.shared.isAskingPermission,
              !Container.shared.userSessionManager().hasActivePlayback else { return }
        guard Date.now.timeIntervalSince(lastCheck) > Self.minimumInterval else { return }
        lastCheck = .now

        guard let release = try? await Self.storeRelease(), Self.shouldPropose(release) else { return }
        available = release
    }

    /// « Plus tard » ou « Mettre à jour » : plus de proposition pendant 24 h.
    func postpone() {
        Defaults[.updatePostponedAt] = .now
        available = nil
    }

    /// Ferme la proposition sans rien retenir (fermée par le système).
    func close() {
        available = nil
    }

    /// La version publiée sur l'App Store du pays de l'appareil.
    ///
    /// Output :
    /// - release (StoreRelease) : version, lien de la fiche et iOS minimal
    private static func storeRelease() async throws -> StoreRelease {
        var components = URLComponents(string: "https://itunes.apple.com/lookup")!
        components.queryItems = [
            URLQueryItem(name: "bundleId", value: Bundle.main.bundleIdentifier),
            URLQueryItem(name: "country", value: Locale.current.region?.identifier),
        ]
        // Sans cache : la réponse doit changer le jour d'une sortie.
        let request = URLRequest(url: components.url!, cachePolicy: .reloadIgnoringLocalCacheData)
        let (data, _) = try await URLSession.shared.data(for: request)

        guard let release = try JSONDecoder().decode(LookupResponse.self, from: data).results.first else {
            throw URLError(.resourceUnavailable)
        }
        return release
    }

    /// Vrai si la version publiée est plus récente, pas reportée depuis moins de 24 h, et
    /// installable sur cet iOS.
    ///
    /// Paramètres :
    /// - release (StoreRelease) : la version publiée
    ///
    /// Output :
    /// - shouldPropose (Bool) : vrai s'il faut proposer la mise à jour
    private static func shouldPropose(_ release: StoreRelease) -> Bool {
        guard let current = UIApplication.appVersion else { return false }
        return isNewer(release.version, than: current)
            && Date.now.timeIntervalSince(Defaults[.updatePostponedAt]) > postponeInterval
            && !isNewer(release.minimumOsVersion, than: UIDevice.current.systemVersion)
    }

    /// Compare deux versions chiffre par chiffre, les chiffres absents valant 0
    /// (`1.3` > `1.2.1`, `1.10` > `1.9`, `1.2` = `1.2.0`).
    ///
    /// Paramètres :
    /// - version (String) : la version à tester
    /// - other (String) : la version de référence
    ///
    /// Output :
    /// - isNewer (Bool) : vrai si `version` est strictement plus récente
    private static func isNewer(_ version: String, than other: String) -> Bool {
        let lhs = version.split(separator: ".").map { Int($0) ?? 0 }
        let rhs = other.split(separator: ".").map { Int($0) ?? 0 }
        let count = max(lhs.count, rhs.count)
        let padded = { (parts: [Int]) in parts + Array(repeating: 0, count: count - parts.count) }
        return padded(rhs).lexicographicallyPrecedes(padded(lhs))
    }
}

extension View {

    /// Vérifie et propose la mise à jour d'`AppUpdateCheck`, à poser une fois sur la vue racine.
    func appUpdateAlert() -> some View {
        modifier(AppUpdateAlertModifier())
    }
}

private struct AppUpdateAlertModifier: ViewModifier {

    @ObservedObject
    private var updateCheck = AppUpdateCheck.shared

    @Environment(\.openURL)
    private var openURL

    func body(content: Content) -> some View {
        content
            // Au lancement, puis à chaque retour au premier plan (`check` espace les demandes).
            .task {
                await updateCheck.check()
            }
            .onReceive(Notifications[.applicationWillEnterForeground].publisher) {
                Task { await updateCheck.check() }
            }
            .alert(
                SettingsStrings.updateAvailable,
                isPresented: Binding(
                    get: { updateCheck.available != nil },
                    set: { if !$0 { updateCheck.close() } }
                ),
                presenting: updateCheck.available
            ) { release in
                Button(SettingsStrings.update) {
                    openURL(release.trackViewUrl)
                    updateCheck.postpone()
                }
                Button(SettingsStrings.later, role: .cancel) {
                    updateCheck.postpone()
                }
            } message: { release in
                Text(String(format: SettingsStrings.updateMessage, release.version))
            }
    }
}
