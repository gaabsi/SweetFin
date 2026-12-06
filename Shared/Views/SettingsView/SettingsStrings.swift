//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Foundation

/// Libellés propres aux Réglages, hors de `L10n` comme tous ceux du fork (voir `ExplorerStrings`).
enum SettingsStrings {

    static let privacyPolicy = String(localized: "Privacy Policy", table: "SweetFin")

    // Mise à jour conseillée (iOS)
    static let updateAvailable = String(localized: "Update Available", table: "SweetFin")
    static let updateMessage = String(localized: "SweetFin %@ is available.", table: "SweetFin")
    static let update = String(localized: "Update", table: "SweetFin")
    static let later = String(localized: "Later", table: "SweetFin")

    // Apple TV (« Lire sur… »)
    static let appleTV = String(localized: "Apple TV", table: "SweetFin")
    static let appleTVFooter = String(
        localized: "Pair an Apple TV to turn it on and play on it from SweetFin. This device and the Apple TV must be on the same network. Swipe a paired Apple TV to forget it.",
        table: "SweetFin"
    )
    static let searchingAppleTVs = String(localized: "Searching for Apple TVs…", table: "SweetFin")
    static let noAppleTVFound = String(localized: "No Apple TV Found", table: "SweetFin")
    static let noAppleTVFoundHint = String(
        localized: "Make sure the Apple TV is on, on the same network, and that SweetFin can access the local network (Settings → SweetFin).",
        table: "SweetFin"
    )
    static let appleTVNotPaired = String(
        localized: "This Apple TV is no longer paired. Pair it again in Settings → Apple TV.",
        table: "SweetFin"
    )
    static let appleTVUnreachable = String(
        localized: "Can't reach the Apple TV. Make sure it's on the same network.",
        table: "SweetFin"
    )
    static let appleTVRejected = String(localized: "The Apple TV declined. Try again.", table: "SweetFin")
    static let appleTVTimedOut = String(localized: "The Apple TV didn't respond in time.", table: "SweetFin")
    static let wrongPairingCode = String(
        localized: "Wrong code. Enter the new code shown on your TV.",
        table: "SweetFin"
    )
    static let tooManyPairingAttempts = String(
        localized: "Too many attempts. Try again in a few minutes.",
        table: "SweetFin"
    )
    static let pair = String(localized: "Pair", table: "SweetFin")
    static let paired = String(localized: "Paired", table: "SweetFin")
    static let forget = String(localized: "Forget", table: "SweetFin")
    static let pairingCodeTitle = String(localized: "Enter the Code", table: "SweetFin")
    static let pairingCodeMessage = String(localized: "Enter the 4-digit code shown on your TV.", table: "SweetFin")
    static let playOnAppleTV = String(localized: "Play on Apple TV", table: "SweetFin")
    static let playOnDevice = String(localized: "Play on %@", table: "SweetFin")
    static let wakingAppleTV = String(localized: "Turning on %@…", table: "SweetFin")
    static let playingOn = String(localized: "Playing on %@", table: "SweetFin")
    static let appleTVNoSession = String(
        localized: "%@ didn't respond. Make sure SweetFin is signed in to your account on it.",
        table: "SweetFin"
    )
    static let appleTVOtherAccount = String(
        localized: "%1$@ is signed in to %2$@'s account. Switch accounts on the TV.",
        table: "SweetFin"
    )
    static let startingPlayback = String(localized: "Starting playback…", table: "SweetFin")
}
