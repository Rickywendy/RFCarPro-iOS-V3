
import Foundation
import SwiftUI
import Combine
import CoreMotion
import UIKit

// MARK: - Modes de conduite

enum DriveMode: String, CaseIterable, Codable {

    case manual = "Manual"
    case line = "Line Tracking"
    case obstacle = "Obstacle"
    case smartLine = "Smart Line"
}

// MARK: - Commande enregistrée

struct DriveFrame: Codable {

    let x: Int
    let y: Int
    let speed: Int
    let horn: Bool
}

// MARK: - Trajet enregistré

struct RecordedDrive: Identifiable, Codable {

    var id = UUID()

    var name: String

    var date = Date()

    var frames: [DriveFrame]
}

// MARK: - Contrôleur principal RF-Car V3.0

final class Robot: ObservableObject {

    // MARK: - Gestionnaire Bluetooth

    let bluetooth = BluetoothManager()

    private var subscriptions =
        Set<AnyCancellable>()

    // MARK: - Informations de connexion

    @Published private(set) var ready = false

    @Published private(set) var connected = false

    @Published private(set) var connecting = false

    @Published private(set) var scanning = false

    @Published private(set) var status = "Disconnected"

    @Published private(set) var devices: [BLEDevice] = []

    @Published private(set) var seconds = 0

    // MARK: - Batterie et diagnostics

    @Published private(set) var batteryPercentage: Int?

    @Published private(set) var batteryLevel: Int?

    @Published private(set) var rssi = 0

    @Published private(set) var raw = ""

    @Published private(set) var logs: [String] = []

    @Published private(set) var transmittedPackets = 0

    @Published private(set) var receivedPackets = 0

    @Published private(set) var lastDisconnectReason = ""

    // MARK: - Commandes du robot

    @Published private(set) var x = 0

    @Published private(set) var y = 0

    @Published var speed = 30

    @Published private(set) var horn = false

    @Published private(set) var locked = true

    @Published private(set) var mode: DriveMode = .manual

    @Published private(set) var changingMode = false

    var line: Bool {

        mode == .line || mode == .smartLine
    }

    var obstacle: Bool {

        mode == .obstacle || mode == .smartLine
    }

    // MARK: - Paramètres des moteurs

    @Published var reverseSteering = false {

        didSet {
            saveSettings()
        }
    }

    @Published var reverseThrottle = false {

        didSet {
            saveSettings()
        }
    }

    // MARK: - Paramètres des joysticks

    @Published var deadZone = 5 {

        didSet {
            saveSettings()
        }
    }

    @Published var sensitivity = 100 {

        didSet {
            saveSettings()
        }
    }

    @Published var trim = 0 {

        didSet {
            saveSettings()
        }
    }

    @Published var soft = true {

        didSet {
            saveSettings()
        }
    }

    // MARK: - Paramètres de l'interface

    @Published var leftHanded = false {

        didSet {
            saveSettings()
        }
    }

    @Published var keepScreen = true {

        didSet {

            UIApplication.shared.isIdleTimerDisabled =
                keepScreen

            saveSettings()
        }
    }

    @Published var haptics = true {

        didSet {
            saveSettings()
        }
    }

    @Published var language = "System" {

        didSet {
            saveSettings()
        }
    }

    // MARK: - Capteurs de mouvement de l'iPhone

    private let motion = CMMotionManager()

    @Published private(set) var tiltActive = false

    @Published var tiltSteer = 30 {

        didSet {
            saveSettings()
        }
    }

    @Published var tiltThrottle = 30 {

        didSet {
            saveSettings()
        }
    }

    @Published var tiltInvert = false {

        didSet {
            saveSettings()
        }
    }

    @Published var tiltHold = false {

        didSet {
            saveSettings()
        }
    }

    private var neutralX: Double?

    private var neutralY: Double?

    private var filteredTiltX = 0.0

    private var filteredTiltY = 0.0

    private var lastMotionTime: TimeInterval = 0

    // MARK: - Enregistrement des trajets

    @Published private(set) var recording = false

    @Published private(set) var playing = false

    @Published var drives: [RecordedDrive] = []

    @Published var mirror = false

    @Published var loop = false

    private var recordedFrames: [DriveFrame] = []

    private var playbackFrames: [DriveFrame] = []

    private var playbackIndex = 0

    private var lastRecordingTime: TimeInterval = 0

