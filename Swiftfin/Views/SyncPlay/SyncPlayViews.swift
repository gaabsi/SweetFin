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

// SweetFin : toute l'interface SyncPlay. La logique (requêtes, état du groupe) vit dans
// `SyncPlayManager` ; les vues ne font qu'afficher et appeler ses fonctions.

// MARK: - Bouton de l'Accueil

/// SweetFin : bouton SyncPlay, à gauche de la photo de profil. Coloré dans un groupe.
struct SyncPlayBarButton: View {

    @ObservedObject
    var manager: SyncPlayManager

    @State
    private var isPresented = false

    var body: some View {
        Button {
            isPresented = true
        } label: {
            // L'icône `Groups` de jellyfin-web : les silhouettes de derrière plus sombres.
            Image(systemName: "person.3.fill")
                .symbolRenderingMode(.hierarchical)
                // 10 pt : la barre agrandit le glyphe, la bulle reste ronde comme l'avatar.
                // ❌ `.body` (relecture du 2026-11-30) : bulle étirée en pilule.
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(manager.group == nil ? Color.primary : Color.accentColor)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(SyncPlayStrings.title)
        .sheet(isPresented: $isPresented) {
            SyncPlaySheet(manager: manager)
        }
    }
}

// MARK: - Feuille

struct SyncPlaySheet: View {

    @ObservedObject
    var manager: SyncPlayManager

    @Environment(\.dismiss)
    private var dismiss

    @State
    private var groups: [GroupInfoDto] = []
    @State
    private var error: Error?

    var body: some View {
        NavigationStack {
            Form {
                if let group = manager.group {
                    inGroup(group)
                } else {
                    outOfGroup
                }
            }
            .navigationTitle(manager.group?.groupName ?? SyncPlayStrings.title)
            .navigationBarTitleDisplayMode(.inline)
            // Le X rond des autres feuilles (Réglages). ❌ Texte « Fermer » à droite : deux
            // conventions de fermeture dans l'app.
            .navigationBarCloseButton { dismiss() }
            // Relu à chaque sortie de groupe : la liste change avec.
            .task(id: manager.groupID) {
                guard manager.group == nil else { return }
                groups = (try? await manager.groups()) ?? []
            }
            .errorMessage($error)
        }
        .presentationDetents([.medium, .large])
    }

    @ViewBuilder
    private func inGroup(_ group: GroupInfoDto) -> some View {
        Section(SyncPlayStrings.participants) {
            ForEach(group.participants ?? [], id: \.self) { name in
                Label(name, systemImage: "person.fill")
            }
        }

        Section {
            // L'invitation passe par le plugin ; rejoindre et lire ensemble, non.
            if EnhancedFinClient.isAvailable {
                NavigationLink(SyncPlayStrings.invite) {
                    SyncPlayInviteList(manager: manager)
                }
            }

            Button(SyncPlayStrings.leave, role: .destructive) {
                manager.leave()
            }
        }
    }

    @ViewBuilder
    private var outOfGroup: some View {
        Section {
            Button(SyncPlayStrings.createGroup, systemImage: "plus") {
                Task {
                    do {
                        try await manager.createGroup()
                    } catch {
                        self.error = error
                    }
                }
            }
        }

        Section(SyncPlayStrings.groups) {
            if groups.isEmpty {
                Text(SyncPlayStrings.noGroups)
                    .foregroundStyle(.secondary)
            }

            ForEach(groups, id: \.groupID) { group in
                Button {
                    if let groupID = group.groupID {
                        manager.join(groupID: groupID)
                    }
                } label: {
                    LabeledContent(
                        group.groupName ?? "",
                        value: SyncPlayStrings.members(group.participants?.count ?? 0)
                    )
                }
                .foregroundStyle(.primary)
            }
        }
    }
}

// MARK: - Inviter

/// Les utilisateurs du serveur, sauf soi et ceux déjà dans le groupe. ➕ → ✓ une fois invité.
struct SyncPlayInviteList: View {

    private enum InviteState {
        case sent
        case offline
    }

    @ObservedObject
    var manager: SyncPlayManager

    @Injected(\.currentUserSession)
    private var userSession

    @State
    private var users: [UserDto] = []
    @State
    private var states: [String: InviteState] = [:]
    @State
    private var error: Error?

