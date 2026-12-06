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
/// appairée pour l'oublier, même éteinte (les appairées sont listées sans être trouvées).
/// Rien trouvé au bout de `searchTimeout` : un message d'aide remplace la roue.
struct AppleTVSettingsView: View {

    /// Au-delà, une recherche sans résultat n'en trouvera vraisemblablement pas.
    private static let searchTimeout: Duration = .seconds(10)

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
    private var pinMessage = SettingsStrings.pairingCodeMessage
    @State
    private var hasSearchedLong = false
    @State
    private var error: Error?

    /// Les Apple TV trouvées, puis les appairées absentes du réseau (éteintes, ailleurs).
    private var listedDevices: [AppleTVDevice] {
        remote.devices + remote.pairedDevices.filter { paired in !remote.devices.contains { $0.id == paired.id } }
    }

    var body: some View {
        Form(systemImage: "appletv") {
            Section {
                ForEach(listedDevices) { device in
                    row(for: device)
                }
                if remote.devices.isEmpty {
                    if hasSearchedLong {
                        notFoundRow
                    } else {
                        searchingRow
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
        .task {
            try? await Task.sleep(for: Self.searchTimeout)
            hasSearchedLong = true
        }
        .onDisappear {
            remote.stopDiscovery()
            remote.cancelPairing()
        }
        .alert(SettingsStrings.pairingCodeTitle, isPresented: $isAskingPIN) {
            TextField("0000", text: $pin)
                .keyboardType(.numberPad)
            Button(SettingsStrings.pair) { submitPIN() }
                .disabled(pin.count != 4)
            Button(L10n.cancel, role: .cancel) { remote.cancelPairing() }
        } message: {
            Text(pinMessage)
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

    private var notFoundRow: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(SettingsStrings.noAppleTVFound)
            Text(SettingsStrings.noAppleTVFoundHint)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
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
    /// - message (String) : texte de la saisie (un nouveau code après une erreur)
    private func beginPairing(with device: AppleTVDevice, message: String = SettingsStrings.pairingCodeMessage) {
        connectingID = device.id
        Task {
            defer { connectingID = nil }
            do {
                try await remote.beginPairing(with: device)
                pin = ""
                pinMessage = message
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
            do {
                try await remote.finishPairing(pin: pin)
                connectingID = nil
            } catch AppleTVRemote.Failure.wrongPIN {
                // L'Apple TV abandonne l'appairage : on en relance un, elle affiche un nouveau code.
                beginPairing(with: device, message: SettingsStrings.wrongPairingCode)
            } catch {
                connectingID = nil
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
