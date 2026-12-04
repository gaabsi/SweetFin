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

struct SettingsView: View {

    #if os(iOS)
    @Default(.userAppearance)
    private var appearance
    #else
    @Default(.Customization.tabBarPlacement)
    private var tabBarPlacement
    #endif

    // SweetFin : l'accent **résolu**, posé par le thème. Lecture seule — il n'est
    // plus réglable, voir `RootCoordinator.applyAccentColor`.
    @Default(.accentColor)
    private var accentColor

    @Injected(\.userSessionManager)
    private var userSessionManager: UserSessionManager

    @Router
    private var router

    @StateObject
    private var viewModel = SettingsViewModel()

    // MARK: - Body

    var body: some View {
        Form(image: .appLogo) {
            serverSection
            customizeSection
            diagnosticsSection
            creditsFooter
        }
        #if os(iOS)
        .navigationTitle(L10n.settings)
            .navigationBarCloseButton {
                router.dismiss()
            }
        #endif
    }

    // MARK: - Server Section

    @ViewBuilder
    private var serverSection: some View {
        if let userSession = viewModel.userSession {
            Section {
                UserProfileRow(user: userSession.user.data) {
                    router.route(to: .localUserSettings(user: userSession.user.data))
                }

                ChevronButton(
                    L10n.server,
                    action: {
                        router.route(to: .editLocalServer(server: userSession.server))
                    }
                ) {
                    Label {
                        Text(userSession.server.name)
                    } icon: {
                        if !userSession.server.isVersionCompatible {
                            Image(systemName: "exclamationmark.circle.fill")
                        }
                    }
                    .labelStyle(.sectionFooterWithImage(imageStyle: .orange))
                }

                #if os(iOS)
                if userSession.user.data.policy?.isAdministrator == true {
                    ChevronButton(L10n.dashboard) {
                        router.route(to: .adminDashboard)
                    }
                }
                #endif
            }
        }

        Section {
            Button {
                Task { @MainActor in
                    UIDevice.impact(.medium)
                    await userSessionManager.signOut(reason: .explicit)
                    router.dismiss()
                }
            } label: {
                Text(L10n.switchUser)
                    .frame(maxWidth: .infinity)
                    // Otherwise non-Liquid Glass only uses text height
                    .if(!UIDevice.supportsLiquidGlass) { button in
                        button
                            .frame(maxHeight: .infinity)
                    }
            }
            .listRowInsets(.zero)
            .listRowBackground(Color.clear)
            #if os(iOS)
            .listRowSeparator(.hidden)
            #endif
            .fontWeight(.semibold)
            .backport
            .buttonStyle(.glassProminent.shadow(false))
            .tint(accentColor)
            #if os(iOS)
            .controlSize(.large)
            #endif
        }
    }

    // MARK: - Customization Section

    /// SweetFin : Apparence, Accueil, Lecteur vidéo (et la barre d'onglets sur tvOS) directement
    /// ici. ❌ Page « Avancé » (2026-11-15 → 2026-11-29) : l'Accueil, réglage courant, y était
    /// caché ; sans lui il n'y restait que le Lecteur vidéo.
    @ViewBuilder
    private var customizeSection: some View {
        Section {
            #if os(iOS)
            Picker(L10n.appearance, selection: $appearance)
            #else
            ListRowMenu(L10n.tabBar, selection: $tabBarPlacement)
            #endif

            ChevronButton(L10n.home) {
                router.route(to: .homeSettings)
            }

            ChevronButton(L10n.videoPlayer) {
                router.route(to: .playerSettings)
            }

            #if os(iOS)
            ChevronButton(SettingsStrings.appleTV) {
                router.route(to: .appleTVSettings)
            }
            #endif
        } header: {
            Text(L10n.customize)
        }
    }

    // MARK: - Credits Footer

    private static let privacyPolicyURL = URL(string: "https://github.com/gaabsi/SweetFin/blob/main/PRIVACY.md")!
    private static let sourceCodeURL = URL(string: "https://github.com/gaabsi/SweetFin")!

    /// SweetFin : l'attribution TMDB (logo + notice) exigée par les conditions de l'API,
    /// puis les liens vers la politique de confidentialité et le code source.
    /// Notice reprise mot pour mot, non traduite ; logo officiel en monochrome (autorisé).
    private var creditsFooter: some View {
        Section {} footer: {
            VStack(spacing: 8) {
                Image("TMDBLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(height: 7)
                    .foregroundStyle(.primary)

                Text(
                    verbatim: "This application uses TMDB and the TMDB APIs but is not endorsed, certified, or otherwise approved by TMDB."
                )

                // Lien exigé par l'App Store dans l'app (5.1.1(i)). tvOS n'a pas de
                // navigateur : l'adresse en clair.
                #if os(iOS)
                HStack(spacing: 16) {
                    Link(SettingsStrings.privacyPolicy, destination: Self.privacyPolicyURL)
                    Link(L10n.sourceCode, destination: Self.sourceCodeURL)
                }
                #else
                Text(SettingsStrings.privacyPolicy)
                Text(verbatim: Self.privacyPolicyURL.absoluteString)
                #endif

                Text(verbatim: "SweetFin \(UIApplication.appVersion ?? "") (\(UIApplication.bundleVersion ?? ""))")
            }
            .font(.caption2)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - Diagnostics Section

    /// SweetFin : les journaux contiennent les en-têtes des requêtes, donc les
    /// jetons d'authentification. Rien de tout ça pour un compte non administrateur.
    private var isAdministrator: Bool {
        viewModel.userSession?.user.data.policy?.isAdministrator == true
    }

    @ViewBuilder
    private var diagnosticsSection: some View {
        if isAdministrator {
            _diagnosticsSection
        }
    }

    @ViewBuilder
    private var _diagnosticsSection: some View {
        Section {

            ChevronButton(L10n.logs) {
                router.route(to: .log)
            }

            #if DEBUG
            ChevronButton("Debug") {
                router.route(to: .debugSettings)
            }
            #endif
        }
    }
}
