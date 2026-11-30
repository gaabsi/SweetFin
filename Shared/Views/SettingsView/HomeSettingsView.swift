//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Defaults
import SwiftUI

/// SweetFin : les sections de l'Accueil, une ligne chacune (interrupteur), dans l'ordre de
/// l'écran (`HomeSection`). iPhone : poignées ≡ toujours visibles, comme le Centre de
/// contrôle. tvOS (pas de glisser-déposer) : appui long → Monter / Descendre.
/// ❌ Choix unique « Rangée du haut » (Mes médias / Ma liste / Masquée) : on ne pouvait ni
/// combiner ni ordonner (2026-11-29).
struct HomeSettingsView: View {

    @State
    private var layout = HomeSectionSetting.current

    @Default(.Customization.Home.recentlyAddedDays)
    private var recentlyAddedDays

    /// Les lignes affichées : sans le plugin, Ma liste disparaît (gardée en fin de réglage).
    private var visible: [HomeSectionSetting] {
        layout.filter(\.isAvailable)
    }

    private var isRecentlyAddedEnabled: Bool {
        visible.contains { $0.section == .recentlyAdded && $0.isEnabled }
    }

    var body: some View {
        Form(systemImage: "house") {
            Section {
                ForEach(visible) { setting in
                    Toggle(setting.section.displayTitle, isOn: isEnabled(setting.section))
                    #if os(tvOS)
                        .contextMenu {
                            Button(HomeStrings.moveUp) { move(setting.section, by: -1) }
                            Button(HomeStrings.moveDown) { move(setting.section, by: 1) }
                        }
                    #endif
                }
                #if os(iOS)
                .onMove(perform: move)
                #endif
            }

            if isRecentlyAddedEnabled {
                Section {
                    Picker(HomeStrings.recentlyAddedDays, selection: $recentlyAddedDays) {
                        ForEach(HomeRecentlyAddedLibrary.dayOptions, id: \.self) { days in
                            Text(HomeStrings.days(days))
                                .tag(days)
                        }
                    }
                }
            }
        }
        #if os(iOS)
        // Poignées de déplacement sans bouton « Modifier » : l'écran ne sert qu'à ça.
        .environment(\.editMode, .constant(.active))
        #endif
        .navigationTitle(L10n.home)
        // L'Accueil reste ouvert sous cette feuille : on lui dit de se reconstruire.
        .onChange(of: layout) {
            Defaults[.Customization.Home.sections] = layout
            Notifications[.didRequestGlobalRefresh].post()
        }
        .onChange(of: recentlyAddedDays) {
            Notifications[.didRequestGlobalRefresh].post()
        }
    }

    private func isEnabled(_ section: HomeSection) -> Binding<Bool> {
        Binding {
            layout.first { $0.section == section }?.isEnabled ?? false
        } set: { isOn in
            guard let index = layout.firstIndex(where: { $0.section == section }) else { return }
            layout[index].isEnabled = isOn
        }
    }

    /// Déplacement dans la liste visible ; les sections masquées (plugin absent) vont à la
    /// fin et y reprennent leur place quand le plugin revient.
    private func move(from source: IndexSet, to destination: Int) {
        var lines = visible
        lines.move(fromOffsets: source, toOffset: destination)
        layout = lines + layout.filter { !$0.isAvailable }
    }

    /// tvOS : une case vers le haut (`-1`) ou le bas (`1`).
    private func move(_ section: HomeSection, by offset: Int) {
        guard let index = visible.firstIndex(where: { $0.section == section }) else { return }
        let target = index + offset
        guard visible.indices.contains(target) else { return }
        move(from: [index], to: offset > 0 ? target + 1 : target)
    }
}

extension NavigationRoute {

    /// Les sections de l'Accueil, voir `HomeSettingsView`.
    static var homeSettings: NavigationRoute {
        NavigationRoute(id: "homeSettings") {
            HomeSettingsView()
        }
    }
}