    /// Filtrée à chaque rendu : quelqu'un qui rejoint le groupe disparaît de la liste.
    private var invitableUsers: [UserDto] {
        let participants = manager.group?.participants ?? []
        return users.filter { user in
            user.id != userSession?.user.id && !participants.contains(user.name ?? "")
        }
    }

    var body: some View {
        List {
            if invitableUsers.isEmpty {
                Text(SyncPlayStrings.noUsers)
                    .foregroundStyle(.secondary)
            }

            ForEach(invitableUsers, id: \.id) { user in
                row(user)
            }
        }
        .navigationTitle(SyncPlayStrings.invite)
        .task {
            users = (try? await manager.users()) ?? []
        }
        .errorMessage($error)
    }

    private func row(_ user: UserDto) -> some View {
        HStack(spacing: 12) {
            if let client = userSession?.client {
                UserProfileImage(userID: user.id, source: user.profileImageSource(client: client))
                    .frame(width: 36, height: 36)
                    .clipShape(Circle())
            }

            Text(user.name ?? "")

            Spacer()

            switch user.id.flatMap({ states[$0] }) {
            case .sent:
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            case .offline:
                Text(SyncPlayStrings.offline)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            case nil:
                Button {
                    invite(user)
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.green)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func invite(_ user: UserDto) {
        guard let userID = user.id else { return }

        Task {
            do {
                states[userID] = try await manager.sendInvite(to: userID) ? .sent : .offline
            } catch {
                self.error = error
            }
        }
    }
}

// MARK: - Invitation reçue

/// SweetFin : installe le bandeau d'invitation dans sa propre fenêtre, au-dessus de tout.
///
/// Posé sur `MainTabView`, le bandeau restait **sous** le lecteur (présenté par-dessus) : le
/// minuteur refusait l'invitation sans qu'on l'ait vue. Une fenêtre à part, comme une
/// bannière de notification, reste visible sur tous les écrans, lecteur compris.
struct SyncPlayInviteBanner: ViewModifier {

    @ObservedObject
    var manager: SyncPlayManager

    /// Seule référence à la fenêtre : elle est libérée avec la vue (déconnexion, changement
    /// de compte). ❌ Pas d'`onDisappear` pour la retirer : le lecteur, présenté en plein
    /// écran, fait « disparaître » `MainTabView`, et le bandeau partait avec.
    @State
    private var window: BannerWindow?

    func body(content: Content) -> some View {
        content
            .onAppear(perform: installWindow)
            // Visible seulement pendant une invitation : visible en permanence, la fenêtre
            // pilotait l'orientation de la scène (iOS 26) et le lecteur restait dessiné en
            // portrait dans une scène en paysage.
            .onChange(of: manager.bannerID) { _, id in
                if id != nil {
                    window?.isHidden = false
                    return
                }
                // Masquée seulement après l'animation de sortie (sinon le bandeau disparaît
                // d'un coup), sauf si un nouveau bandeau est arrivé entre-temps.
                Task {
                    try? await Task.sleep(for: Self.hideDelay)
                    if manager.bannerID == nil { window?.isHidden = true }
                }
            }
    }

    /// Un peu plus que la sortie du bandeau (`Design.Motion.exit`).
    private static let hideDelay: Duration = .milliseconds(250)

    /// Crée la fenêtre du bandeau, juste au-dessus de celle de l'app. Elle ne devient
    /// jamais la fenêtre principale (le clavier reste celui de l'app), mais visible, elle
    /// pilote l'orientation de la scène : d'où sa visibilité limitée aux invitations.
    private func installWindow() {
        guard window == nil,
              let appWindow = UIApplication.shared.keyWindow,
              let scene = appWindow.windowScene
        else { return }

        let window = BannerWindow(windowScene: scene)
        let host = BannerHostingController(rootView: SyncPlayInviteBannerView(manager: manager) { [weak window] frame in
            window?.bannerFrame = frame
        })
        host.appWindow = appWindow
        host.view.backgroundColor = .clear

        window.rootViewController = host
        window.windowLevel = appWindow.windowLevel + 1
        window.overrideUserInterfaceStyle = appWindow.overrideUserInterfaceStyle
        window.tintColor = appWindow.tintColor
        window.isHidden = manager.bannerID == nil
        self.window = window
    }
}

/// Contrôleur du bandeau : il recopie l'orientation et la barre d'état de l'écran au
/// premier plan de l'app.
///
/// Plein écran et au-dessus de l'app, la fenêtre du bandeau pilote la barre d'état : avec
/// un `UIHostingController` ordinaire (toutes orientations), la barre d'état passait en
/// paysage quand on tournait le téléphone, l'app restant en portrait.
private final class BannerHostingController<Content: View>: UIHostingController<Content> {

    weak var appWindow: UIWindow?

    /// L'écran au premier plan de l'app : le lecteur s'il est ouvert (paysage permis),
    /// sinon la racine (portrait sur iPhone).
    private var appTopController: UIViewController? {
        var controller = appWindow?.rootViewController
        while let presented = controller?.presentedViewController {
            controller = presented
        }
        return controller
    }

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        appTopController?.supportedInterfaceOrientations ?? .portrait
    }

    override var prefersStatusBarHidden: Bool {
        appTopController?.prefersStatusBarHidden ?? false
    }

    override var preferredStatusBarStyle: UIStatusBarStyle {
        appTopController?.preferredStatusBarStyle ?? .default
    }
}

/// Fenêtre qui ne capte que les touchers tombant **sur** le bandeau : le reste passe à
/// l'app en dessous.
///
/// Le cadre vient de SwiftUI : depuis iOS 18, la vue touchée est toujours la vue racine du
/// `UIHostingController`, même sur un bouton, donc elle ne dit pas si l'on vise le bandeau.
private final class BannerWindow: UIWindow {

    /// Cadre du bandeau, `.zero` sans invitation.
    var bannerFrame: CGRect = .zero

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        bannerFrame.contains(point) ? super.hitTest(point, with: event) : nil
    }
}

/// Le bandeau « X t'invite à regarder ensemble », Rejoindre en vert, Refuser en rouge.
///
/// À la place d'une alerte système, qui ne sait colorer qu'une action destructrice.
/// Se ferme seul au bout de 15 s, comme le message que le serveur envoie aux autres clients.
private struct SyncPlayInviteBannerView: View {

