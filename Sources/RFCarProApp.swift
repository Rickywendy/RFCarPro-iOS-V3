
import SwiftUI
import UIKit

// MARK: - Application principale

@main
struct RFCarProApp: App {

    @StateObject private var robot = Robot()

    @Environment(\.scenePhase)
    private var scenePhase

    var body: some Scene {

        WindowGroup {

            Dashboard(robot: robot)
                .preferredColorScheme(.dark)
                .onChange(of: scenePhase) { phase in

                    // Arrêter et déconnecter le robot
                    // lorsque l'application devient inactive.

                    if phase != .active {

                        robot.applicationInactive()
                    }
                }
        }
    }
}

// MARK: - Couleurs de l'application

enum RFTheme {

    static let background = Color(
        red: 0.035,
        green: 0.059,
        blue: 0.106
    )

    static let panel = Color(
        red: 0.067,
        green: 0.110,
        blue: 0.169
    )

    static let border = Color(
        red: 0.18,
        green: 0.24,
        blue: 0.32
    )

    static let accent = Color(
        red: 0.22,
        green: 0.87,
        blue: 0.67
    )

    static let danger = Color(
        red: 0.72,
        green: 0.10,
        blue: 0.12
    )
}

// MARK: - Traduction de l'application

enum RFText {

    static func get(

        _ language: String,

        _ english: String,

        _ french: String,

        _ turkish: String

    ) -> String {

        let selected = language.lowercased()

        if selected.hasPrefix("fr") {

            return french

        } else if selected.hasPrefix("tr")
                    || selected == "türkçe"
                    || selected == "turkish" {

            return turkish

        } else if selected == "system" {

            let locale =
                Locale.preferredLanguages.first ?? "en"

            if locale.hasPrefix("fr") {

                return french

            } else if locale.hasPrefix("tr") {

                return turkish
            }
        }

        return english
    }
}

// MARK: - Fenêtres secondaires

enum RFScreen: String, Identifiable {

    case bluetooth
    case settings
    case sensors
    case logs
    case tilt
    case drives

    var id: String {

        rawValue
    }
}

// MARK: - Tableau de bord principal

struct Dashboard: View {

    @ObservedObject var robot: Robot

    @State private var activeScreen: RFScreen?

    private func t(

        _ en: String,

        _ fr: String,

        _ tr: String

    ) -> String {

        RFText.get(robot.language, en, fr, tr)
    }

    // MARK: - Interface principale

    var body: some View {

        GeometryReader { geometry in

            ScrollView {

                VStack(spacing: 14) {

                    header

                    connectionPanel

                    communicationPanel

                    modePanel

                    speedPanel

                    joystickPanel(
                        width: geometry.size.width
                    )

                    toolsPanel

                    footer
                }
                .padding(16)
                .frame(maxWidth: 850)
                .frame(maxWidth: .infinity)
            }
            .safeAreaInset(edge: .bottom) {

                emergencyPanel
            }
        }
        .background(
            RFTheme.background.ignoresSafeArea()
        )
        .sheet(item: $activeScreen) { screen in

            switch screen {

            case .bluetooth:

                BluetoothSheet(robot: robot)

            case .settings:

                SettingsView(robot: robot)

            case .sensors:

                SensorsSheet(robot: robot)

            case .logs:

                LogsSheet(robot: robot)

            case .tilt:

                TiltSheet(robot: robot)

            case .drives:

                DrivesSheet(robot: robot)
            }
        }
    }

    // MARK: - Ouverture sécurisée des fenêtres

    private func openScreen(
        _ screen: RFScreen
    ) {

        // Arrêter les moteurs avant d'ouvrir
        // une fenêtre qui masque les joysticks.
        //
        // Les fenêtres Tilt et Drives possèdent
        // leurs propres commandes de sécurité.

        switch screen {

        case .tilt, .drives:

            robot.releaseJoysticks()

            robot.setHorn(false)

        default:

            if !robot.locked {

                robot.stop()
            }
        }

        activeScreen = screen
    }

    // MARK: - En-tête

    private var header: some View {

        HStack(spacing: 12) {

            Image(systemName: "car.side.fill")
                .font(.system(size: 32))
                .foregroundColor(RFTheme.accent)

            VStack(alignment: .leading, spacing: 4) {

                HStack(spacing: 5) {

                    Text("RF-CAR")
                        .foregroundColor(.white)

                    Text("PRO")
                        .foregroundColor(RFTheme.accent)
                }
                .font(
                    .system(size: 25, weight: .heavy)
                )

                Text("V3.0 • ROBOT CONTROLLER")
                    .font(
                        .system(size: 10, weight: .medium)
                    )
                    .tracking(1)
                    .foregroundColor(.secondary)
            }

            Spacer()

            Button {

                openScreen(.settings)

            } label: {

                Image(systemName: "gearshape.fill")
                    .font(.system(size: 23))
                    .foregroundColor(.white)
                    .frame(width: 46, height: 46)
                    .rfPanel()
            }
        }
    }

    // MARK: - Connexion et batterie