    private var lastPlaybackTime: TimeInterval = 0

    // MARK: - Temporisateurs

    private var controlTimer: Timer?

    private var informationTimer: Timer?

    private var lastPingTime: TimeInterval = 0

    private var lastControlTime: TimeInterval = 0

    private var lastCommandTime: TimeInterval = 0

    private var lastSentSpeed: Int?

    private var lastSentHorn: Bool?

    private var pendingMode = false

    private var waitingModeTransmission = false

    private var modeChangeStartTime: TimeInterval = 0

    private var sessionStartTime: TimeInterval = 0

    private var queueBlockedSince: TimeInterval = 0

    // Intervalle du Ping Arduino : 200 ms

    private let pingInterval: TimeInterval = 0.2

    // Intervalle des commandes manuelles : 100 ms

    private let commandInterval: TimeInterval = 0.1

    // Intervalle d'enregistrement des trajets

    private let recordingInterval: TimeInterval = 0.1

    // MARK: - Temps monotone

    private var currentTime: TimeInterval {

        ProcessInfo.processInfo.systemUptime
    }

    // MARK: - Initialisation

    init() {

        loadSettings()

        loadDrives()

        observeBluetooth()

        startTimers()

        UIApplication.shared.isIdleTimerDisabled =
            keepScreen
    }

    deinit {

        controlTimer?.invalidate()

        informationTimer?.invalidate()

        motion.stopDeviceMotionUpdates()
    }

    // MARK: - Synchronisation Bluetooth

    private func observeBluetooth() {

        bluetooth.$devices

            .sink { [weak self] value in

                self?.devices = value
            }

            .store(in: &subscriptions)

        bluetooth.$status

            .sink { [weak self] value in

                self?.status = value
            }

            .store(in: &subscriptions)

        bluetooth.$isScanning

            .sink { [weak self] value in

                self?.scanning = value
            }

            .store(in: &subscriptions)

        bluetooth.$isConnecting

            .sink { [weak self] value in

                self?.connecting = value
            }

            .store(in: &subscriptions)

        bluetooth.$isConnected

            .sink { [weak self] value in

                self?.connected = value
            }

            .store(in: &subscriptions)

        bluetooth.$isReady

            .sink { [weak self] value in

                guard let self = self else {

                    return
                }

                self.ready = value

                if value {

                    self.resetLocalState()

                    self.seconds = 0

                    self.sessionStartTime =
                        self.currentTime

                    self.lastPingTime = 0

                    self.lastControlTime = 0

                    self.lastCommandTime = 0

                    self.queueBlockedSince = 0

                    self.bluetooth.addLog(
                        "Robot ready - motors locked"
                    )

                } else {

                    self.resetLocalState()
                }
            }

            .store(in: &subscriptions)

        bluetooth.$batteryPercentage

            .sink { [weak self] value in

                self?.batteryPercentage = value
            }

            .store(in: &subscriptions)

        bluetooth.$batteryLevel

            .sink { [weak self] value in

                self?.batteryLevel = value
            }

            .store(in: &subscriptions)

        bluetooth.$rssi

            .sink { [weak self] value in

                self?.rssi = value
            }

            .store(in: &subscriptions)

        bluetooth.$rawData

            .sink { [weak self] value in

                self?.raw = value
            }

            .store(in: &subscriptions)

        bluetooth.$logs

            .sink { [weak self] value in

                self?.logs = value
            }

            .store(in: &subscriptions)

        bluetooth.$transmittedPackets

            .sink { [weak self] value in

                self?.transmittedPackets = value
            }

            .store(in: &subscriptions)

        bluetooth.$receivedPackets

            .sink { [weak self] value in

                self?.receivedPackets = value
            }

            .store(in: &subscriptions)

        bluetooth.$lastDisconnectReason

            .sink { [weak self] value in

                self?.lastDisconnectReason = value
            }

            .store(in: &subscriptions)
    }

    // MARK: - Recherche Bluetooth

    func scan() {

        bluetooth.startScan()
    }

    func stopScan() {

        bluetooth.stopScan()
    }

    // MARK: - Connexion manuelle

    func connect(_ device: BLEDevice) {

        resetLocalState()

        bluetooth.connect(to: device)
    }

    // MARK: - Déconnexion manuelle

    func disconnect() {

        resetLocalState()

        bluetooth.disconnect()
    }

    func clearLogs() {

        bluetooth.clearLogs()
    }

