//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Foundation

// SweetFin : pilotage d'une Apple TV par le protocole Companion (celui de la télécommande du
// Centre de contrôle), pour « Lire sur… » : la réveiller et y ouvrir SweetFin. La lecture
// elle-même passe ensuite par Jellyfin (commande générale `PlayMediaSource`, `AppleTVPlayback`). Moteur : dossier `Companion`
// (itsytv-core, licence MIT). Ouverture par identifiant d'app et non par URL : une URL
// déclenche une confirmation de tvOS (« Open in SweetFin ? »).

/// Découverte, appairage et réveil des Apple TV du réseau local.
@MainActor
final class AppleTVRemote: ObservableObject {

    enum Failure: LocalizedError, Equatable {
        case notPaired
        /// L'appareil qui répond ne prouve pas être l'Apple TV appairée (réinitialisée,
        /// remplacée, ou un autre appareil du réseau) : il faut appairer à nouveau.
        case identityChanged
        case unreachable
        case rejected
        case timedOut
        case wrongPIN
        case tooManyAttempts

        var errorDescription: String? {
            switch self {
            case .notPaired, .identityChanged: SettingsStrings.appleTVNotPaired
            case .unreachable: SettingsStrings.appleTVUnreachable
            case .rejected: SettingsStrings.appleTVRejected
            case .timedOut: SettingsStrings.appleTVTimedOut
            case .wrongPIN: SettingsStrings.wrongPairingCode
            case .tooManyAttempts: SettingsStrings.tooManyPairingAttempts
            }
        }
    }

    static let shared = AppleTVRemote()

    /// Identifiant de SweetFin sur l'Apple TV (le même que sur iPhone).
    private static let tvAppBundleID = "com.gaabsi.sweetfin"

    /// Apple TV trouvées sur le réseau (pendant la découverte seulement).
    @Published
    private(set) var devices: [AppleTVDevice] = []

    /// Apple TV appairées, gardées entre les lancements : lisibles sans découverte (menu
    /// « Lire sur… »), la connexion passe par le nom Bonjour, même en veille.
    @Published
    private(set) var pairedDevices: [AppleTVDevice] = PairedDevicesStorage.load()

    private let discovery = DeviceDiscovery()
    private var pairing: (link: CompanionLink, setup: PairSetup, challenge: CompanionFrame)?

    private init() {}

    // MARK: - Découverte

    /// Cherche les Apple TV du réseau ; `devices` se met à jour au fil des réponses.
    func startDiscovery() {
        discovery.start { [weak self] devices in
            Task { @MainActor in self?.devices = devices }
        }
    }

    func stopDiscovery() {
        discovery.stop()
    }

    // MARK: - Appairage

    /// Oublie l'appareil (clés effacées du trousseau, retiré de la liste).
    ///
    /// Paramètres :
    /// - device (AppleTVDevice) : l'Apple TV à oublier
    func forget(_ device: AppleTVDevice) {
        KeychainStorage.delete(for: device.id)
        setPaired(pairedDevices.filter { $0.id != device.id })
    }

    private func setPaired(_ devices: [AppleTVDevice]) {
        pairedDevices = devices
        PairedDevicesStorage.save(devices)
    }

    /// Lance l'appairage : l'Apple TV affiche un code à 4 chiffres, à passer ensuite à
    /// `finishPairing`.
    ///
    /// Paramètres :
    /// - device (AppleTVDevice) : l'Apple TV à appairer
    func beginPairing(with device: AppleTVDevice) async throws {
        cancelPairing()
        let link = CompanionLink(device: device)
        try await link.open()

        let setup = PairSetup(connection: link.connection)
        link.connection.send(frame: setup.startPairing())
        let challenge = try await link.next(.pairSetupNext)
        pairing = (link, setup, challenge)
    }

    /// Termine l'appairage avec le code affiché sur la télé et range les clés.
    ///
    /// Paramètres :
    /// - pin (String) : code à 4 chiffres affiché par l'Apple TV
    func finishPairing(pin: String) async throws {
        guard let pairing else { throw Failure.notPaired }
        defer { cancelPairing() }
        let (link, setup) = (pairing.link, pairing.setup)

        do {
            link.connection.send(frame: try setup.processChallengeAndProve(m2Frame: pairing.challenge, pin: pin))
            let (identity, partial) = try setup.verifyAndExchangeIdentity(m4Frame: try await link.next(.pairSetupNext))
            link.connection.send(frame: identity)
            let credentials = try setup.processServerIdentity(
                m6Frame: try await link.next(.pairSetupNext),
                partialCredentials: partial
            )
            try KeychainStorage.save(credentials: credentials, for: link.device.id)
            setPaired(pairedDevices.filter { $0.id != link.device.id } + [link.device])
        } catch let failure as Failure {
            throw failure
        } catch PairSetup.Error.srpVerificationFailed, PairSetup.Error.serverError(2) {
            throw Failure.wrongPIN
        } catch PairSetup.Error.serverError(5) {
            throw Failure.tooManyAttempts
        } catch {
            throw Failure.rejected
        }
    }

