
import Foundation
import CoreBluetooth
import Combine

// MARK: - Appareil Bluetooth détecté

struct BLEDevice: Identifiable {

    let id: UUID
    let name: String
    let peripheral: CBPeripheral
    let rssi: Int
}

// MARK: - Gestionnaire Bluetooth

final class BluetoothManager: NSObject,
                              ObservableObject,
                              CBCentralManagerDelegate,
                              CBPeripheralDelegate {

    // MARK: - Informations publiques

    @Published private(set) var devices: [BLEDevice] = []

    @Published private(set) var isConnected = false
    @Published private(set) var isReady = false
    @Published private(set) var isScanning = false
    @Published private(set) var isConnecting = false

    @Published private(set) var status = "Disconnected"

    @Published private(set) var deviceName = ""

    @Published private(set) var rssi = 0

    @Published private(set) var batteryPercentage: Int?
    @Published private(set) var batteryLevel: Int?

    @Published private(set) var rawData = ""

    @Published private(set) var logs: [String] = []

    @Published private(set) var transmittedPackets = 0
    @Published private(set) var receivedPackets = 0

    @Published private(set) var lastDisconnectReason = ""

    // MARK: - Variables privées

    private var central: CBCentralManager!

    private var peripheral: CBPeripheral?

    private var writeCharacteristic: CBCharacteristic?

    private var notifyCharacteristic: CBCharacteristic?

    private var receiveBuffer = Data()

    private var commandQueue: [Data] = []

    private var awaitingResponse = false

    private var pendingCharacteristics = 0

    private var waitingForNotification = false

    private var disconnectRequested = false

    private var connectionTimer: Timer?

    private var disconnectTimer: Timer?

    private var transmissionTimer: Timer?

    private var lastWriteTime: TimeInterval = 0

    private var lastReceivedTime: TimeInterval = 0

    private var connectionStartTime: TimeInterval = 0

    private var responseStartTime: TimeInterval = 0

    // Intervalle minimal entre deux écritures BLE

    private let writeInterval: TimeInterval = 0.025

    // Limiter les commandes en attente

    private let maximumQueueSize = 16

    // Identifiants Bluetooth RF-Car

    private let serviceUUID = CBUUID(
        string: "FFE0"
    )

    private let characteristic1 = CBUUID(
        string: "FFE1"
    )

    private let characteristic2 = CBUUID(
        string: "FFE2"
    )

    // MARK: - Initialisation

    override init() {

        super.init()

        central = CBCentralManager(

            delegate: self,

            queue: nil
        )

        startTransmissionTimer()
    }

    deinit {

        connectionTimer?.invalidate()

        disconnectTimer?.invalidate()

        transmissionTimer?.invalidate()
    }

    // MARK: - Temps actuel

    private var currentTime: TimeInterval {

        ProcessInfo.processInfo.systemUptime
    }

    // MARK: - Journal Bluetooth

    func addLog(_ message: String) {

        let formatter = DateFormatter()

        formatter.dateFormat = "HH:mm:ss.SSS"

        let time = formatter.string(
            from: Date()
        )

        logs.append(
            "[\(time)] \(message)"
        )

        // Conserver les 500 derniers événements

        if logs.count > 500 {

            logs.removeFirst(
                logs.count - 500
            )
        }
    }

    func clearLogs() {

        logs.removeAll()
    }

    // MARK: - Temporisateur de transmission

    private func startTransmissionTimer() {

        let timer = Timer(

            timeInterval: 0.025,

            repeats: true

        ) { [weak self] _ in

            guard let self = self else {
                return
            }

            self.checkWriteTimeout()

            self.pump()
        }

        RunLoop.main.add(

            timer,

            forMode: .common
        )

        transmissionTimer = timer
    }

    // MARK: - Recherche Bluetooth

    func startScan() {

        guard central.state == .poweredOn else {

            status = "Bluetooth unavailable"

            addLog("Bluetooth is not powered on")

            return
        }

        guard peripheral == nil,
              !isConnecting else {

            return
        }

        devices.removeAll()

        isScanning = true

        status = "Scanning"

        central.scanForPeripherals(

            withServices: nil,

            options: [

                CBCentralManagerScanOptionAllowDuplicatesKey:
                    false
            ]
        )

        addLog("BLE scan started")
    }

    func stopScan() {

        central.stopScan()

        isScanning = false

        if peripheral == nil {

            status = "Disconnected"
        }
    }

    // MARK: - Connexion manuelle

    func connect(to device: BLEDevice) {

        guard central.state == .poweredOn,

              peripheral == nil,

              !isConnecting else {

            return
        }

        stopScan()

        resetCommunication()

        peripheral = device.peripheral

        peripheral?.delegate = self

        deviceName = device.name

        isConnecting = true

        status = "Connecting"

        transmittedPackets = 0

        receivedPackets = 0

        lastDisconnectReason = ""

        addLog(
            "Connecting to \(device.name)"
        )

        addLog(
            "Device UUID: \(device.id)"
        )

        central.connect(

            device.peripheral,

            options: nil
        )

        // Annuler une connexion trop longue

        connectionTimer = Timer.scheduledTimer(

            withTimeInterval: 15,

            repeats: false

        ) { [weak self] _ in

            guard let self = self,

                  !self.isReady,

                  let device = self.peripheral else {

                return
            }

            self.addLog("Connection timeout")

            self.lastDisconnectReason =
                "Connection timeout"

            self.disconnectRequested = true

            self.central.cancelPeripheralConnection(
                device
            )
        }
    }

    // MARK: - Déconnexion sécurisée

    func disconnect() {

        guard let device = peripheral else {

            return
        }

        guard !disconnectRequested else {

            return
        }

        disconnectRequested = true

        status = "Disconnecting"

        addLog(
            "Manual disconnection requested"
        )

        // Supprimer les anciennes commandes

        commandQueue.removeAll()

        if isReady {

            // Envoyer STOP avant la déconnexion

            for command in RFProtocol.emergencyStop() {

                commandQueue.append(

                    RFProtocol.encode(command)
                )
            }

            pump()

            // Limiter le délai avant la fermeture

            disconnectTimer = Timer.scheduledTimer(

                withTimeInterval: 0.8,

                repeats: false

            ) { [weak self] _ in

                guard let self = self,

                      self.peripheral === device else {

                    return
                }

                self.central.cancelPeripheralConnection(
                    device
                )
            }

        } else {

            central.cancelPeripheralConnection(
                device
            )
        }
    }

    // MARK: - Envoi d'une commande

    @discardableResult
    func send(_ command: String) -> Bool {

        guard isReady,

              !disconnectRequested else {

            return false
        }

        guard commandQueue.count <
                maximumQueueSize else {

            return false
        }

        commandQueue.append(

            RFProtocol.encode(command)
        )

        pump()

        return true
    }

    // MARK: - Envoi de plusieurs commandes

    @discardableResult
    func sendCommands(
        _ commands: [String]
    ) -> Bool {

        guard isReady,

              !disconnectRequested else {

            return false
        }

        guard commandQueue.count + commands.count
                <= maximumQueueSize else {

            return false
        }

        for command in commands {

            commandQueue.append(

                RFProtocol.encode(command)
            )
        }

        pump()

        return true
    }

    // MARK: - Ping Bluetooth prioritaire

    @discardableResult
    func sendPing() -> Bool {

        guard isReady,

              !disconnectRequested else {

            return false
        }

        let packet = RFProtocol.encode(

            RFProtocol.ping()
        )

        // Éviter plusieurs Ping dans la file

        if commandQueue.contains(packet) {

            return false
        }

        guard commandQueue.count <
                maximumQueueSize else {

            return false
        }

        // Conserver l'ordre des commandes STOP
        // et des changements de mode.

        commandQueue.append(packet)

        pump()

        return true
    }

    // MARK: - Arrêt prioritaire

    func emergencyStop() {

        guard isReady else {

            return
        }

        // Supprimer les mouvements non transmis

        commandQueue.removeAll()

        for command in RFProtocol.emergencyStop() {

            commandQueue.append(

                RFProtocol.encode(command)
            )
        }

        pump()

        addLog("Emergency STOP queued")
    }

    // MARK: - État de la file de transmission

    var queuedCommands: Int {

        commandQueue.count
    }

    var transmissionIdle: Bool {

        commandQueue.isEmpty
        && !awaitingResponse
    }

    var secondsSinceLastReception: Double? {

        guard lastReceivedTime > 0 else {

            return nil
        }

        return currentTime - lastReceivedTime
    }

    var secondsSinceLastTransmission: Double? {

        guard lastWriteTime > 0 else {

            return nil
        }

        return currentTime - lastWriteTime
    }

    // MARK: - Transmission Bluetooth contrôlée

    func pump() {

        guard let device = peripheral,

              let characteristic = writeCharacteristic,

              isReady,

              device.state == .connected else {

            return
        }

        // Attendre la confirmation précédente

        guard !awaitingResponse else {

            return
        }

        // Vérifier les commandes en attente

        if commandQueue.isEmpty {

            if disconnectRequested {

                central.cancelPeripheralConnection(
                    device
                )
            }

            return
        }

        // Respecter le délai entre deux écritures

        guard currentTime - lastWriteTime
                >= writeInterval else {

            return
        }

        let type: CBCharacteristicWriteType

        // Utiliser l'écriture sans réponse
        // uniquement si elle est disponible.

        if characteristic.properties.contains(
            .writeWithoutResponse
        ) {

            guard device.canSendWriteWithoutResponse else {

                return
            }

            type = .withoutResponse

        } else if characteristic.properties.contains(
            .write
        ) {

            type = .withResponse

        } else {

            addLog(
                "Characteristic is not writable"
            )

            central.cancelPeripheralConnection(
                device
            )

            return
        }

        let data = commandQueue[0]

        let maximumLength =
            device.maximumWriteValueLength(
                for: type
            )

        guard data.count <= maximumLength else {

            commandQueue.removeFirst()

            addLog("BLE packet too large")

            emergencyStop()

            return
        }

        commandQueue.removeFirst()

        if type == .withResponse {

            awaitingResponse = true

            responseStartTime = currentTime
        }

        lastWriteTime = currentTime

        // Envoyer la commande au module BLE

        device.writeValue(

            data,

            for: characteristic,

            type: type
        )

        transmittedPackets += 1
    }

    // MARK: - Délai de confirmation Bluetooth

    private func checkWriteTimeout() {

        guard awaitingResponse,

              responseStartTime > 0 else {

            return
        }

        if currentTime - responseStartTime > 0.8 {

            addLog("BLE write response timeout")

            lastDisconnectReason =
                "BLE write response timeout"

            commandQueue.removeAll()

            awaitingResponse = false

            responseStartTime = 0

            // Fermer une communication bloquée.
            // Le watchdog Arduino arrête les moteurs.

            if let device = peripheral {

                disconnectRequested = true

                isReady = false

                central.cancelPeripheralConnection(
                    device
                )
            }
        }
    }

    // MARK: - Réception des données Arduino

    private func processReceivedData(
        _ data: Data
    ) {

        lastReceivedTime = currentTime

        receivedPackets += 1

        rawData = String(

            decoding: data,

            as: UTF8.self
        )

        // Les notifications peuvent contenir
        // des messages incomplets ou multiples.

        receiveBuffer.append(data)

        // Rechercher le caractère LF : 0x0A.
        // Compatible avec les messages CRLF.

        while let newline =
                receiveBuffer.firstIndex(of: 10) {

            let packet = receiveBuffer.prefix(
                upTo: newline
            )

            let message = String(

                decoding: packet,

                as: UTF8.self
            )

            receiveBuffer.removeSubrange(
                ...newline
            )

            // Décoder la batterie réelle du robot

            if let battery =
                RFProtocol.decodeBattery(message) {

                batteryLevel = battery.level

                batteryPercentage =
                    battery.percentage
            }
        }

        // Protection contre un message trop long

        if receiveBuffer.count > 512 {

            receiveBuffer.removeAll()

            addLog("RX buffer reset")
        }
    }

    // MARK: - Puissance du signal Bluetooth

    func readSignalStrength() {

        guard isConnected,

              peripheral?.state == .connected else {

            return
        }

        peripheral?.readRSSI()
    }

    // MARK: - Réinitialisation de la communication

    private func resetCommunication() {

        connectionTimer?.invalidate()

        connectionTimer = nil

        disconnectTimer?.invalidate()

        disconnectTimer = nil

        writeCharacteristic = nil

        notifyCharacteristic = nil

        awaitingResponse = false

        pendingCharacteristics = 0

        waitingForNotification = false

        disconnectRequested = false

        commandQueue.removeAll()

        receiveBuffer.removeAll()

        batteryLevel = nil

        batteryPercentage = nil

        lastWriteTime = 0

        lastReceivedTime = 0

        connectionStartTime = 0

        responseStartTime = 0

        rawData = ""

        rssi = 0

        isReady = false

        isConnected = false

        isConnecting = false
    }

    // MARK: - État Bluetooth de l'iPhone

    func centralManagerDidUpdateState(
        _ central: CBCentralManager
    ) {

        switch central.state {

        case .poweredOn:

            status = "Bluetooth ready"

            addLog("Bluetooth powered ON")

        case .poweredOff:

            stopScan()

            resetCommunication()

            peripheral = nil

            status = "Bluetooth OFF"

            addLog("Bluetooth powered OFF")

        case .unauthorized:

            stopScan()

            resetCommunication()

            peripheral = nil

            status = "Bluetooth unauthorized"

            addLog("Bluetooth permission denied")

        case .unsupported:

            status = "Bluetooth unsupported"

            addLog("BLE unsupported")

        case .resetting:

            stopScan()

            resetCommunication()

            peripheral = nil

            status = "Bluetooth resetting"

            addLog("Bluetooth system resetting")

        case .unknown:

            status = "Bluetooth unknown"

        @unknown default:

            status = "Bluetooth error"
        }
    }

    // MARK: - Appareil Bluetooth découvert

    func centralManager(

        _ central: CBCentralManager,

        didDiscover peripheral: CBPeripheral,

        advertisementData: [String: Any],

        rssi RSSI: NSNumber
    ) {

        guard isScanning else {

            return
        }

        let advertisedName =
            advertisementData[
                CBAdvertisementDataLocalNameKey
            ] as? String

        let name = advertisedName

            ?? peripheral.name

            ?? "Unknown BLE device"

        let device = BLEDevice(

            id: peripheral.identifier,

            name: name,

            peripheral: peripheral,

            rssi: RSSI.intValue
        )

        if let index = devices.firstIndex(

            where: {
                $0.id == device.id
            }

        ) {

            devices[index] = device

        } else {

            devices.append(device)
        }

        devices.sort {

            $0.rssi > $1.rssi
        }
    }

    // MARK: - Connexion Bluetooth réussie

    func centralManager(

        _ central: CBCentralManager,

        didConnect peripheral: CBPeripheral
    ) {

        guard self.peripheral === peripheral else {

            central.cancelPeripheralConnection(
                peripheral
            )

            return
        }

        guard !disconnectRequested else {

            central.cancelPeripheralConnection(
                peripheral
            )

            return
        }

        isConnected = true

        connectionStartTime = currentTime

        status = "Discovering services"

        peripheral.delegate = self

        addLog("BLE connected")

        // Rechercher le service RF-Car

        peripheral.discoverServices(

            [serviceUUID]
        )
    }

    // MARK: - Échec de connexion

    func centralManager(

        _ central: CBCentralManager,

        didFailToConnect peripheral: CBPeripheral,

        error: Error?
    ) {

        guard self.peripheral === peripheral else {

            return
        }

        if let error = error {

            let nsError = error as NSError

            addLog(

                "Connection failed: \(nsError.localizedDescription)"
            )

            addLog(

                "Error domain: \(nsError.domain)"
            )

            addLog(

                "Error code: \(nsError.code)"
            )

            lastDisconnectReason =
                nsError.localizedDescription

        } else {

            addLog("Connection failed")

            lastDisconnectReason =
                "Unknown connection failure"
        }

        resetCommunication()

        self.peripheral = nil

        status = "Connection failed"
    }

    // MARK: - Déconnexion Bluetooth

    func centralManager(

        _ central: CBCentralManager,

        didDisconnectPeripheral peripheral: CBPeripheral,

        error: Error?
    ) {

        guard self.peripheral === peripheral else {

            return
        }

        // Informations utiles pour identifier
        // une déconnexion après 30 secondes.

        if connectionStartTime > 0 {

            let duration =
                currentTime - connectionStartTime

            addLog(

                String(
                    format: "Connection duration: %.2f seconds",
                    duration
                )
            )
        }

        addLog(

            "TX packets: \(transmittedPackets)"
        )

        addLog(

            "RX packets: \(receivedPackets)"
        )

        addLog(

            "Last RSSI: \(rssi) dBm"
        )

        addLog(

            "Pending commands: \(commandQueue.count)"
        )

        if let elapsed =
            secondsSinceLastReception {

            addLog(

                String(
                    format: "Last RX: %.2f seconds ago",
                    elapsed
                )
            )
        }

        if let elapsed =
            secondsSinceLastTransmission {

            addLog(

                String(
                    format: "Last TX: %.2f seconds ago",
                    elapsed
                )
            )
        }

        if let error = error {

            let nsError = error as NSError

            lastDisconnectReason =
                nsError.localizedDescription

            addLog(

                "Disconnected: \(nsError.localizedDescription)"
            )

            addLog(

                "Error domain: \(nsError.domain)"
            )

            addLog(

                "Error code: \(nsError.code)"
            )

        } else {

            if lastDisconnectReason.isEmpty {

                lastDisconnectReason =
                    disconnectRequested

                    ? "Local disconnection"

                    : "Disconnected without error"
            }

            addLog(lastDisconnectReason)
        }

        resetCommunication()

        self.peripheral = nil

        status = "Disconnected"

        // Ne jamais reconnecter automatiquement.
        // Le robot restera verrouillé.
    }

    // MARK: - Recherche des services

    func peripheral(

        _ peripheral: CBPeripheral,

        didDiscoverServices error: Error?
    ) {

        guard self.peripheral === peripheral,

              !disconnectRequested else {

            return
        }

        if let error = error {

            addLog(

                "Service error: \(error.localizedDescription)"
            )

            disconnect()

            return
        }

        let services = peripheral.services ?? []

        let matchingServices = services.filter {

            $0.uuid == serviceUUID
        }

        guard !matchingServices.isEmpty else {

            addLog("FFE0 service not found")

            disconnect()

            return
        }

        pendingCharacteristics =
            matchingServices.count

        for service in matchingServices {

            addLog(

                "Service found: \(service.uuid)"
            )

            peripheral.discoverCharacteristics(

                [
                    characteristic1,
                    characteristic2
                ],

                for: service
            )
        }
    }

    // MARK: - Recherche des caractéristiques

    func peripheral(

        _ peripheral: CBPeripheral,

        didDiscoverCharacteristicsFor service: CBService,

        error: Error?
    ) {

        guard self.peripheral === peripheral,

              !disconnectRequested else {

            return
        }

        if let error = error {

            addLog(

                "Characteristic error: \(error.localizedDescription)"
            )

            disconnect()

            return
        }

        for characteristic in service.characteristics ?? [] {

            addLog(

                "Characteristic: \(characteristic.uuid)"
            )

            addLog(

                "Properties: \(characteristic.properties.rawValue)"
            )

            let writable =
                characteristic.properties.contains(.write)

                ||

                characteristic.properties.contains(
                    .writeWithoutResponse
                )

            // FFE1 reste prioritaire si elle
            // permet effectivement l'écriture.

            if characteristic.uuid == characteristic1,

               writable {

                writeCharacteristic =
                    characteristic

            } else if characteristic.uuid == characteristic2,

                      writable,

                      writeCharacteristic == nil {

                writeCharacteristic =
                    characteristic
            }

            // Réception des données sur FFE1

            if characteristic.uuid == characteristic1 {

                if characteristic.properties.contains(.notify)

                    ||

                    characteristic.properties.contains(.indicate) {

                    notifyCharacteristic =
                        characteristic
                }
            }
        }

        pendingCharacteristics -= 1

        guard pendingCharacteristics <= 0 else {

            return
        }

        guard let tx = writeCharacteristic else {

            addLog("No writable characteristic")

            disconnect()

            return
        }

        addLog(

            "TX selected: \(tx.uuid)"
        )

        if tx.properties.contains(
            .writeWithoutResponse
        ) {

            addLog("Write type: without response")

        } else {

            addLog("Write type: with response")
        }

        if let notification = notifyCharacteristic {

            waitingForNotification = true

            addLog(

                "RX selected: \(notification.uuid)"
            )

            peripheral.setNotifyValue(

                true,

                for: notification
            )

        } else {

            addLog("Battery notifications unavailable")

            finishConnection()
        }
    }

    // MARK: - Activation des notifications

    func peripheral(

        _ peripheral: CBPeripheral,

        didUpdateNotificationStateFor
        characteristic: CBCharacteristic,

        error: Error?
    ) {

        guard self.peripheral === peripheral,

              waitingForNotification,

              characteristic.uuid ==
                notifyCharacteristic?.uuid,

              !disconnectRequested else {

            return
        }

        waitingForNotification = false

        if let error = error {

            addLog(

                "Notification error: \(error.localizedDescription)"
            )

        } else {

            addLog(

                "Notifications enabled: \(characteristic.isNotifying)"
            )
        }

        finishConnection()
    }

    // MARK: - Initialisation sécurisée du robot

    private func finishConnection() {

        guard writeCharacteristic != nil,

              !disconnectRequested else {

            return
        }

        connectionTimer?.invalidate()

        connectionTimer = nil

        // Préparer STOP avant d'autoriser Robot.swift
        // à commencer les transmissions.

        commandQueue.removeAll()

        for command in RFProtocol.initializeRobot() {

            commandQueue.append(

                RFProtocol.encode(command)
            )
        }

        isConnecting = false

        isReady = true

        status = "Connected"

        addLog("RF-Car communication ready")

        addLog("Safe initialization queued")

        pump()
    }

    // MARK: - Notification reçue

    func peripheral(

        _ peripheral: CBPeripheral,

        didUpdateValueFor characteristic: CBCharacteristic,

        error: Error?
    ) {

        guard self.peripheral === peripheral else {

            return
        }

        if let error = error {

            addLog(

                "RX error: \(error.localizedDescription)"
            )

            return
        }

        guard characteristic.uuid == characteristic1,

              let data = characteristic.value,

              !data.isEmpty else {

            return
        }

        processReceivedData(data)
    }

    // MARK: - Confirmation d'écriture

    func peripheral(

        _ peripheral: CBPeripheral,

        didWriteValueFor characteristic: CBCharacteristic,

        error: Error?
    ) {

        guard self.peripheral === peripheral else {

            return
        }

        awaitingResponse = false

        responseStartTime = 0

        if let error = error {

            addLog(

                "TX error: \(error.localizedDescription)"
            )

            lastDisconnectReason =
                error.localizedDescription

            commandQueue.removeAll()

            disconnectRequested = true

            isReady = false

            central.cancelPeripheralConnection(
                peripheral
            )

            return
        }

        pump()
    }

    // MARK: - Canal Bluetooth disponible

    func peripheralIsReady(

        toSendWriteWithoutResponse peripheral: CBPeripheral
    ) {

        guard self.peripheral === peripheral else {

            return
        }

        pump()
    }

    // MARK: - Réception de la puissance du signal

    func peripheral(

        _ peripheral: CBPeripheral,

        didReadRSSI RSSI: NSNumber,

        error: Error?
    ) {

        guard self.peripheral === peripheral else {

            return
        }

        if error == nil {

            rssi = RSSI.intValue
        }
    }
}