    // MARK: - Temporisateurs principaux

    private func startTimers() {

        // Vérifier les commandes toutes les 25 ms

        let timer = Timer(

            timeInterval: 0.025,

            repeats: true

        ) { [weak self] _ in

            self?.controlCycle()
        }

        RunLoop.main.add(

            timer,

            forMode: .common
        )

        controlTimer = timer

        // Actualiser les diagnostics chaque seconde

        let infoTimer = Timer(

            timeInterval: 1,

            repeats: true

        ) { [weak self] _ in

            guard let self = self else {

                return
            }

            if self.ready {

                self.seconds = Int(

                    self.currentTime
                    - self.sessionStartTime
                )

                self.bluetooth.readSignalStrength()
            }
        }

        RunLoop.main.add(

            infoTimer,

            forMode: .common
        )

        informationTimer = infoTimer
    }

    // MARK: - Déverrouillage des moteurs

    func unlock() {

        guard ready,

              locked,

              bluetooth.transmissionIdle else {

            return
        }

        x = 0

        y = 0

        horn = false

        mode = .manual

        locked = false

        lastSentSpeed = nil

        lastSentHorn = nil

        beginModeTransition()

        feedback()

        bluetooth.addLog(
            "Motors unlocked"
        )
    }

    // MARK: - Arrêt d'urgence

    func stop() {

        resetLocalState()

        bluetooth.emergencyStop()

        feedback()

        bluetooth.addLog(
            "STOP - motors locked"
        )
    }

    // MARK: - Réinitialisation locale

    private func resetLocalState() {

        x = 0

        y = 0

        horn = false

        locked = true

        mode = .manual

        pendingMode = false

        waitingModeTransmission = false

        changingMode = false

        modeChangeStartTime = 0

        lastSentSpeed = nil

        lastSentHorn = nil

        queueBlockedSince = 0

        if recording {

            finishRecording()
        }

        playing = false

        playbackFrames.removeAll()

        playbackIndex = 0

        lastPlaybackTime = 0

        stopTiltUpdates()
    }

    // MARK: - Commandes des joysticks

    func setAxes(

        x newX: Int? = nil,

        y newY: Int? = nil
    ) {

        guard ready,

              !locked,

              !changingMode,

              !playing,

              !tiltActive,

              !line else {

            return
        }

        if let value = newX {

            x = RFProtocol.limit(

                value,

                min: -100,

                max: 100
            )
        }

        if let value = newY {

            y = RFProtocol.limit(

                value,

                min: -100,

                max: 100
            )
        }
    }

    func releaseJoysticks() {

        x = 0

        y = 0
    }

    // MARK: - Sensibilité et zone morte

    private func shape(_ value: Int) -> Int {

        let zone = RFProtocol.limit(

            deadZone,

            min: 0,

            max: 30
        )

        let amount = abs(value)

        // Ignorer les petits mouvements involontaires

        if amount <= zone {

            return 0
        }

        let normalized =

            Double(amount - zone)
            / Double(100 - zone)

        let adjusted: Double

        if soft {

            // Accélération progressive

            adjusted = pow(

                normalized,

                1.3
            )

        } else {

            adjusted = normalized
        }

        let factor = Double(

            RFProtocol.limit(

                sensitivity,

                min: 20,

                max: 100
            )

        ) / 100.0

        let sign = value < 0 ? -1.0 : 1.0

        return RFProtocol.limit(

            Int(adjusted * factor * sign * 100),

            min: -100,

            max: 100
        )
    }

    // MARK: - Conversion des axes moteurs

    private func motorAxes() -> (Int, Int) {

        // X = direction
        // Y = marche avant ou arrière

        var steering = shape(x)

        var throttle = shape(y)

        // Correction uniquement pendant un déplacement

        if throttle != 0 {

            steering += trim
        }

        if reverseSteering {

            steering = -steering
        }

        if reverseThrottle {

            throttle = -throttle
        }

        steering = RFProtocol.limit(

            steering,

            min: -100,

            max: 100
        )

        throttle = RFProtocol.limit(

            throttle,

            min: -100,

            max: 100
        )

        return (steering, throttle)
    }

    // MARK: - Klaxon

    func setHorn(_ enabled: Bool) {

        // Toujours autoriser la désactivation

        if !enabled {

            horn = false

            return
        }

        guard ready,

              !locked,

              !changingMode else {

            return
        }

        horn = true
    }

