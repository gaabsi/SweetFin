//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Defaults
import FactoryKit
import Logging
import UIKit
import UserNotifications

/// SweetFin : notifications push (invitations SyncPlay, messages de l'administrateur du serveur), app fermée comprise.
///
/// Seulement si le serveur sait en envoyer (`GET me` → `pushAvailable`, clé APNs du
/// développeur de l'app configurée sur le serveur) : ailleurs, la permission n'est jamais
/// demandée. iOS ne pose la question qu'une fois ; ensuite `requestAuthorization` rend la
/// réponse déjà donnée. Le jeton est redemandé à chaque vérification : iOS peut le changer.
@MainActor
final class PushNotifications {

    static let shared = PushNotifications()

    /// Dernier jeton envoyé au serveur, à retirer à la déconnexion.
    private var registeredToken: String?

    /// La question système est (ou va être) posée pendant cette session : l'alerte de mise à
    /// jour attend la prochaine, deux demandes à la suite seraient de trop.
    private(set) var isAskingPermission = false

    /// Au-delà, une invitation touchée est périmée (groupe sans doute fermé, ou compte
    /// connecté bien plus tard) : elle est ignorée.
    private static let inviteLifetime: TimeInterval = 600

    private let logger = Logger.swiftfin()

    /// Demande la permission (une fois) puis le jeton d'appareil, que iOS livre à
    /// `didRegister(deviceToken:)`. Appelé par les onglets (`MainTabView`) : à leur
    /// apparition, et quand le serveur se révèle capable d'envoyer des push.
    ///
    /// Jamais pendant la connexion ni par-dessus le logo de lancement : la question arrive
    /// une fois l'Accueil affiché.
    func refresh() async {
        guard Defaults[.enhancedFinPushAvailable] else { return }
        if await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .notDetermined {
            isAskingPermission = true
        }

        await LaunchSplash.shared.homeShown()

        let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
        guard granted else { return }

        UIApplication.shared.registerForRemoteNotifications()
    }

    /// Envoie le jeton d'appareil au serveur du compte connecté.
    ///
    /// Paramètres :
    /// - deviceToken (Data) : jeton livré par iOS
    func didRegister(deviceToken: Data) async {
        guard let client = Container.shared.currentUserSession()?.enhancedFinClient else { return }
        let token = deviceToken.map { String(format: "%02x", $0) }.joined()

        do {
            try await client.registerPushToken(token, sandbox: Self.isSandbox, language: Self.language)
            registeredToken = token
        } catch {
            logger.error("Push token registration failed", metadata: ["error": .string(error.localizedDescription)])
        }
    }

    /// Déconnexion : le serveur n'envoie plus les invitations de ce compte sur cet appareil.
    ///
    /// Le jeton est aussi rendu à Apple : si le retrait sur le serveur échoue (hors ligne),
    /// Apple le refusera au prochain envoi et le serveur l'oubliera. La connexion suivante en
    /// redemande un (`refresh`).
    func unregister() async {
        UIApplication.shared.unregisterForRemoteNotifications()
        guard let token = registeredToken,
              let client = Container.shared.currentUserSession()?.enhancedFinClient else { return }

        try? await client.unregisterPushToken(token)
        registeredToken = nil
    }

    /// Notification touchée : ouvre le bandeau de l'invitation, une fois le compte et
    /// l'Accueil prêts (l'app a pu être lancée par le toucher). Le groupe a pu fermer
    /// depuis l'envoi : il est vérifié d'abord, un groupe disparu donne un message dans le bandeau.
    ///
    /// Paramètres :
    /// - invite (SyncPlayInvite) : le groupe et qui invite, lus dans la notification
    /// - sentAt (Date) : date de la notification
    func open(_ invite: SyncPlayInvite, sentAt: Date) async {
        await LaunchSplash.shared.homeShown()
        guard Date.now.timeIntervalSince(sentAt) < Self.inviteLifetime,
              let manager = Container.shared.currentUserSession()?.syncPlayManager else { return }

        // Serveur injoignable : on affiche quand même, « Rejoindre » dira ce qu'il en est.
        if let groups = try? await manager.groups(), !groups.contains(where: { $0.groupID == invite.groupID }) {
            manager.show(notice: SyncPlayStrings.partyEnded(from: invite.from))
            return
        }
        manager.show(invite)
    }

    /// L'invitation portée par une notification, `nil` pour une autre notification.
    ///
    /// Paramètres :
    /// - notification (UNNotification) : la notification reçue
    ///
    /// Output :
    /// - invite (SyncPlayInvite?) : le groupe et qui invite
    nonisolated static func invite(in notification: UNNotification) -> SyncPlayInvite? {
        let info = notification.request.content.userInfo
        guard let groupID = info["syncPlayGroupId"] as? String,
              let from = info["syncPlayFrom"] as? String else { return nil }
        return SyncPlayInvite(groupID: groupID, from: from)
    }

    /// Un build de développement reçoit ses notifications du serveur APNs de test.
    private static var isSandbox: Bool {
        #if DEBUG
        true
        #else
        false
        #endif
    }

    /// Langue de l'interface de l'app (pas forcément celle de l'appareil), pour le texte.
    private static var language: String {
        let code = Bundle.main.preferredLocalizations.first ?? "en"
        return String(code.prefix(2)).lowercased()
    }
}

extension DownloadAppDelegate: UNUserNotificationCenterDelegate {

    /// Le délégué des notifications doit être posé avant la fin du lancement, sinon le
    /// toucher qui a lancé l'app est perdu.
    @objc
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    /// iOS livre ici le jeton demandé par `registerForRemoteNotifications`.
    @objc
    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        Task { await PushNotifications.shared.didRegister(deviceToken: deviceToken) }
    }

    /// App au premier plan : une invitation passe par le bandeau de l'app (posé ici aussi, au
    /// cas où le socket ne l'aurait pas reçue), sans notification système. Un message de
    /// l'administrateur du serveur s'affiche comme une notification ordinaire.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        guard let invite = PushNotifications.invite(in: notification) else {
            completionHandler([.banner, .list, .sound])
            return
        }
        Task { @MainActor in Container.shared.currentUserSession()?.syncPlayManager.show(invite) }
        completionHandler([])
    }

    /// Notification touchée : bandeau de l'invitation.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        if let invite = PushNotifications.invite(in: response.notification) {
            let sentAt = response.notification.date
            Task { await PushNotifications.shared.open(invite, sentAt: sentAt) }
        }
        completionHandler()
    }
}