    private var connectionPanel: some View {

        HStack(spacing: 12) {

            Button {

                openScreen(.bluetooth)

            } label: {

                HStack(spacing: 10) {

                    ZStack {

                        Circle()
                            .fill(
                                connectionColor.opacity(0.15)
                            )
                            .frame(width: 44, height: 44)

                        Image(
                            systemName:
                                "antenna.radiowaves.left.and.right"
                        )
                        .font(.system(size: 21))
                        .foregroundColor(connectionColor)
                    }

                    VStack(alignment: .leading, spacing: 5) {

                        Text(connectionTitle)
                            .font(
                                .system(
                                    size: 14,
                                    weight: .semibold
                                )
                            )
                            .foregroundColor(.white)

                        Text(robot.status)
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 5) {

                HStack(spacing: 6) {

                    Image(systemName: batteryIcon)

                    Text(
                        robot.batteryPercentage.map {

                            "\($0)%"

                        } ?? "--%"
                    )
                    .font(
                        .system(size: 20, weight: .bold)
                    )
                }
                .foregroundColor(batteryColor)

                Text(
                    t(
                        "CAR BATTERY",
                        "BATTERIE",
                        "BATARYA"
                    )
                )
                .font(.system(size: 9))
                .foregroundColor(.secondary)
            }
        }
        .padding(14)
        .rfPanel()
    }

    private var connectionTitle: String {

        if robot.ready {

            return t(
                "Connected",
                "Connecté",
                "Bağlandı"
            )

        } else if robot.connecting {

            return t(
                "Connecting",
                "Connexion...",
                "Bağlanıyor"
            )
        }

        return t(
            "Connect",
            "Connecter",
            "Bağlan"
        )
    }

    private var connectionColor: Color {

        if robot.ready {

            return RFTheme.accent

        } else if robot.connecting {

            return .orange
        }

        return .blue
    }

    private var batteryColor: Color {

        guard let percentage =
                robot.batteryPercentage else {

            return .gray
        }

        if percentage <= 20 {

            return .red

        } else if percentage <= 40 {

            return .orange
        }

        return RFTheme.accent
    }

    private var batteryIcon: String {

        guard let value =
                robot.batteryPercentage else {

            return "battery.0"
        }

        if value > 75 {

            return "battery.100"

        } else if value > 50 {

            return "battery.75"

        } else if value > 25 {

            return "battery.50"

        } else if value > 5 {

            return "battery.25"
        }

        return "battery.0"
    }

    // MARK: - Informations de communication

    private var communicationPanel: some View {

        VStack(spacing: 10) {

            HStack {

                sectionTitle(
                    t(
                        "COMMUNICATION",
                        "COMMUNICATION",
                        "HABERLEŞME"
                    )
                )

                Spacer()

                Circle()
                    .fill(
                        robot.ready
                        ? RFTheme.accent
                        : .gray
                    )
                    .frame(width: 7, height: 7)

                Text(
                    robot.ready
                    ? "ONLINE"
                    : "OFFLINE"
                )
                .font(
                    .system(size: 10, weight: .bold)
                )
                .foregroundColor(
                    robot.ready
                    ? RFTheme.accent
                    : .gray
                )
            }

            HStack(spacing: 8) {

                metricCard(

                    title: "RSSI",

                    value:
                        robot.ready
                        ? "\(robot.rssi)"
                        : "--",

                    unit: "dBm",

                    icon: "wifi"
                )

                metricCard(

                    title: "TX",

                    value: "\(robot.transmittedPackets)",

                    unit: t(
                        "Packets",
                        "Paquets",
                        "Paket"
                    ),

                    icon: "arrow.up.circle"
                )

                metricCard(

                    title: "RX",

                    value: "\(robot.receivedPackets)",

                    unit: t(
                        "Packets",
                        "Paquets",
                        "Paket"
                    ),

                    icon: "arrow.down.circle"
                )

                metricCard(

                    title: t(
                        "TIME",
                        "DURÉE",
                        "SÜRE"
                    ),

                    value: "\(robot.seconds)",

                    unit: "sec",

                    icon: "clock"
                )
            }

            if !robot.ready
                && !robot.lastDisconnectReason.isEmpty {

                HStack(alignment: .top, spacing: 8) {

                    Image(
                        systemName: "exclamationmark.triangle.fill"
                    )

                    Text(robot.lastDisconnectReason)
                        .frame(
                            maxWidth: .infinity,
                            alignment: .leading
                        )
                }
                .font(.caption)
                .foregroundColor(.orange)
            }
        }
        .padding(14)
        .rfPanel()
    }

    private func metricCard(

        title: String,

        value: String,

        unit: String,

        icon: String

    ) -> some View {

        VStack(spacing: 5) {

            Image(systemName: icon)
                .font(.system(size: 15))
                .foregroundColor(RFTheme.accent)

            Text(title)
                .font(
                    .system(size: 9, weight: .semibold)
                )
                .foregroundColor(.secondary)

            Text(value)
                .font(
                    .system(size: 17, weight: .bold)
                )
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.5)

            Text(unit)
                .font(.system(size: 9))
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(RFTheme.background)
        .cornerRadius(9)
    }

    // MARK: - Modes de conduite

    private var modePanel: some View {

        VStack(alignment: .leading, spacing: 12) {

            HStack {

                sectionTitle(
                    t(
                        "DRIVE MODE",
                        "MODE DE CONDUITE",
                        "SÜRÜŞ MODU"
                    )
                )

                Spacer()

                if robot.changingMode {

                    ProgressView()
                        .tint(RFTheme.accent)

                    Text(
                        t(
                            "Switching...",
                            "Activation...",
                            "Değiştiriliyor..."
                        )
                    )
                    .font(.caption)
                    .foregroundColor(RFTheme.accent)
                }
            }

            LazyVGrid(

                columns: [

                    GridItem(.flexible()),

                    GridItem(.flexible())
                ],

                spacing: 10

            ) {

                modeButton(

                    .manual,

                    t(
                        "Manual",
                        "Manuel",
                        "Manuel"
                    ),

                    "gamecontroller.fill"
                )

                modeButton(

                    .line,

                    t(
                        "Line Tracking",
                        "Suivi de ligne",
                        "Çizgi Takibi"
                    ),

                    "point.topleft.down.to.point.bottomright.curvepath"
                )

                modeButton(

                    .obstacle,

                    t(
                        "Obstacle",
                        "Obstacle",
                        "Engel Algılama"
                    ),

                    "sensor.tag.radiowaves.forward"
                )

                modeButton(

                    .smartLine,

                    "Smart Line",

                    "cpu"
                )
            }

            modeDescription

            if robot.locked {

                Label(

                    t(
                        "Unlock motors before driving",
                        "Déverrouille les moteurs",
                        "Motor kilidini aç"
                    ),

                    systemImage: "lock.fill"
                )
                .font(.caption)
                .foregroundColor(.orange)
            }
        }
        .padding(14)
        .rfPanel()
    }

    private func modeButton(

        _ mode: DriveMode,

        _ title: String,

        _ icon: String

    ) -> some View {

        let selected = robot.mode == mode

        return Button {

            robot.setMode(mode)

        } label: {

            VStack(spacing: 9) {

                Image(systemName: icon)
                    .font(.system(size: 23))
                    .foregroundColor(

                        selected
                        ? RFTheme.accent
                        : .secondary
                    )

                Text(title)
                    .font(
                        .system(size: 12, weight: .semibold)
                    )
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                if selected {

                    Circle()
                        .fill(RFTheme.accent)
                        .frame(width: 5, height: 5)

                } else {

                    Color.clear
                        .frame(width: 5, height: 5)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 83)
            .background(

                selected
                ? RFTheme.accent.opacity(0.10)
                : RFTheme.background
            )
            .overlay(

                RoundedRectangle(cornerRadius: 12)
                    .stroke(

                        selected
                        ? RFTheme.accent
                        : RFTheme.border,

                        lineWidth: 1
                    )
            )
            .cornerRadius(12)
        }
        .disabled(

            !robot.ready
            || robot.locked
            || robot.changingMode
        )
        .opacity(robot.locked ? 0.6 : 1)
    }

    // MARK: - Description du mode sélectionné

    private var modeDescription: some View {

        Text(descriptionText)
            .font(.caption)
            .foregroundColor(.secondary)
            .frame(
                maxWidth: .infinity,
                alignment: .leading
            )
    }

    private var descriptionText: String {

        switch robot.mode {

        case .manual:

            return t(

                "Control the robot using both joysticks.",

                "Contrôle le robot avec les deux joysticks.",

                "Robotu iki joystick ile kontrol et."
            )

        case .line:

            return t(

                "Arduino follows the black line using its three infrared sensors.",

                "Arduino suit la ligne noire avec ses trois capteurs infrarouges.",

                "Arduino üç kızılötesi sensörle siyah çizgiyi takip eder."
            )

        case .obstacle:

            return t(

                "Manual driving with front obstacle protection.",

                "Pilotage manuel avec protection contre les obstacles devant le robot.",

                "Ön engel korumalı manuel sürüş."
            )

        case .smartLine:

            return t(

                "Automatic line tracking with front obstacle protection. Requires the corrected Arduino firmware.",

                "Suivi automatique de ligne avec protection frontale. Nécessite le firmware Arduino corrigé.",

                "Ön engel korumalı otomatik çizgi takibi. Düzeltilmiş Arduino yazılımı gerektirir."
            )
        }
    }

    // MARK: - Vitesse des moteurs

    private var speedPanel: some View {

        VStack(spacing: 12) {

            HStack {

                sectionTitle(

                    t(
                        "SPEED LIMIT",
                        "VITESSE MAXIMALE",
                        "HIZ SINIRI"
                    )
                )

                Spacer()

                Text("\(robot.speed)%")
                    .font(
                        .system(size: 25, weight: .bold)
                    )
                    .foregroundColor(RFTheme.accent)
                    .monospacedDigit()
            }

            Slider(

                value: Binding(

                    get: {

                        Double(robot.speed)
                    },

                    set: {

                        changeSpeed(Int($0))
                    }
                ),

                in: 0...100,

                step: 1
            )
            .tint(RFTheme.accent)
            .disabled(robot.changingMode || robot.playing)

            HStack(spacing: 8) {

                speedButton(30, title: "ECO")

                speedButton(60, title: "NORMAL")

                speedButton(100, title: "SPORT")
            }
        }
        .padding(14)
        .rfPanel()
    }

    private func changeSpeed(
        _ value: Int
    ) {

        robot.speed = RFProtocol.limit(

            value,

            min: 0,

            max: 100
        )

        // Une vitesse de zéro provoque
        // un arrêt et un verrouillage.

        if robot.speed == 0 && !robot.locked {

            robot.stop()
        }
    }

    private func speedButton(

        _ value: Int,

        title: String

    ) -> some View {

        Button {

            changeSpeed(value)

        } label: {

            VStack(spacing: 5) {

                Text(title)
                    .font(
                        .system(size: 10, weight: .bold)
                    )

                Text("\(value)%")
                    .font(
                        .system(size: 16, weight: .bold)
                    )
            }
            .foregroundColor(

                robot.speed == value
                ? RFTheme.accent
                : .white
            )
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
            .background(

                robot.speed == value
                ? RFTheme.accent.opacity(0.15)
                : RFTheme.background
            )
            .cornerRadius(9)
        }
        .disabled(robot.changingMode || robot.playing)
    }

    // MARK: - Joysticks

    private var joystickDisabled: Bool {

        !robot.ready

        || robot.locked

        || robot.changingMode

        || robot.line

        || robot.playing

        || robot.tiltActive
    }

    private func joystickPanel(
        width: CGFloat
    ) -> some View {

        let availableWidth = min(width, 850)

        let size = min(

            max((availableWidth - 100) / 2, 80),

            230
        )

        return VStack(spacing: 10) {

            if robot.line {

                Label(

                    t(
                        "Autonomous driving",
                        "Conduite autonome",
                        "Otonom sürüş"
                    ),

                    systemImage: "cpu"
                )
                .font(.caption)
                .foregroundColor(RFTheme.accent)
            }

            HStack(spacing: 12) {

                if robot.leftHanded {

                    steeringJoystick(size: size)

                    throttleJoystick(size: size)

                } else {

                    throttleJoystick(size: size)

                    steeringJoystick(size: size)
                }
            }
        }
    }

    private func throttleJoystick(
        size: CGFloat
    ) -> some View {

        AxisJoystick(

            title: t(
                "THROTTLE",
                "AVANCEMENT",
                "İLERİ / GERİ"
            ),

            vertical: true,

            value: robot.y,

            size: size,

            enabled: !joystickDisabled

        ) { value in

            robot.setAxes(y: value)
        }
    }

    private func steeringJoystick(
        size: CGFloat
    ) -> some View {

        AxisJoystick(

            title: t(
                "STEERING",
                "DIRECTION",
                "SAĞ / SOL"
            ),

            vertical: false,

            value: robot.x,

            size: size,

            enabled: !joystickDisabled

        ) { value in

            robot.setAxes(x: value)
        }
    }

    // MARK: - Bouton STOP permanent

    private var emergencyPanel: some View {

        VStack(spacing: 8) {

            Button {

                robot.stop()

            } label: {

                HStack(spacing: 10) {

                    Image(systemName: "octagon.fill")
                        .font(.system(size: 23))

                    VStack(spacing: 2) {

                        Text("STOP")
                            .font(
                                .system(
                                    size: 23,
                                    weight: .heavy
                                )
                            )

                        Text(

                            t(
                                "EMERGENCY STOP",
                                "ARRÊT D'URGENCE",
                                "ACİL DURDURMA"
                            )
                        )
                        .font(
                            .system(size: 9, weight: .bold)
                        )
                    }
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(RFTheme.danger)
                .cornerRadius(12)
            }

            Button {

                if robot.locked {

                    robot.unlock()

                } else {

                    robot.stop()
                }

            } label: {

                Label(

                    robot.locked

                    ? t(
                        "Unlock motors",
                        "Déverrouiller les moteurs",
                        "Motor kilidini aç"
                    )

                    : t(
                        "Lock motors",
                        "Verrouiller les moteurs",
                        "Motorları kilitle"
                    ),

                    systemImage:

                        robot.locked
                        ? "lock.open.fill"
                        : "lock.fill"
                )
                .font(
                    .system(size: 13, weight: .semibold)
                )
                .foregroundColor(

                    robot.locked
                    ? RFTheme.accent
                    : .orange
                )
                .frame(maxWidth: .infinity)
                .padding(10)
                .rfPanel()
            }
            .disabled(!robot.ready)
            .opacity(robot.ready ? 1 : 0.5)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(RFTheme.background)
    }

    // MARK: - Outils supplémentaires

    private var toolsPanel: some View {

        LazyVGrid(

            columns: Array(

                repeating: GridItem(.flexible()),

                count: 3
            ),

            spacing: 10

        ) {

            hornButton

            toolButton(

                t("Tilt", "Inclinaison", "Eğim"),

                "iphone.radiowaves.left.and.right",

                active: robot.tiltActive

            ) {

                // Quitter les modes autonomes avant
                // le pilotage par inclinaison.

                if robot.line {

                    robot.stop()
                }

                openScreen(.tilt)
            }

            toolButton(

                t("Record", "Enregistrer", "Kaydet"),

                "record.circle",

                active: robot.recording

            ) {

                robot.toggleRecording()
            }

            toolButton(

                t("Drives", "Trajets", "Rotalar"),

                "play.rectangle.fill",

                active: robot.playing

            ) {

                if robot.line || robot.playing {

                    robot.stop()
                }

                openScreen(.drives)
            }

            toolButton(

                t("Sensors", "Capteurs", "Sensörler"),

                "waveform.path.ecg"

            ) {

                openScreen(.sensors)
            }

            toolButton(

                "Logs",

                "terminal.fill"

            ) {

                openScreen(.logs)
            }
        }
    }

    // MARK: - Klaxon

    private var hornButton: some View {

        HornControl(

            robot: robot,

            title: t(
                "Horn",
                "Klaxon",
                "Korna"
            )
        )
    }

    private func toolButton(

        _ title: String,

        _ icon: String,

        active: Bool = false,

        action: @escaping () -> Void

    ) -> some View {

        Button(action: action) {

            VStack(spacing: 8) {

                Image(systemName: icon)
                    .font(.system(size: 23))
                    .foregroundColor(

                        active
                        ? RFTheme.accent
                        : .white
                    )

                Text(title)
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 70)
            .rfPanel()
        }
    }

    // MARK: - Pied de page

    private var footer: some View {

        HStack {

            Circle()
                .fill(

                    robot.ready
                    ? RFTheme.accent
                    : .gray
                )
                .frame(width: 7, height: 7)

            Text("RF-CAR PRO V3.0")

            Spacer()

            Text("FW 2.1 TARGET")
        }
        .font(
            .system(size: 10, weight: .medium)
        )
        .foregroundColor(.secondary)
    }

    private func sectionTitle(
        _ title: String
    ) -> some View {

        Text(title)
            .font(
                .system(size: 11, weight: .semibold)
            )
            .tracking(1)
            .foregroundColor(.secondary)
    }
}

// MARK: - Commande du klaxon

struct HornControl: View {

    @ObservedObject var robot: Robot

    let title: String

    @GestureState private var pressed = false

    @State private var releaseTask: DispatchWorkItem?

    var body: some View {

        VStack(spacing: 8) {

            Image(systemName: "speaker.wave.3.fill")
                .font(.system(size: 23))
                .foregroundColor(

                    robot.horn
                    ? RFTheme.accent
                    : .white
                )

            Text(title)
                .font(.system(size: 11))
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 70)
        .rfPanel()
        .contentShape(Rectangle())
        .gesture(

            DragGesture(minimumDistance: 0)

                .updating($pressed) { _, state, _ in

                    state = true
                }
        )
        .onChange(of: pressed) { active in

            releaseTask?.cancel()

            if active {

                robot.setHorn(true)

            } else {

                // Maintenir brièvement le klaxon
                // pour permettre la transmission BLE.

                let task = DispatchWorkItem {

                    robot.setHorn(false)
                }

                releaseTask = task

                DispatchQueue.main.asyncAfter(

                    deadline: .now() + 0.25,

                    execute: task
                )
            }
        }
        .onDisappear {

            releaseTask?.cancel()

            robot.setHorn(false)
        }
        .onChange(of: robot.locked) { locked in

            if locked {

                releaseTask?.cancel()

                robot.setHorn(false)
            }
        }
        .allowsHitTesting(

            robot.ready
            && !robot.locked
            && !robot.changingMode
        )
        .opacity(robot.locked ? 0.5 : 1)
    }
}

// MARK: - Joystick à un seul axe

struct AxisJoystick: View {

    let title: String

    let vertical: Bool

    let value: Int

    let size: CGFloat

    let enabled: Bool

    let onChange: (Int) -> Void

    @GestureState private var touching = false

    private var movement: CGFloat {

        size * 0.30
    }

    private var position: CGFloat {

        CGFloat(value) / 100 * movement
    }

    var body: some View {

        VStack(spacing: 10) {

            ZStack {

                Circle()
                    .fill(RFTheme.background)

                Circle()
                    .stroke(
                        RFTheme.border,
                        lineWidth: 2
                    )

                Circle()
                    .stroke(

                        RFTheme.border,

                        style: StrokeStyle(

                            lineWidth: 1,

                            dash: [4, 5]
                        )
                    )
                    .padding(size * 0.17)

                Rectangle()
                    .fill(RFTheme.border)
                    .frame(

                        width:
                            vertical
                            ? 2
                            : size * 0.75,

                        height:
                            vertical
                            ? size * 0.75
                            : 2
                    )

                if vertical {

                    VStack {

                        Image(systemName: "chevron.up")

                        Spacer()

                        Image(systemName: "chevron.down")
                    }
                    .padding(12)

                } else {

                    HStack {

                        Image(systemName: "chevron.left")

                        Spacer()

                        Image(systemName: "chevron.right")
                    }
                    .padding(12)
                }

                Circle()
                    .fill(
                        RFTheme.accent.opacity(0.18)
                    )
                    .overlay(

                        Circle()
                            .stroke(

                                RFTheme.accent,

                                lineWidth: 2
                            )
                    )
                    .overlay(

                        Circle()
                            .fill(
                                RFTheme.accent.opacity(0.20)
                            )
                            .padding(8)
                    )
                    .frame(

                        width: size * 0.30,

                        height: size * 0.30
                    )
                    .offset(

                        x:
                            vertical
                            ? 0
                            : position,

                        y:
                            vertical
                            ? -position
                            : 0
                    )
            }
            .foregroundColor(RFTheme.accent)
            .frame(width: size, height: size)
            .contentShape(Circle())
            .highPriorityGesture(

                DragGesture(

                    minimumDistance: 0,

                    coordinateSpace: .local
                )

                .updating($touching) { _, state, _ in

                    state = true
                }

                .onChanged { gesture in

                    guard enabled else {

                        return
                    }

                    let center = size / 2

                    let displacement = vertical

                        ? center - gesture.location.y

                        : gesture.location.x - center

                    let result = Int(

                        displacement / movement * 100
                    )

                    onChange(

                        RFProtocol.limit(

                            result,

                            min: -100,

                            max: 100
                        )
                    )
                }

                .onEnded { _ in

                    onChange(0)
                }
            )
            .onChange(of: touching) { active in

                // Réinitialiser le joystick même
                // lorsqu'un geste est interrompu.

                if !active {

                    onChange(0)
                }
            }

            Text(title)
                .font(
                    .system(size: 10, weight: .semibold)
                )
                .foregroundColor(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            Text("\(value)")
                .font(
                    .system(size: 24, weight: .bold)
                )
                .monospacedDigit()
                .foregroundColor(

                    value == 0
                    ? .white
                    : RFTheme.accent
                )
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .rfPanel()
        .opacity(enabled ? 1 : 0.5)
        .onChange(of: enabled) { active in

            if !active {

                onChange(0)
            }
        }
        .onDisappear {

            onChange(0)
        }
    }
}

// MARK: - Fenêtre Bluetooth

struct BluetoothSheet: View {

    @ObservedObject var robot: Robot

    @Environment(\.dismiss)
    private var dismiss

    private func t(

        _ en: String,

        _ fr: String,

        _ tr: String

    ) -> String {

        RFText.get(robot.language, en, fr, tr)
    }

    var body: some View {

        NavigationView {

            List {

                Section(

                    t(
                        "Connection",
                        "Connexion",
                        "Bağlantı"
                    )
                ) {

                    Label(

                        robot.status,

                        systemImage:
                            "antenna.radiowaves.left.and.right"
                    )

                    if robot.connecting {

                        ProgressView(

                            t(
                                "Connecting...",
                                "Connexion...",
                                "Bağlanıyor..."
                            )
                        )

                        Button(

                            t("Cancel", "Annuler", "İptal"),

                            role: .destructive

                        ) {

                            robot.disconnect()
                        }

                    } else if robot.connected || robot.ready {

                        Button(

                            t(
                                "Disconnect",
                                "Déconnecter",
                                "Bağlantıyı kes"
                            ),

                            role: .destructive

                        ) {

                            robot.disconnect()
                        }

                    } else {

                        Button(

                            robot.scanning

                            ? t(
                                "Stop scan",
                                "Arrêter la recherche",
                                "Aramayı durdur"
                            )

                            : t(
                                "Scan Bluetooth devices",
                                "Rechercher les appareils",
                                "Bluetooth cihazlarını ara"
                            )

                        ) {

                            if robot.scanning {

                                robot.stopScan()

                            } else {

                                robot.scan()
                            }
                        }
                    }
                }

                Section("BLE Devices") {

                    if robot.devices.isEmpty {

                        Text(

                            t(
                                "No devices found",
                                "Aucun appareil trouvé",
                                "Cihaz bulunamadı"
                            )
                        )
                        .foregroundColor(.secondary)
                    }

                    ForEach(robot.devices) { device in

                        Button {

                            robot.connect(device)

                        } label: {

                            HStack {

                                Image(

                                    systemName:
                                        "antenna.radiowaves.left.and.right"
                                )
                                .foregroundColor(
                                    RFTheme.accent
                                )

                                VStack(
                                    alignment: .leading,
                                    spacing: 4
                                ) {

                                    Text(device.name)
                                        .foregroundColor(.primary)

                                    Text("\(device.rssi) dBm")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }

                                Spacer()

                                Image(systemName: "chevron.right")
                                    .foregroundColor(.secondary)
                            }
                        }
                        .disabled(

                            robot.connected
                            || robot.connecting
                        )
                    }
                }

                if !robot.lastDisconnectReason.isEmpty {

                    Section(

                        t(
                            "Last disconnection",
                            "Dernière déconnexion",
                            "Son bağlantı kesilmesi"
                        )
                    ) {

                        Text(robot.lastDisconnectReason)
                            .foregroundColor(.orange)
                    }
                }
            }
            .navigationTitle("Bluetooth")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {

                ToolbarItem(
                    placement: .confirmationAction
                ) {

                    Button(
                        t("Done", "Terminé", "Tamam")
                    ) {

                        dismiss()
                    }
                }
            }
            .onDisappear {

                robot.stopScan()
            }
        }
        .navigationViewStyle(.stack)
    }
}

// MARK: - Informations des capteurs

struct SensorsSheet: View {

    @ObservedObject var robot: Robot

    @Environment(\.dismiss)
    private var dismiss

    private func t(

        _ en: String,

        _ fr: String,

        _ tr: String

    ) -> String {

        RFText.get(robot.language, en, fr, tr)
    }

    var body: some View {

        NavigationView {

            List {

                Section(

                    t(
                        "Battery",
                        "Batterie",
                        "Batarya"
                    )
                ) {

                    informationRow(

                        t(
                            "Percentage",
                            "Pourcentage",
                            "Yüzde"
                        ),

                        robot.batteryPercentage.map {

                            "\($0)%"

                        } ?? "--"
                    )

                    informationRow(

                        t(
                            "Battery level",
                            "Niveau de batterie",
                            "Batarya seviyesi"
                        ),

                        robot.batteryLevel.map {

                            "\($0)"

                        } ?? "--"
                    )
                }

                Section("Bluetooth") {

                    informationRow(
                        "Status",
                        robot.status
                    )

                    informationRow(

                        "RSSI",

                        robot.ready
                        ? "\(robot.rssi) dBm"
                        : "--"
                    )

                    informationRow(

                        t(
                            "Connection time",
                            "Durée de connexion",
                            "Bağlantı süresi"
                        ),

                        "\(robot.seconds)s"
                    )

                    informationRow(

                        "TX Packets",

                        "\(robot.transmittedPackets)"
                    )

                    informationRow(

                        "RX Packets",

                        "\(robot.receivedPackets)"
                    )

                    informationRow(

                        t(
                            "Last RX",
                            "Dernière réception",
                            "Son veri alımı"
                        ),

                        robot.bluetooth
                            .secondsSinceLastReception.map {

                                String(format: "%.2f s", $0)

                            } ?? "--"
                    )

                    informationRow(

                        "Ping",

                        "200 ms target"
                    )
                }

                Section(

                    t(
                        "Requested modes",
                        "Modes demandés",
                        "İstenen modlar"
                    )
                ) {

                    informationRow(

                        "Line Tracking",

                        robot.line ? "ON" : "OFF"
                    )

                    informationRow(

                        "Obstacle",

                        robot.obstacle ? "ON" : "OFF"
                    )

                    informationRow(

                        t(
                            "Mode transition",
                            "Changement de mode",
                            "Mod değişimi"
                        ),

                        robot.changingMode
                        ? "PENDING"
                        : "IDLE"
                    )
                }

                Section("Raw RX Data") {

                    Text(

                        robot.raw.isEmpty
                        ? "No data"
                        : robot.raw
                    )
                    .font(

                        .system(

                            size: 13,

                            design: .monospaced
                        )
                    )
                    .textSelection(.enabled)
                }

                Section(

                    t(
                        "Hardware sensors",
                        "Capteurs matériels",
                        "Donanım sensörleri"
                    )
                ) {

                    informationRow(
                        "IR Left",
                        "N/A"
                    )

                    informationRow(
                        "IR Center",
                        "N/A"
                    )

                    informationRow(
                        "IR Right",
                        "N/A"
                    )

                    informationRow(
                        "Ultrasonic",
                        "N/A"
                    )

                    Text(

                        t(

                            "The firmware does not transmit live infrared readings or ultrasonic distance. These sensors are managed directly by Arduino.",

                            "Le firmware ne transmet pas les mesures infrarouges ni la distance ultrasonique en temps réel. Ces capteurs sont gérés directement par Arduino.",

                            "Arduino yazılımı kızılötesi verilerini veya ultrasonik mesafeyi canlı olarak göndermez. Sensörler Arduino tarafından yönetilir."
                        )
                    )
                    .font(.caption)
                    .foregroundColor(.secondary)
                }
            }
            .navigationTitle(

                t(
                    "Sensors",
                    "Capteurs",
                    "Sensörler"
                )
            )
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {

                ToolbarItem(
                    placement: .confirmationAction
                ) {

                    Button(
                        t("Done", "Terminé", "Tamam")
                    ) {

                        dismiss()
                    }
                }
            }
        }
        .navigationViewStyle(.stack)
    }

    private func informationRow(

        _ title: String,

        _ value: String

    ) -> some View {

        HStack {

            Text(title)

            Spacer()

            Text(value)
                .foregroundColor(RFTheme.accent)
                .multilineTextAlignment(.trailing)
        }
    }
}

// MARK: - Journal Bluetooth

struct LogsSheet: View {

    @ObservedObject var robot: Robot

    @Environment(\.dismiss)
    private var dismiss

    private func t(

        _ en: String,

        _ fr: String,

        _ tr: String

    ) -> String {

        RFText.get(robot.language, en, fr, tr)
    }

    var body: some View {

        NavigationView {

            VStack(spacing: 0) {

                HStack {

                    Text("TX: \(robot.transmittedPackets)")

                    Spacer()

                    Text("RX: \(robot.receivedPackets)")

                    Spacer()

                    Text("\(robot.seconds)s")
                }
                .font(

                    .system(

                        size: 12,

                        weight: .semibold,

                        design: .monospaced
                    )
                )
                .foregroundColor(RFTheme.accent)
                .padding()
                .background(RFTheme.panel)

                ScrollViewReader { proxy in

                    ScrollView {

                        VStack(
                            alignment: .leading,
                            spacing: 9
                        ) {

                            ForEach(

                                Array(robot.logs.enumerated()),

                                id: \.offset

                            ) { index, message in

                                Text(message)
                                    .font(

                                        .system(

                                            size: 12,

                                            design: .monospaced
                                        )
                                    )
                                    .foregroundColor(
                                        messageColor(message)
                                    )
                                    .frame(

                                        maxWidth: .infinity,

                                        alignment: .leading
                                    )
                                    .textSelection(.enabled)
                                    .id(index)
                            }

                            Color.clear
                                .frame(height: 1)
                                .id("bottom")
                        }
                        .padding()
                    }
                    .onAppear {

                        proxy.scrollTo(

                            "bottom",

                            anchor: .bottom
                        )
                    }
                    .onChange(of: robot.logs.last) { _ in

                        proxy.scrollTo(

                            "bottom",

                            anchor: .bottom
                        )
                    }
                }
            }
            .background(RFTheme.background)
            .navigationTitle("Bluetooth Logs")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {

                ToolbarItem(
                    placement: .cancellationAction
                ) {

                    Button(

                        t(
                            "Clear",
                            "Effacer",
                            "Temizle"
                        )
                    ) {

                        robot.clearLogs()
                    }
                }

                ToolbarItem(
                    placement: .primaryAction
                ) {

                    ShareLink(

                        item: robot.logs.joined(
                            separator: "\n"
                        )

                    ) {

                        Image(
                            systemName: "square.and.arrow.up"
                        )
                    }
                }

                ToolbarItem(
                    placement: .confirmationAction
                ) {

                    Button(

                        t(
                            "Done",
                            "Terminé",
                            "Tamam"
                        )
                    ) {

                        dismiss()
                    }
                }
            }
        }
        .navigationViewStyle(.stack)
    }

    private func messageColor(
        _ message: String
    ) -> Color {

        let text = message.lowercased()

        if text.contains("error")

            || text.contains("failed")

            || text.contains("timeout")

            || text.contains("disconnected") {

            return .red
        }

        if text.contains("safety")

            || text.contains("stop") {

            return .orange
        }

        return RFTheme.accent
    }
}

// MARK: - Pilotage par inclinaison

struct TiltSheet: View {

    @ObservedObject var robot: Robot

    @Environment(\.dismiss)
    private var dismiss

    @GestureState private var holding = false

    private func t(

        _ en: String,

        _ fr: String,

        _ tr: String

    ) -> String {

        RFText.get(robot.language, en, fr, tr)
    }

    var body: some View {

        NavigationView {

            ScrollView {

                VStack(spacing: 22) {

                    Image(

                        systemName:
                            "iphone.radiowaves.left.and.right"
                    )
                    .font(.system(size: 65))
                    .foregroundColor(RFTheme.accent)
                    .padding(.top, 20)

                    Text(

                        robot.tiltActive

                        ? t(
                            "Tilt active",
                            "Inclinaison active",
                            "Eğim aktif"
                        )

                        : t(
                            "Tilt inactive",
                            "Inclinaison inactive",
                            "Eğim pasif"
                        )
                    )
                    .font(.title2.bold())

                    HStack(spacing: 40) {

                        VStack {

                            Text("X / Steering")
                                .foregroundColor(.secondary)

                            Text("\(robot.x)")
                                .font(.largeTitle.bold())
                                .monospacedDigit()
                        }

                        VStack {

                            Text("Y / Throttle")
                                .foregroundColor(.secondary)

                            Text("\(robot.y)")
                                .font(.largeTitle.bold())
                                .monospacedDigit()
                        }
                    }
                    .padding()

                    if robot.locked {

                        Button {

                            robot.unlock()

                        } label: {

                            Label(

                                t(
                                    "Unlock motors",
                                    "Déverrouiller",
                                    "Kilidi aç"
                                ),

                                systemImage: "lock.open.fill"
                            )
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .rfPanel()
                        }
                        .disabled(!robot.ready)
                    }

                    if robot.tiltHold {

                        Text(

                            t(
                                "HOLD TO DRIVE",
                                "MAINTENIR POUR CONDUIRE",
                                "SÜRMEK İÇİN BASILI TUT"
                            )
                        )
                        .font(.headline)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(25)
                        .background(RFTheme.accent)
                        .foregroundColor(.black)
                        .cornerRadius(15)
                        .gesture(

                            DragGesture(minimumDistance: 0)

                                .updating($holding) {

                                    _, state, _ in

                                    state = true
                                }
                        )
                        .onChange(of: holding) { active in

                            if active {

                                robot.startTilt()

                            } else {

                                robot.stopTilt()
                            }
                        }
                        .allowsHitTesting(

                            robot.ready

                            && !robot.locked

                            && !robot.changingMode
                        )

                    } else {

                        Button {

                            if robot.tiltActive {

                                robot.stopTilt()

                            } else {

                                robot.startTilt()
                            }

                        } label: {

                            Text(

                                robot.tiltActive
                                ? "STOP TILT"
                                : "START TILT"
                            )
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(20)
                            .background(

                                robot.tiltActive
                                ? Color.orange
                                : RFTheme.accent
                            )
                            .foregroundColor(.black)
                            .cornerRadius(15)
                        }
                        .disabled(

                            !robot.ready

                            || robot.locked

                            || robot.changingMode
                        )
                    }

                    Button {

                        robot.calibrateTilt()

                    } label: {

                        Label(

                            t(
                                "Calibrate neutral position",
                                "Calibrer la position neutre",
                                "Nötr konumu kalibre et"
                            ),

                            systemImage: "scope"
                        )
                    }
                    .foregroundColor(RFTheme.accent)

                    Text(

                        t(

                            "Hold the iPhone in a comfortable position before activating tilt control.",

                            "Place l'iPhone dans une position confortable avant d'activer le pilotage.",

                            "Eğim kontrolünü başlatmadan önce telefonu rahat bir konumda tut."
                        )
                    )
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                }
                .padding(24)
            }
            .safeAreaInset(edge: .bottom) {

                Button {

                    robot.stop()

                } label: {

                    Text("STOP")
                        .font(.title2.bold())
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(RFTheme.danger)
                        .foregroundColor(.white)
                        .cornerRadius(12)
                }
                .padding()
                .background(RFTheme.background)
            }
            .background(
                RFTheme.background.ignoresSafeArea()
            )
            .navigationTitle(

                t(
                    "Tilt Control",
                    "Inclinaison",
                    "Eğim Kontrolü"
                )
            )
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {

                ToolbarItem(
                    placement: .confirmationAction
                ) {

                    Button(

                        t(
                            "Done",
                            "Terminé",
                            "Tamam"
                        )
                    ) {

                        robot.stop()

                        dismiss()
                    }
                }
            }
            .onDisappear {

                robot.stop()
            }
        }
        .navigationViewStyle(.stack)
    }
}

// MARK: - Trajets enregistrés

struct DrivesSheet: View {

    @ObservedObject var robot: Robot

    @Environment(\.dismiss)
    private var dismiss

    @State private var selectedDrive: RecordedDrive?

    @State private var newDriveName = ""

    @State private var showRename = false

    private func t(

        _ en: String,

        _ fr: String,

        _ tr: String

    ) -> String {

        RFText.get(robot.language, en, fr, tr)
    }

    var body: some View {

        NavigationView {

            List {

                Section(

                    t(
                        "Playback options",
                        "Options de reproduction",
                        "Oynatma seçenekleri"
                    )
                ) {

                    Toggle(

                        t(
                            "Mirror steering",
                            "Inverser la direction",
                            "Yönü aynala"
                        ),

                        isOn: $robot.mirror
                    )

                    Toggle(

                        t(
                            "Loop playback",
                            "Lecture en boucle",
                            "Döngüde oynat"
                        ),

                        isOn: $robot.loop
                    )

                    if robot.locked {

                        Button {

                            robot.unlock()

                        } label: {

                            Label(

                                t(
                                    "Unlock motors",
                                    "Déverrouiller",
                                    "Kilidi aç"
                                ),

                                systemImage: "lock.open.fill"
                            )
                        }
                        .disabled(!robot.ready)
                    }

                    if robot.playing {

                        Button(

                            "STOP",

                            role: .destructive

                        ) {

                            robot.stop()
                        }
                    }
                }

                Section(

                    t(
                        "Recorded drives",
                        "Trajets enregistrés",
                        "Kaydedilmiş rotalar"
                    )
                ) {

                    if robot.drives.isEmpty {

                        Text(

                            t(
                                "No recorded drives",
                                "Aucun trajet enregistré",
                                "Kayıtlı rota yok"
                            )
                        )
                        .foregroundColor(.secondary)
                    }

                    ForEach(robot.drives) { drive in

                        driveRow(drive)
                    }
                    .onDelete { offsets in

                        robot.deleteDrives(at: offsets)
                    }
                }

                Section {

                    Text(

                        t(

                            "Recorded drives reproduce commands, not an exact physical path. Use only in a clear and safe area.",

                            "Les trajets reproduisent les commandes, pas un parcours physique exact. Utilise-les uniquement dans une zone dégagée.",

                            "Kaydedilmiş rotalar kesin fiziksel yolu değil, komutları tekrarlar. Yalnızca güvenli ve boş bir alanda kullan."
                        )
                    )
                    .font(.caption)
                    .foregroundColor(.secondary)
                }
            }
            .navigationTitle(

                t(
                    "Recorded Drives",
                    "Trajets",
                    "Rotalar"
                )
            )
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {

                ToolbarItem(
                    placement: .cancellationAction
                ) {

                    EditButton()
                }

                ToolbarItem(
                    placement: .confirmationAction
                ) {

                    Button(

                        t(
                            "Done",
                            "Terminé",
                            "Tamam"
                        )
                    ) {

                        dismiss()
                    }
                }
            }
            .alert(

                t(
                    "Rename drive",
                    "Renommer le trajet",
                    "Rotayı yeniden adlandır"
                ),

                isPresented: $showRename

            ) {

                TextField(

                    t(
                        "Name",
                        "Nom",
                        "Ad"
                    ),

                    text: $newDriveName
                )

                Button(

                    t(
                        "Save",
                        "Sauvegarder",
                        "Kaydet"
                    )

                ) {

                    if let drive = selectedDrive {

                        robot.renameDrive(

                            drive,

                            newName: newDriveName
                        )
                    }
                }

                Button(

                    t(
                        "Cancel",
                        "Annuler",
                        "İptal"
                    ),

                    role: .cancel

                ) {}
            }
        }
        .navigationViewStyle(.stack)
    }

    private func driveRow(
        _ drive: RecordedDrive
    ) -> some View {

        HStack(spacing: 12) {

            VStack(alignment: .leading, spacing: 5) {

                Text(drive.name)
                    .font(.headline)

                Text(

                    String(

                        format: "%.1f s",

                        Double(drive.frames.count) * 0.1
                    )
                )
                .font(.caption)
                .foregroundColor(.secondary)

                Text(

                    drive.date.formatted(

                        date: .abbreviated,

                        time: .shortened
                    )
                )
                .font(.caption2)
                .foregroundColor(.secondary)
            }

            Spacer()

            Button {

                selectedDrive = drive

                newDriveName = drive.name

                showRename = true

            } label: {

                Image(systemName: "pencil.circle")
                    .font(.system(size: 24))
                    .foregroundColor(.secondary)
            }
            .buttonStyle(.borderless)

            Button {

                robot.play(drive)

                if robot.playing {

                    dismiss()
                }

            } label: {

                Image(systemName: "play.circle.fill")
                    .font(.system(size: 30))
                    .foregroundColor(RFTheme.accent)
            }
            .buttonStyle(.borderless)
            .disabled(

                !robot.ready

                || robot.locked

                || robot.recording

                || robot.changingMode
            )
        }
    }
}

// MARK: - Style commun des panneaux

extension View {

    func rfPanel() -> some View {

        self
            .background(RFTheme.panel)
            .overlay(

                RoundedRectangle(cornerRadius: 14)
                    .stroke(

                        RFTheme.border,

                        lineWidth: 1
                    )
                    .allowsHitTesting(false)
            )
            .cornerRadius(14)
    }
}
