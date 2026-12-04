//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import SwiftUI

/// SweetFin : les Apple TV du réseau, à appairer pour « Lire sur… » (réveil et ouverture de
/// SweetFin). Appairer = code à 4 chiffres affiché par la télé ; glisser une Apple TV
/// appairée pour l'oublier.
struct AppleTVSettingsView: View {

    @ObservedObject
    private var remote = AppleTVRemote.shared

    @State
    private var connectingID: String?
    @State
    private var pinDevice: AppleTVDevice?
    @State
    private var isAskingPIN = false
    @State
    private var pin = ""
    @State
    private var error: Error?

    var body: some View {
        Form(systemImage: "appletv") {
            Section {
                if remote.devices.isEmpty {
                    searchingRow
                } else {
                    ForEach(remote.devices) { device in
                        row(for: device)
                    }
                }
            } footer: {
                Text(SettingsStrings.appleTVFooter)
            }
        }
        .navigationTitle(SettingsStrings.appleTV)
        .onAppear {
            remote.startDiscovery()
        }
        .onDisappear {
            remote.stopDiscovery()
            remote.cancelPairing()
        }
        .alert(SettingsStrings.pairingCodeTitle, isPresented: $isAskingPIN) {
            TextField("0000", text: $pin)
                .keyboardType(.numberPad)
            Button(SettingsStrings.pair) { submitPIN() }
            Button(L10n.cancel, role: .cancel) { remote.cancelPairing() }
        } message: {
            Text(SettingsStrings.pairingCodeMessage)
        }
        .errorMessage($error)
    }

    private var searchingRow: some View {
        HStack(spacing: 12) {
            ProgressView()
            Text(SettingsStrings.searchingAppleTVs)
                .foregroundStyle(.secondary)
        }
    }

    /// Une Apple TV : coche si appairée (glisser pour l'oublier), sinon bouton « Appairer ».
    ///
    /// Paramètres :
    /// - device (AppleTVDevice) : l'Apple TV de la ligne
    @ViewBuilder
    private func row(for device: AppleTVDevice) -> some View {
        let isPaired = remote.pairedDevices.contains { $0.id == device.id }

        HStack {
            Text(device.name)
            Spacer()
            if connectingID == device.id {
                ProgressView()
            } else if isPaired {
                Image(systemName: "checkmark")
                    .foregroundStyle(.secondary)
                    .accessibilityLabel(SettingsStrings.paired)
            } else {
                Button(SettingsStrings.pair) { beginPairing(with: device) }
                    .disabled(connectingID != nil)
            }
        }
        .swipeActions {
            if isPaired {
                Button(SettingsStrings.forget, role: .destructive) {
                    remote.forget(device)
                }
            }
        }
    }

    /// Demande à l'Apple TV d'afficher son code, puis ouvre la saisie.
    ///
    /// Paramètres :
    /// - device (AppleTVDevice) : l'Apple TV à appairer
    private func beginPairing(with device: AppleTVDevice) {
        connectingID = device.id
        Task {
            defer { connectingID = nil }
            do {
                try await remote.beginPairing(with: device)
                pin = ""
                pinDevice = device
                isAskingPIN = true
            } catch {
                self.error = error
            }
        }
    }

    /// Envoie le code saisi et termine l'appairage.
    private func submitPIN() {
        guard let device = pinDevice else { return }
        connectingID = device.id
        Task {
            defer { connectingID = nil }
            do {
                try await remote.finishPairing(pin: pin)
            } catch {
                self.error = error
            }
        }
    }
}

extension NavigationRoute {

    /// Les Apple TV à appairer, voir `AppleTVSettingsView`.
    static var appleTVSettings: NavigationRoute {
        NavigationRoute(id: "appleTVSettings") {
            AppleTVSettingsView()
        }
    }
}