    // MARK: - Changement du mode de conduite

    func setMode(_ newMode: DriveMode) {

        guard ready,

              !locked,

              !changingMode else {

            return
        }

        if recording {

            finishRecording()
        }

        stopPlayback()

        stopTiltUpdates()

        x = 0

        y = 0

        horn = false

        // Supprimer les anciennes commandes
        // et arrêter le robot avant le changement.

        bluetooth.emergencyStop()

        mode = newMode

        beginModeTransition()

        feedback()

        bluetooth.addLog(

            "Requested mode: \(newMode.rawValue)"
        )
    }

    func setMode(

        line: Bool,

        obstacle: Bool
    ) {

        if line && obstacle {

            setMode(.smartLine)

        } else if line {

            setMode(.line)

        } else if obstacle {

            setMode(.obstacle)

        } else {

            setMode(.manual)
        }
    }

    private func beginModeTransition() {

        changingMode = true

        pendingMode = true

        waitingModeTransmission = false

        modeChangeStartTime = currentTime

        lastSentSpeed = nil

        lastSentHorn = nil
    }

    // MARK: - Commandes de changement de mode

    private func transmitMode() {

        guard bluetooth.transmissionIdle else {

            return
        }

        let value = RFProtocol.limit(

            speed,

            min: 0,

            max: 100
        )

        var commands: [String]

        switch mode {

        case .manual:

            commands = RFProtocol.manualMode()

            commands.append(

                RFProtocol.speed(value)
            )

        case .line:

            commands = RFProtocol.lineMode(

                speed: value
            )

        case .obstacle:

            commands = RFProtocol.obstacleMode(

                speed: value
            )

        case .smartLine:

            commands = RFProtocol.smartLineMode(

                speed: value
            )
        }

        // Placer le Ping avant les commandes du mode.
        // Le robot a déjà reçu les commandes STOP.

        commands.insert(

            RFProtocol.ping(),

            at: 0
        )

        if bluetooth.sendCommands(commands) {

            lastPingTime = currentTime

            pendingMode = false

            waitingModeTransmission = true

            lastSentSpeed = value

            lastSentHorn = false

            bluetooth.addLog(

                "Mode commands queued: \(mode.rawValue)"
            )
        }
    }

    // MARK: - Boucle principale

    private func controlCycle() {

        guard ready else {

            return
        }

        // Ne pas maintenir les mouvements en arrière-plan.

        guard UIApplication.shared.applicationState
                == .active else {

            if !locked {

                stop()
            }

            return
        }

        let now = currentTime

        // MARK: Sécurité du temporisateur

        if lastControlTime > 0,

           now - lastControlTime > 0.6,

           !locked {

            safetyDisconnect(

                "Control timer interrupted"
            )

            return
        }

        lastControlTime = now

        // MARK: Sécurité de l'inclinaison

        if tiltActive,

           lastMotionTime > 0,

           now - lastMotionTime > 0.35 {

            stop()

            bluetooth.addLog(

                "Safety: motion data timeout"
            )

            return
        }

        // MARK: Surveillance de la transmission

        if bluetooth.transmissionIdle {

            queueBlockedSince = 0

        } else {

            if queueBlockedSince == 0 {

                queueBlockedSince = now
            }

            if now - queueBlockedSince > 0.75 {

                safetyDisconnect(

                    "Bluetooth transmission stalled"
                )

                return
            }
        }

        // MARK: Changement de mode

        if changingMode {

            if now - modeChangeStartTime > 1.5 {

                safetyDisconnect(

                    "Mode transition timeout"
                )

                return
            }

            if pendingMode {

                transmitMode()

                return
            }

            if waitingModeTransmission {

                guard bluetooth.transmissionIdle else {

                    return
                }

                waitingModeTransmission = false

                changingMode = false

                modeChangeStartTime = 0

                bluetooth.addLog(

                    "Mode commands transmitted: \(mode.rawValue)"
                )
            }
        }

        // MARK: Ping Bluetooth toutes les 200 ms

        // Ne pas accumuler les Ping dans une file bloquée.

        if now - lastPingTime >= pingInterval,

           bluetooth.transmissionIdle {

            if bluetooth.sendPing() {

                lastPingTime = now
            }
        }

        // Si aucun nouveau Ping ne peut être mis
        // en transmission, fermer la connexion.

        if !locked,

           lastPingTime > 0,

           now - lastPingTime > 0.8 {

            safetyDisconnect(

                "Ping transmission delayed"
            )

            return
        }

        // Continuer le Ping lorsque les moteurs
        // sont verrouillés, sans envoyer de mouvement.

        guard !locked else {

            return
        }

        // MARK: Enregistrement

        if recording,

           now - lastRecordingTime
                >= recordingInterval {

            lastRecordingTime = now

            captureFrame()
        }

        // MARK: Reproduction d'un trajet

        if playing,

           now - lastPlaybackTime
                >= recordingInterval,

           bluetooth.transmissionIdle {

            lastPlaybackTime = now

            updatePlayback()
        }

        // MARK: Commandes de conduite

        guard now - lastCommandTime
                >= commandInterval else {

            return
        }

        guard bluetooth.transmissionIdle else {

            return
        }

        lastCommandTime = now

        let currentSpeed = RFProtocol.limit(

            speed,

            min: 0,

            max: 100
        )

        var commands: [String] = []

        // Appliquer immédiatement la nouvelle
        // limite de vitesse avant les axes moteurs.

        if lastSentSpeed != currentSpeed {

            commands.append(

                RFProtocol.speed(currentSpeed)
            )
        }

        if line {

            // En Line Tracking et Smart Line,
            // Arduino gère directement les moteurs.
            //
            // Ne pas transmettre X et Y en boucle.

        } else {

            let axes = motorAxes()

            commands.append(

                RFProtocol.steering(

                    currentSpeed == 0 ? 0 : axes.0
                )
            )

            commands.append(

                RFProtocol.throttle(

                    currentSpeed == 0 ? 0 : axes.1
                )
            )
        }

        // Envoyer le klaxon uniquement
        // lorsque son état change.

        if lastSentHorn != horn {

            commands.append(

                RFProtocol.horn(horn)
            )
        }

        if !commands.isEmpty {

            if bluetooth.sendCommands(commands) {

                lastSentSpeed = currentSpeed

                lastSentHorn = horn
            }
        }
    }