    /// Abandonne un appairage en cours (code jamais saisi, feuille fermée).
    func cancelPairing() {
        pairing?.link.close()
        pairing = nil
    }

    // MARK: - Réveil

    /// Réveille l'Apple TV (et la télé, par HDMI-CEC) puis y ouvre SweetFin.
    ///
    /// Paramètres :
    /// - device (AppleTVDevice) : une Apple TV appairée
    func wakeAndLaunchSweetFin(on device: AppleTVDevice) async throws {
        guard let credentials = KeychainStorage.load(for: device.id) else {
            forget(device)
            throw Failure.notPaired
        }
        // Une Apple TV en veille profonde ne s'annonce plus : la découverte « toque » à la
        // dernière utilisée pour qu'elle réapparaisse.
        LastConnectedDeviceStorage.save(device)

        let link = CompanionLink(device: device)
        defer { link.close() }
        try await link.open()
        try await link.verify(credentials)
        try await link.startRemoteSession()
        try await link.request { link.connection.pressButton(.wake, completion: $0) }
        try await link.request { link.connection.launchApp(bundleID: Self.tvAppBundleID, completion: $0) }
    }
}

// MARK: - Stockage

/// Liste des Apple TV appairées (nom, hôte, port) ; les clés restent dans le trousseau.
private enum PairedDevicesStorage {

    private static let key = "com.gaabsi.sweetfin.appletv-paired"

    static func load() -> [AppleTVDevice] {
        guard let data = UserDefaults.standard.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([AppleTVDevice].self, from: data)) ?? []
    }

    static func save(_ devices: [AppleTVDevice]) {
        UserDefaults.standard.set(try? JSONEncoder().encode(devices), forKey: key)
    }
}

// MARK: - Connexion

/// Une connexion Companion vers une Apple TV : les rappels du moteur deviennent des `await`.
private final class CompanionLink {

    /// Délai de chaque échange avec l'Apple TV.
    private static let timeout: Duration = .seconds(10)

    let device: AppleTVDevice
    let connection = CompanionConnection()

    private let frames: AsyncThrowingStream<CompanionFrame, Error>
    private let framesContinuation: AsyncThrowingStream<CompanionFrame, Error>.Continuation
    private var iterator: AsyncThrowingStream<CompanionFrame, Error>.AsyncIterator

    init(device: AppleTVDevice) {
        self.device = device
        (frames, framesContinuation) = AsyncThrowingStream.makeStream()
        iterator = frames.makeAsyncIterator()

        connection.onFrame = { [connection, framesContinuation] frame in
            // Les réponses aux requêtes vont à leur demandeur, le reste à `next`.
            if frame.type == .opackEncrypted || frame.type == .opackUnencrypted {
                if let message = try? OPACK.unpack(frame.payload),
                   message["_t"]?.intValue == CompanionMessageType.response.rawValue
                {
                    _ = connection.dispatchResponse(xid: message["_x"]?.intValue ?? -1, message: message)
                }
                return
            }
            framesContinuation.yield(frame)
        }
        connection.onDisconnect = { [framesContinuation] _ in
            framesContinuation.finish(throwing: AppleTVRemote.Failure.unreachable)
        }
    }