    /// Comme le message que le serveur affiche sur les autres clients.
    private static let duration: Duration = .seconds(15)
    /// Un message sans action se lit en un coup d'œil.
    private static let noticeDuration: Duration = .seconds(4)
    /// VoiceOver : le temps d'entendre l'annonce puis d'atteindre le bandeau.
    private static let voiceOverDuration: Duration = .seconds(60)
    /// Balayage vers le haut au-delà duquel l'invitation est refusée.
    private static let declineDistance: CGFloat = 40
    /// Largeur d'une bannière iOS : sur iPad et en paysage, la carte ne prend pas tout l'écran.
    private static let maxWidth: CGFloat = 500

    @ObservedObject
    var manager: SyncPlayManager

    @Default(.accentColor)
    private var accentColor

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled)
    private var voiceOverEnabled

    /// Déplacement du bandeau pendant un balayage : il suit le doigt vers le haut, résiste
    /// vers le bas.
    @State
    private var dragOffset: CGFloat = 0

    /// Reçoit le cadre du bandeau (dans la fenêtre), `.zero` quand il disparaît.
    let onFrameChange: (CGRect) -> Void

    var body: some View {
        ZStack(alignment: .top) {
            Color.clear

            if let invite = manager.pendingInvite {
                placed(banner(invite), announcement: SyncPlayStrings.invited(by: invite.from))
                    .task(id: invite.id) {
                        dragOffset = 0
                        try? await Task.sleep(for: voiceOverEnabled ? Self.voiceOverDuration : Self.duration)
                        guard !Task.isCancelled else { return }
                        manager.declineInvite()
                    }
            } else if let notice = manager.notice {
                placed(noticeCard(notice), announcement: notice.text)
                    .task(id: notice.id) {
                        try? await Task.sleep(for: voiceOverEnabled ? Self.voiceOverDuration : Self.noticeDuration)
                        guard !Task.isCancelled else { return }
                        manager.dismissNotice()
                    }
            }
        }
        .animation(Design.Motion.presence(manager.bannerID != nil, reduceMotion: reduceMotion), value: manager.bannerID)
    }