    // MARK: - Déconnexion de sécurité

    private func safetyDisconnect(
        _ reason: String
    ) {

        resetLocalState()

        bluetooth.addLog(

            "Safety disconnect: \(reason)"
        )

        // La déconnexion tente d'envoyer STOP
        // avant de fermer la liaison.
        //
        // Si la transmission est impossible,
        // le watchdog Arduino doit arrêter le robot.

        bluetooth.disconnect()
    }

    // MARK: - Pilotage par inclinaison

    func startTilt() {

        guard ready,

              !locked,

              !changingMode,

              !line,

              !tiltActive,

              motion.isDeviceMotionAvailable else {

            return
        }

        stopPlayback()

        x = 0

        y = 0

        neutralX = nil

        neutralY = nil

        filteredTiltX = 0

        filteredTiltY = 0

        lastMotionTime = currentTime

        tiltActive = true

        motion.deviceMotionUpdateInterval = 0.05

        motion.startDeviceMotionUpdates(

            to: .main

        ) { [weak self] data, error in

            guard let self = self,

                  self.tiltActive else {

                return
            }

            if error != nil {

                self.stop()

                return
            }

            guard let data = data else {

                return
            }

            self.processMotion(data)
        }

        bluetooth.addLog(

            "Tilt control activated"
        )
    }

    // MARK: - Calcul des angles de l'iPhone