    /// Ouvre la connexion TCP vers le service Bonjour de l'appareil.
    func open() async throws {
        try await withTimeout {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                let once = ResumeOnce<Void>(continuation)
                self.connection.onConnect = { once.resume() }
                self.connection.onLocalNetworkDenied = { once.resume(throwing: AppleTVRemote.Failure.unreachable) }
                self.connection.connectToService(name: self.device.name)
            }
        }
    }

    /// Prochaine trame du type attendu (les autres sont ignorées).
    ///
    /// Paramètres :
    /// - type (CompanionFrameType) : type de trame attendu
    ///
    /// Output :
    /// - frame (CompanionFrame) : la trame reçue
    func next(_ type: CompanionFrameType) async throws -> CompanionFrame {
        try await withTimeout { [self] in
            while let frame = try await iterator.next() {
                if frame.type == type { return frame }
            }
            throw AppleTVRemote.Failure.unreachable
        }
    }

    /// Vérifie l'appairage (pair-verify) puis chiffre la connexion.
    ///
    /// Paramètres :
    /// - credentials (HAPCredentials) : clés rangées à l'appairage
    func verify(_ credentials: HAPCredentials) async throws {
        let verify = PairVerify(credentials: credentials)
        connection.send(frame: verify.startVerify())
        do {
            connection.send(frame: try verify.processAndProve(m2Frame: try await next(.pairVerifyNext)))
        } catch PairVerify.Error.identityMismatch, PairVerify.Error.verificationFailed {
            // Apple TV réinitialisée ou remplacée, ou un autre appareil sous son nom : rien ne
            // permet de les distinguer, donc les clés ne sont pas effacées (un appareil du
            // réseau ne doit pas pouvoir faire oublier l'appairage) ; appairer à nouveau les
            // remplace.
            throw AppleTVRemote.Failure.identityChanged
        }
        _ = try await next(.pairVerifyNext)
        guard let crypto = verify.deriveTransportKeys() else { throw AppleTVRemote.Failure.rejected }
        connection.enableEncryption(crypto)
    }

    /// Ouvre la session de télécommande, préalable aux commandes. tvOS 26.5+ ignore certaines
    /// commandes sans `TVRCSessionStart` ; une version plus ancienne peut ne pas y répondre :
    /// on n'attend pas plus de 2 s, comme itsytv.
    func startRemoteSession() async throws {
        try await withTimeout {
            await withCheckedContinuation { continuation in
                self.connection.startSession { _ in continuation.resume() }
            }
        }
        try? await withTimeout(.seconds(2)) {
            await withCheckedContinuation { continuation in
                self.connection.startTVRCSession { continuation.resume() }
            }
        }
    }

    /// Envoie une commande et attend son accusé d'envoi.
    ///
    /// Paramètres :
    /// - send ((@escaping (Error?) -> Void) -> Void) : envoi de la commande, qui rappelle son
    ///   accusé
    func request(_ send: @escaping (@escaping (Error?) -> Void) -> Void) async throws {
        try await withTimeout {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                send { error in
                    if let error { continuation.resume(throwing: error) } else { continuation.resume() }
                }
            }
        }
    }

    func close() {
        connection.disconnect()
        framesContinuation.finish()
    }

    /// Exécute `operation`, ou lève `timedOut` passé le délai. ⚠️ Pas de `TaskGroup` : il
    /// attend toutes ses tâches avant de rendre la main, donc un échange sans réponse
    /// (continuation jamais reprise) bloquerait malgré le délai.
    ///
    /// Paramètres :
    /// - duration (Duration) : délai maximal
    /// - operation (() async throws -> T) : l'échange à borner
    ///
    /// Output :
    /// - value (T) : le résultat de l'échange
    private func withTimeout<T>(
        _ duration: Duration = CompanionLink.timeout,
        _ operation: @escaping () async throws -> T
    ) async throws -> T {
        try await withCheckedThrowingContinuation { continuation in
            let once = ResumeOnce<T>(continuation)
            let work = Task {
                do { once.resume(returning: try await operation()) } catch { once.resume(throwing: error) }
            }
            Task {
                try? await Task.sleep(for: duration)
                work.cancel()
                once.resume(throwing: AppleTVRemote.Failure.timedOut)
            }
        }
    }
}

/// Reprend une continuation une seule fois, quel que soit le rappel qui arrive en premier.
private final class ResumeOnce<T> {

    private var continuation: CheckedContinuation<T, Error>?
    private let lock = NSLock()

    init(_ continuation: CheckedContinuation<T, Error>) {
        self.continuation = continuation
    }

    func resume(returning value: T) {
        take()?.resume(returning: value)
    }

    func resume(throwing error: Error) {
        take()?.resume(throwing: error)
    }

    /// Retire la continuation : seul le premier appel la reçoit.
    private func take() -> CheckedContinuation<T, Error>? {
        lock.lock()
        defer { lock.unlock() }
        let pending = continuation
        continuation = nil
        return pending
    }
}

extension ResumeOnce where T == Void {
    func resume() {
        resume(returning: ())
    }
}