    /// Ce que partagent l'invitation et le message : arrivée par le haut (fondu seul si les
    /// animations sont réduites), cadre transmis à la fenêtre, annonce VoiceOver (le bandeau
    /// vit dans une fenêtre à part, jamais focalisée d'elle-même).
    ///
    /// Paramètres :
    /// - content (some View) : la carte
    /// - announcement (String) : ce que VoiceOver lit à l'arrivée
    private func placed(_ content: some View, announcement: String) -> some View {
        content
            .frame(maxWidth: Self.maxWidth)
            .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
            .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }, action: onFrameChange)
            .onAppear { AccessibilityNotification.Announcement(announcement).post() }
            .onDisappear { onFrameChange(.zero) }
    }

    /// Un message (« La WatchParty de X est terminée »), sur deux lignes au plus ; le
    /// toucher le ferme.
    ///
    /// Paramètres :
    /// - notice (SyncPlayNotice) : le message
    private func noticeCard(_ notice: SyncPlayNotice) -> some View {
        Button {
            manager.dismissNotice()
        } label: {
            card {
                Text(notice.text)
                    .font(.subheadline)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .foregroundStyle(Design.Palette.secondaryLabel)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .buttonStyle(.plain)
    }

    /// L'invitation, sur le modèle d'une bannière de notification iOS : une seule ligne
    /// (le nom tronqué s'il est long), une seule action, la coche à l'accent pour
    /// rejoindre ; balayer vers le haut refuse, comme on ferme une bannière (VoiceOver :
    /// action « Refuser »). ❌ Boutons pleine largeur rouge / vert et titre gras : une alerte
    /// bloquante, hors des règles de l'app. ❌ « Refuser » + « Rejoindre » en texte : phrase
    /// sur deux ou trois lignes, trop dense.
    ///
    /// Paramètres :
    /// - invite (SyncPlayInvite) : le groupe et qui invite
    private func banner(_ invite: SyncPlayInvite) -> some View {
        card {
            // Une ligne si elle tient ; sinon (grand texte, nom long) le nom puis la phrase.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 4) {
                    inviteName(invite)
                    inviteDetail
                        .lineLimit(1)
                        .fixedSize()
                }
                VStack(alignment: .leading, spacing: 2) {
                    inviteName(invite)
                    inviteDetail
                        .lineLimit(2)
                }
            }
            .font(.subheadline)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(SyncPlayStrings.invited(by: invite.from))
            .accessibilityAction(named: SyncPlayStrings.decline) { manager.declineInvite() }

            Button {
                manager.join(groupID: invite.groupID)
            } label: {
                Image(systemName: "checkmark")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(accentColor.overlayColor)
                    .frame(width: 34, height: 34)
                    .background(accentColor, in: .circle)
                    // Rond de 34 pt, mais cible de 44 pt (minimum d'Apple).
                    .frame(minWidth: Design.Size.minTarget, minHeight: Design.Size.minTarget)
                    .contentShape(.rect)
            }
            .accessibilityLabel(SyncPlayStrings.join)
        }
        .offset(y: dragOffset)
        .gesture(
            DragGesture(minimumDistance: 10)
                .onChanged { value in
                    let height = value.translation.height
                    dragOffset = height < 0 ? height : height / 4
                }
                .onEnded { value in
                    if value.translation.height < -Self.declineDistance || value.predictedEndTranslation.height < -2 * Self.declineDistance {
                        manager.declineInvite()
                    } else {
                        withAnimation(Design.Motion.adaptive(Design.Motion.momentum, reduceMotion: reduceMotion)) {
                            dragOffset = 0
                        }
                    }
                }
        )
    }

    private func inviteName(_ invite: SyncPlayInvite) -> some View {
        Text(invite.from)
            .font(.subheadline.weight(.semibold))
            .lineLimit(1)
    }

    private var inviteDetail: some View {
        Text(SyncPlayStrings.inviteDetail)
            .foregroundStyle(Design.Palette.secondaryLabel)
    }

    /// La carte du bandeau, commune à l'invitation et aux messages : icône SyncPlay puis le
    /// contenu, en verre comme les autres éléments flottants (barre d'onglets, toasts).
    ///
    /// Paramètres :
    /// - content (() -> some View) : ce qui suit l'icône
    private func card(@ViewBuilder _ content: () -> some View) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "person.2.fill")
                .font(.subheadline)
                .foregroundStyle(Design.Palette.secondaryLabel)
                .accessibilityHidden(true)

            content()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .backport
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 22))
        .padding(.horizontal)
    }
}