    private func processMotion(
        _ data: CMDeviceMotion
    ) {

        guard ready,

              !locked,

              !changingMode else {

            stopTiltUpdates()

            return
        }

        lastMotionTime = currentTime

        let gravity = data.gravity

        var gx = gravity.x

        var gy = gravity.y

        // Adapter les axes à l'orientation de l'écran.

        let orientation =

            UIApplication.shared.connectedScenes

                .compactMap {

                    $0 as? UIWindowScene
                }

                .first {

                    $0.activationState
                        == .foregroundActive
                }?

                .interfaceOrientation

                ?? .portrait

        switch orientation {

        case .landscapeLeft:

            gx = -gravity.y

            gy = gravity.x

        case .landscapeRight:

            gx = gravity.y

            gy = -gravity.x

        case .portraitUpsideDown:

            gx = -gravity.x

            gy = -gravity.y

        default:

            break
        }

        let angleX =

            asin(max(-1.0, min(1.0, gx)))

            * 180 / Double.pi

        let angleY =

            asin(max(-1.0, min(1.0, gy)))

            * 180 / Double.pi

        // La position initiale devient
        // la position neutre.

        if neutralX == nil || neutralY == nil {

            neutralX = angleX

            neutralY = angleY

            x = 0

            y = 0

            return
        }

        let deltaX =

            angleX - (neutralX ?? angleX)

        let deltaY =

            angleY - (neutralY ?? angleY)

        let steerAngle = Double(

            max(5, tiltSteer)
        )

        let throttleAngle = Double(

            max(5, tiltThrottle)
        )

        var targetX =

            (-deltaX / steerAngle) * 100

        var targetY =

            (-deltaY / throttleAngle) * 100

        if tiltInvert {

            targetY = -targetY
        }

        targetX = max(

            -100,

            min(100, targetX)
        )

        targetY = max(

            -100,

            min(100, targetY)
        )

        // Filtrer les petites variations
        // pour rendre le mouvement plus stable.

        filteredTiltX =

            filteredTiltX * 0.65

            + targetX * 0.35

        filteredTiltY =

            filteredTiltY * 0.65

            + targetY * 0.35

        x = Int(filteredTiltX)

        y = Int(filteredTiltY)
    }

    // MARK: - Calibration de l'inclinaison

    func calibrateTilt() {

        neutralX = nil

        neutralY = nil

        filteredTiltX = 0

        filteredTiltY = 0

        x = 0

        y = 0

        feedback()

        bluetooth.addLog(

            "Tilt neutral position reset"
        )
    }

    // MARK: - Arrêt de l'inclinaison

    func stopTilt() {

        guard tiltActive else {

            return
        }

        stopTiltUpdates()

        // Arrêter et verrouiller les moteurs
        // lorsque le pilotage par inclinaison prend fin.

        stop()

        bluetooth.addLog(

            "Tilt control stopped"
        )
    }

    private func stopTiltUpdates() {

        motion.stopDeviceMotionUpdates()

        tiltActive = false

        lastMotionTime = 0

        neutralX = nil

        neutralY = nil

        filteredTiltX = 0

        filteredTiltY = 0

        x = 0

        y = 0
    }

    // MARK: - Enregistrement des trajets

    func toggleRecording() {

        if recording {

            finishRecording()

        } else {

            startRecording()
        }
    }

    func startRecording() {

        guard ready,

              !locked,

              !changingMode,

              !line,

              !playing,

              !recording else {

            return
        }

        recordedFrames.removeAll()

        lastRecordingTime = 0

        recording = true

        bluetooth.addLog(

            "Drive recording started"
        )

        feedback()
    }

    private func captureFrame() {

        guard recording else {

            return
        }

        // Limiter chaque trajet à environ 10 minutes.

        guard recordedFrames.count < 6000 else {

            finishRecording()

            return
        }

        let frame = DriveFrame(

            x: x,

            y: y,

            speed: speed,

            horn: horn
        )

        recordedFrames.append(frame)
    }

    func finishRecording() {

        guard recording else {

            return
        }

        recording = false

        if !recordedFrames.isEmpty {

            let drive = RecordedDrive(

                name: "Drive \(drives.count + 1)",

                frames: recordedFrames
            )

            drives.append(drive)

            saveDrives()
        }

        recordedFrames.removeAll()

        bluetooth.addLog(

            "Drive recording stopped"
        )
    }

    // MARK: - Reproduction des trajets

    func play(_ drive: RecordedDrive) {

        guard ready,

              !locked,

              !changingMode,

              !recording,

              !drive.frames.isEmpty else {

            return
        }

        stopTiltUpdates()

        // Activer le mode manuel avant la reproduction.

        setMode(.manual)

        playbackFrames = drive.frames

        playbackIndex = 0

        lastPlaybackTime = 0

        playing = true

        bluetooth.addLog(

            "Playback requested: \(drive.name)"
        )
    }

    private func updatePlayback() {

        guard playing,

              !changingMode else {

            return
        }

        if playbackIndex >= playbackFrames.count {

            if loop {

                playbackIndex = 0

            } else {

                stop()

                bluetooth.addLog(

                    "Playback completed"
                )

                return
            }
        }

        let frame =

            playbackFrames[playbackIndex]

        // Inversion horizontale du trajet

        x = mirror ? -frame.x : frame.x

        y = frame.y

        speed = RFProtocol.limit(

            frame.speed,

            min: 0,

            max: 100
        )

        horn = frame.horn

        playbackIndex += 1
    }

