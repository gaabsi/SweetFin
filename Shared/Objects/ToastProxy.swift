//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Combine
import SwiftUI

@propertyWrapper
struct Toaster: DynamicProperty {

    @EnvironmentObject
    private var toastProxy: ToastProxy

    var wrappedValue: ToastProxy {
        toastProxy
    }
}

@MainActor
class ToastProxy: ObservableObject {

    /// SweetFin : durée d'affichage selon le message. Un toast de 2 s ne laisse pas lire une
    /// erreur, et une étape en cours (« Lancement de la lecture… ») doit rester jusqu'à la
    /// suivante.
    enum Duration {
        /// Confirmation brève (2 s).
        case short
        /// Erreur ou phrase longue (5 s).
        case long
        /// Étape en cours : reste jusqu'au message suivant (30 s au plus, filet de sécurité).
        case untilReplaced

        var seconds: TimeInterval {
            switch self {
            case .short: 2
            case .long: 5
            case .untilReplaced: 30
            }
        }
    }

    @Published
    var isPresenting: Bool = false
    @Published
    private(set) var systemName: String? = nil
    @Published
    private(set) var title: Text = Text(String.empty)

    private let pokeTimer = PokeIntervalTimer(defaultInterval: 2)
    private var pokeCancellable: AnyCancellable?

    init() {
        pokeCancellable = pokeTimer
            .sink { [weak self] in
                self?.dismiss()
            }
    }

    /// Affiche le message et l'annonce à VoiceOver (un toast n'est jamais focalisé).
    func present(_ title: String, systemName: String? = nil, duration: Duration = .short) {
        present(Text(title), systemName: systemName, duration: duration)
        AccessibilityNotification.Announcement(title).post()
    }

    func present(_ title: Text, systemName: String? = nil, duration: Duration = .short) {
        self.title = title
        self.systemName = systemName

        withAnimation(Self.animation(isShown: true)) {
            isPresenting = true
        }
        pokeTimer.poke(interval: duration.seconds)
    }

    func dismiss() {
        withAnimation(Self.animation(isShown: false)) {
            isPresenting = false
        }
    }

    /// Entrée `standard`, sortie deux fois plus rapide ; fondu seul si les animations sont réduites.
    static func animation(isShown: Bool) -> Animation? {
        Design.Motion.presence(isShown, reduceMotion: UIAccessibility.isReduceMotionEnabled)
    }
}
