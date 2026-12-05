//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Defaults
import FactoryKit
import Foundation
import SwiftUI
import UIKit

// Note: Only use Defaults for basic single-value settings.
//       For larger data types and collections, use `StoredValue` instead.

// MARK: Suites

extension UserDefaults {

    // MARK: App

    /// Settings that should apply to the app
    static let appSuite = UserDefaults(suiteName: "sweetfinApp")!

    // MARK: User

    static var currentUserSuite: UserDefaults {
        switch Defaults[.lastSignedInUserID] {
        case .signedOut:
            userSuite(id: "default")
        case let .signedIn(userID):
            userSuite(id: userID)
        }
    }

    static func userSuite(id: String) -> UserDefaults {
        UserDefaults(suiteName: id)!
    }
}

private extension Defaults.Keys {

    static func AppKey<Value: Defaults.Serializable>(_ name: String) -> Key<Value?> {
        Key(name, suite: .appSuite)
    }

    static func AppKey<Value: Defaults.Serializable>(_ name: String, default: Value) -> Key<Value> {
        Key(name, default: `default`, suite: .appSuite)
    }

    static func UserKey<Value: Defaults.Serializable>(_ name: String, default: Value) -> Key<Value> {
        Key(name, default: `default`, suite: .currentUserSuite)
    }
}

// MARK: App

extension Defaults.Keys {

    /// The _real_ accent color key to be used.
    ///
    /// SweetFin : écrite **uniquement** par `RootCoordinator.applyAppearance`, à
    /// partir du thème. Le réglage utilisateur et sa clé `userAccentColor` ont été
    /// retirés — deux écrivains concurrents rendaient la valeur finale dépendante de
    /// l'ordre d'exécution de deux `Task`.
    static var accentColor: Key<Color> = AppKey("accentColor", default: .jellyfinPurple)

    /// The _real_ appearance key to be used.
    ///
    /// This is set externally whenever the app or user appearances change,
    /// depending on the current app state.
    static let appearance: Key<AppAppearance> = AppKey("appearance", default: .standard)

    /// The appearance default for non-user contexts.
    /// /// Only use for `set`, use `appearance` for `get`.
    static let appAppearance: Key<AppAppearance> = AppKey("appAppearance", default: .standard)

    static let backgroundTimeStamp: Key<Date> = AppKey("backgroundTimeStamp", default: Date.now)
    static let lastSignedInUserID: Key<UserSessionState> = AppKey("lastSignedInUserID", default: .signedOut)
    static let lastServerInformationRefreshDate: Key<Date> = AppKey("lastServerInformationRefreshDate", default: .distantPast)

    static let selectUserServerSelection: Key<SelectUserServerSelection> = AppKey("selectUserServerSelection", default: .all)

    /// SweetFin : moment du dernier « Plus tard » sur la proposition de mise à jour (`AppUpdateCheck`).
    static let updatePostponedAt: Key<Date> = AppKey("updatePostponedAt", default: .distantPast)
}

// MARK: User

extension Defaults.Keys {

    /// The appearance default for user contexts.
    /// /// Only use for `set`, use `appearance` for `get`.
    static var userAppearance: Key<AppAppearance> {
        UserKey("userAppearance", default: .standard)
    }

    /// SweetFin : le plugin EnhancedFin est-il installé sur le serveur de cet
    /// utilisateur ? `nil` = jamais vérifié. Mémorisé pour que l'interface ne change
    /// pas à chaque lancement ; lu `== true`, pour ne jamais montrer d'écran du plugin
    /// cassé. Écrit par `UserSession.refreshEnhancedFinAvailability()`.
    static var enhancedFinAvailable: Key<Bool?> {
        UserKey("enhancedFinAvailable", default: nil)
    }

    /// SweetFin : le serveur de cet utilisateur sait-il envoyer les invitations SyncPlay en
    /// notification push ? Écrit avec `enhancedFinAvailable`.
    static var enhancedFinPushAvailable: Key<Bool> {
        UserKey("enhancedFinPushAvailable", default: false)
    }

    enum Customization {

        static var tabBarPlacement: Key<TabBarPlacement> {
            // SweetFin : barre d'onglets en haut. ❌ Barre latérale : ouverte au
            // lancement (le focus y tombe pendant le chargement de l'Accueil).
            UserKey("tabBarPlacement", default: .tabBar)
        }

        enum Library {

            static var cinematicBackground: Key<Bool> {
                UserKey("libraryCinematicBackground", default: true)
            }

        }

        enum Home {
            /// Sections de l'Accueil, dans l'ordre, avec leur interrupteur. `nil` : jamais
            /// réglé, voir `HomeSectionSetting.current`.
            static var sections: Key<[HomeSectionSetting]?> {
                UserKey("homeSections", default: nil)
            }

            /// Interrupteurs de la 1.1, lus seulement pour reprendre le choix d'un compte
            /// (`HomeSection.isEnabledByDefault`). Mes médias : désactivé par défaut depuis
            /// la 1.2.1 (choix de design), sauf si le compte l'avait activé lui-même.
            static var legacyShowLibraries: Key<Bool> {
                UserKey("homeShowLibraries", default: false)
            }

            /// Désactivé par défaut depuis la 1.2 (choix de design) ; lu seulement pour reprendre
            /// le choix d'un compte 1.1.
            static var legacyShowRecentlyAdded: Key<Bool> {
                UserKey("showRecentlyAdded", default: false)
            }

            /// Ancienneté maximale, en jours, d'un média d'« Ajoutés récemment »
            /// (`HomeRecentlyAddedLibrary`).
            static var recentlyAddedDays: Key<Int> {
                UserKey("homeRecentlyAddedDays", default: 30)
            }
        }
    }

    enum VideoPlayer {

        static var jumpBackwardInterval: Key<MediaJumpInterval> {
            UserKey("jumpBackwardLength", default: .fifteen)
        }

        static var jumpForwardInterval: Key<MediaJumpInterval> {
            UserKey("jumpForwardLength", default: .fifteen)
        }

        enum Playback {
            static var playbackRate: Key<Float> {
                UserKey("playbackRate", default: Float(1.0))
            }
        }

        // SweetFin : pistes proposées dans l'engrenage du lecteur (`MediaTrackFilter`).
        // Les langues préférées, elles, vivent sur le serveur.
        enum Audio {

            /// Affiche aussi les pistes d'audiodescription (malvoyants).
            static var showAudioDescription: Key<Bool> {
                UserKey("audioShowAudioDescription", default: false)
            }
        }

        enum Subtitles {

            /// Langues affichées en plus de la langue préférée (codes ISO 639-2).
            static var extraLanguages: Key<[String]> {
                UserKey("subtitleExtraLanguages", default: [])
            }

            /// Affiche aussi les pistes SDH (sourds et malentendants).
            static var showSDH: Key<Bool> {
                UserKey("subtitleShowSDH", default: false)
            }
        }
    }
}

// MARK: Debug

#if DEBUG

extension Defaults.Keys {

    static func DebugKey<Value: Defaults.Serializable>(_ name: String, default: Value) -> Key<Value> {
        Key(name, default: `default`, suite: .appSuite)
    }

    static let sendProgressReports: Key<Bool> = DebugKey("sendProgressReports", default: true)
}
#endif