    func stopPlayback() {

        playing = false

        playbackFrames.removeAll()

        playbackIndex = 0

        lastPlaybackTime = 0

        x = 0

        y = 0

        horn = false
    }

    // MARK: - Suppression des trajets

    func deleteDrives(at offsets: IndexSet) {

        drives.remove(atOffsets: offsets)

        saveDrives()
    }

    func deleteDrive(_ drive: RecordedDrive) {

        drives.removeAll {

            $0.id == drive.id
        }

        saveDrives()
    }

    func renameDrive(

        _ drive: RecordedDrive,

        newName: String
    ) {

        let name = newName.trimmingCharacters(

            in: .whitespacesAndNewlines
        )

        guard !name.isEmpty else {

            return
        }

        guard let index = drives.firstIndex(

            where: {

                $0.id == drive.id
            }

        ) else {

            return
        }

        drives[index].name = name

        saveDrives()
    }

    // MARK: - Sauvegarde des trajets

    private func saveDrives() {

        if let data =

            try? JSONEncoder().encode(drives) {

            UserDefaults.standard.set(

                data,

                forKey: "RFCarV3.RecordedDrives"
            )
        }
    }

    private func loadDrives() {

        guard let data =

            UserDefaults.standard.data(

                forKey: "RFCarV3.RecordedDrives"
            )

        else {

            return
        }

        if let saved =

            try? JSONDecoder().decode(

                [RecordedDrive].self,

                from: data
            ) {

            drives = saved
        }
    }

    // MARK: - Structure des paramètres sauvegardés

    private struct SavedSettings: Codable {

        var reverseSteering: Bool

        var reverseThrottle: Bool

        var deadZone: Int

        var sensitivity: Int

        var trim: Int

        var soft: Bool

        var leftHanded: Bool

        var keepScreen: Bool

        var haptics: Bool

        var language: String

        var tiltSteer: Int

        var tiltThrottle: Int

        var tiltInvert: Bool

        var tiltHold: Bool
    }

    private var loadingSettings = false

    // MARK: - Sauvegarde automatique des paramètres

    private func saveSettings() {

        guard !loadingSettings else {

            return
        }

        let settings = SavedSettings(

            reverseSteering: reverseSteering,

            reverseThrottle: reverseThrottle,

            deadZone: deadZone,

            sensitivity: sensitivity,

            trim: trim,

            soft: soft,

            leftHanded: leftHanded,

            keepScreen: keepScreen,

            haptics: haptics,

            language: language,

            tiltSteer: tiltSteer,

            tiltThrottle: tiltThrottle,

            tiltInvert: tiltInvert,

            tiltHold: tiltHold
        )

        if let data =

            try? JSONEncoder().encode(settings) {

            UserDefaults.standard.set(

                data,

                forKey: "RFCarV3.Settings"
            )
        }
    }

    // MARK: - Chargement des paramètres

    private func loadSettings() {

        guard let data =

            UserDefaults.standard.data(

                forKey: "RFCarV3.Settings"
            ),

            let settings =

                try? JSONDecoder().decode(

                    SavedSettings.self,

                    from: data
                )

        else {

            return
        }

        loadingSettings = true

        reverseSteering =
            settings.reverseSteering

        reverseThrottle =
            settings.reverseThrottle

        deadZone = settings.deadZone

        sensitivity = settings.sensitivity

        trim = settings.trim

        soft = settings.soft

        leftHanded = settings.leftHanded

        keepScreen = settings.keepScreen

        haptics = settings.haptics

        language = settings.language

        tiltSteer = settings.tiltSteer

        tiltThrottle = settings.tiltThrottle

        tiltInvert = settings.tiltInvert

        tiltHold = settings.tiltHold

        loadingSettings = false
    }

    // MARK: - Retour haptique

    private func feedback() {

        guard haptics else {

            return
        }

        let generator =

            UIImpactFeedbackGenerator(

                style: .light
            )

        generator.impactOccurred()
    }

    // MARK: - Application inactive

    func applicationInactive() {

        resetLocalState()

        bluetooth.addLog(

            "Safety: application inactive"
        )

        // Déconnecter le robot pour éviter qu'une
        // suspension iOS laisse des commandes en attente.

        bluetooth.disconnect()
    }
}
