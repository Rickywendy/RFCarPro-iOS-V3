
import SwiftUI

// MARK: - Paramètres RF-Car Pro V3.0

struct SettingsView: View {

    @ObservedObject var robot: Robot

    @Environment(\.dismiss)
    private var dismiss

    @State private var showResetConfirmation = false

    // MARK: - Traduction

    private func t(
        _ en: String,
        _ fr: String,
        _ tr: String
    ) -> String {

        RFText.get(robot.language, en, fr, tr)
    }

    // MARK: - Interface principale

    var body: some View {

        NavigationView {

            Form {

                languageSection

                safetySection

                motorSection

                joystickSection

                tiltSection

                interfaceSection

                bluetoothSection

                firmwareSection

                resetSection

                aboutSection
            }
            .tint(RFTheme.accent)

            .navigationTitle(

                t(
                    "Settings",
                    "Paramètres",
                    "Ayarlar"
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

                        dismiss()
                    }
                }
            }

            .onAppear {

                // Arrêter le robot avant de
                // modifier les paramètres.

                if !robot.locked {

                    robot.stop()
                }
            }

            .alert(

                t(
                    "Reset settings?",
                    "Réinitialiser les paramètres ?",
                    "Ayarlar sıfırlansın mı?"
                ),

                isPresented: $showResetConfirmation

            ) {

                Button(

                    t(
                        "Cancel",
                        "Annuler",
                        "İptal"
                    ),

                    role: .cancel

                ) {}

                Button(

                    t(
                        "Reset",
                        "Réinitialiser",
                        "Sıfırla"
                    ),

                    role: .destructive

                ) {

                    resetSettings()
                }

            } message: {

                Text(

                    t(

                        "All preferences will return to their default values.",

                        "Tous les paramètres retrouveront leurs valeurs par défaut.",

                        "Tüm ayarlar varsayılan değerlerine dönecektir."
                    )
                )
            }
        }
        .navigationViewStyle(.stack)
    }

    // MARK: - Choix de la langue

    private var languageSection: some View {

        Section {

            Picker(

                t(
                    "Language",
                    "Langue",
                    "Dil"
                ),

                selection: $robot.language

            ) {

                Text(

                    t(
                        "System",
                        "Système",
                        "Sistem"
                    )

                )
                .tag("System")

                Text("English")
                    .tag("English")

                Text("Français")
                    .tag("French")

                Text("Türkçe")
                    .tag("Turkish")
            }

        } header: {

            Label(

                t(
                    "Language",
                    "Langue",
                    "Dil"
                ),

                systemImage: "globe"
            )
        }
    }

    // MARK: - Sécurité du robot

    private var safetySection: some View {

        Section {

            informationRow(

                t(
                    "Motor status",
                    "État des moteurs",
                    "Motor durumu"
                ),

                robot.locked

                ? t(
                    "Locked",
                    "Verrouillés",
                    "Kilitli"
                )

                : t(
                    "Unlocked",
                    "Déverrouillés",
                    "Kilitsiz"
                ),

                color: robot.locked
                    ? RFTheme.accent
                    : .orange
            )

            informationRow(

                t(
                    "Current mode",
                    "Mode actuel",
                    "Mevcut mod"
                ),

                robot.mode.rawValue
            )

            informationRow(

                t(
                    "Speed limit",
                    "Limite de vitesse",
                    "Hız sınırı"
                ),

                "\(robot.speed)%"
            )

            Button(role: .destructive) {

                robot.stop()

            } label: {

                Label(

                    t(
                        "Emergency STOP",
                        "Arrêt d'urgence",
                        "Acil durdurma"
                    ),

                    systemImage: "octagon.fill"
                )
            }

        } header: {

            Label(

                t(
                    "Safety",
                    "Sécurité",
                    "Güvenlik"
                ),

                systemImage: "shield.checkered"
            )

        } footer: {

            Text(

                t(

                    "The application requests a motor stop when opening settings.",

                    "L'application demande l'arrêt des moteurs lors de l'ouverture des paramètres.",

                    "Ayarlar açıldığında uygulama motorların durmasını ister."
                )
            )
        }
    }

    // MARK: - Direction des moteurs

    private var motorSection: some View {

        Section {

            Toggle(

                t(

                    "Reverse left / right",

                    "Inverser gauche / droite",

                    "Sağ / sol yönünü ters çevir"
                ),

                isOn: $robot.reverseSteering
            )

            Toggle(

                t(

                    "Reverse forward / backward",

                    "Inverser avant / arrière",

                    "İleri / geri yönünü ters çevir"
                ),

                isOn: $robot.reverseThrottle
            )

            integerSlider(

                title: t(

                    "Steering trim",

                    "Correction de direction",

                    "Direksiyon ayarı"
                ),

                value: $robot.trim,

                range: -30...30,

                suffix: ""
            )

            Button {

                robot.trim = 0

            } label: {

                Label(

                    t(

                        "Center steering",

                        "Recentrer la direction",

                        "Direksiyonu ortala"
                    ),

                    systemImage: "scope"
                )
            }

        } header: {

            Label(

                t(

                    "Motor direction",

                    "Direction des moteurs",

                    "Motor yönü"
                ),

                systemImage: "arrow.left.and.right"
            )

        } footer: {

            Text(

                t(

                    "These settings affect manual driving and tilt control. Autonomous line direction is managed by the Arduino firmware.",

                    "Ces réglages concernent le pilotage manuel et l'inclinaison. La direction autonome est gérée par le firmware Arduino.",

                    "Bu ayarlar manuel ve eğim kontrolünü etkiler. Otonom yön Arduino yazılımı tarafından yönetilir."
                )
            )
        }
        .disabled(!robot.locked)
    }

    // MARK: - Réglages des joysticks

    private var joystickSection: some View {

        Section {

            integerSlider(

                title: t(

                    "Dead zone",

                    "Zone morte",

                    "Ölü bölge"
                ),

                value: $robot.deadZone,

                range: 0...30,

                suffix: "%"
            )

            integerSlider(

                title: t(

                    "Sensitivity",

                    "Sensibilité",

                    "Hassasiyet"
                ),

                value: $robot.sensitivity,

                range: 20...100,

                suffix: "%"
            )

            Toggle(

                t(

                    "Smooth acceleration curve",

                    "Courbe d'accélération progressive",

                    "Yumuşak hızlanma eğrisi"
                ),

                isOn: $robot.soft
            )

        } header: {

            Label(

                t(

                    "Joystick settings",

                    "Réglages des joysticks",

                    "Joystick ayarları"
                ),

                systemImage: "gamecontroller.fill"
            )

        } footer: {

            Text(

                t(

                    "Increase the dead zone if the robot reacts to small unintended joystick movements.",

                    "Augmente la zone morte si le robot réagit aux petits mouvements involontaires des joysticks.",

                    "Robot küçük istenmeyen joystick hareketlerine tepki veriyorsa ölü bölgeyi artır."
                )
            )
        }
        .disabled(!robot.locked)
    }

    // MARK: - Pilotage par inclinaison

    private var tiltSection: some View {

        Section {

            integerSlider(

                title: t(

                    "Steering angle",

                    "Angle de direction",

                    "Dönüş açısı"
                ),

                value: $robot.tiltSteer,

                range: 10...60,

                suffix: "°"
            )

            integerSlider(

                title: t(

                    "Throttle angle",

                    "Angle d'avancement",

                    "İleri / geri açısı"
                ),

                value: $robot.tiltThrottle,

                range: 10...60,

                suffix: "°"
            )

            Toggle(

                t(

                    "Invert forward tilt",

                    "Inverser l'inclinaison avant",

                    "İleri eğimi ters çevir"
                ),

                isOn: $robot.tiltInvert
            )

            Toggle(

                t(

                    "Hold to drive",

                    "Maintenir pour conduire",

                    "Sürmek için basılı tut"
                ),

                isOn: $robot.tiltHold
            )

            Button {

                robot.calibrateTilt()

            } label: {

                Label(

                    t(

                        "Reset neutral position",

                        "Réinitialiser la position neutre",

                        "Nötr konumu sıfırla"
                    ),

                    systemImage: "scope"
                )
            }

        } header: {

            Label(

                t(

                    "Tilt control",

                    "Pilotage par inclinaison",

                    "Eğim kontrolü"
                ),

                systemImage: "iphone"
            )

        } footer: {

            Text(

                t(

                    "A smaller angle increases sensitivity. Hold to drive stops and locks the motors when released.",

                    "Un angle plus faible augmente la sensibilité. Le mode maintien arrête et verrouille les moteurs au relâchement.",

                    "Daha küçük açı hassasiyeti artırır. Basılı tutma modu bırakıldığında motorları durdurur ve kilitler."
                )
            )
        }
        .disabled(!robot.locked)
    }

    // MARK: - Préférences de l'interface

    private var interfaceSection: some View {

        Section {

            Toggle(

                t(

                    "Left-handed layout",

                    "Interface pour gaucher",

                    "Solak kullanıcı düzeni"
                ),

                isOn: $robot.leftHanded
            )
            .disabled(!robot.locked)

            Toggle(

                t(

                    "Keep screen awake",

                    "Garder l'écran allumé",

                    "Ekranı açık tut"
                ),

                isOn: $robot.keepScreen
            )

            Toggle(

                t(

                    "Haptic feedback",

                    "Retour haptique",

                    "Titreşim geri bildirimi"
                ),

                isOn: $robot.haptics
            )

        } header: {

            Label(

                t(

                    "Interface",

                    "Interface",

                    "Arayüz"
                ),

                systemImage: "display"
            )
        }
    }

    // MARK: - Diagnostics Bluetooth

    private var bluetoothSection: some View {

        Section {

            informationRow(

                t(
                    "Status",
                    "État",
                    "Durum"
                ),

                robot.status,

                color: robot.ready
                    ? RFTheme.accent
                    : .secondary
            )

            informationRow(

                t(
                    "Device",
                    "Appareil",
                    "Cihaz"
                ),

                robot.connected
                    ? robot.bluetooth.deviceName
                    : "--"
            )

            informationRow(
                "Protocol",
                "BLE / CoreBluetooth"
            )

            informationRow(
                "Service UUID",
                "FFE0"
            )

            informationRow(
                "TX",
                "FFE1 / FFE2"
            )

            informationRow(
                "RX",
                "FFE1"
            )

            informationRow(

                t(

                    "Signal strength",

                    "Puissance du signal",

                    "Sinyal gücü"
                ),

                robot.ready
                ? "\(robot.rssi) dBm"
                : "--"
            )

            informationRow(

                t(

                    "Connection duration",

                    "Durée de connexion",

                    "Bağlantı süresi"
                ),

                "\(robot.seconds) s"
            )

            informationRow(

                t(

                    "Transmitted packets",

                    "Paquets transmis",

                    "Gönderilen paketler"
                ),

                "\(robot.transmittedPackets)"
            )

            informationRow(

                t(

                    "Received packets",

                    "Paquets reçus",

                    "Alınan paketler"
                ),

                "\(robot.receivedPackets)"
            )

            informationRow(

                t(

                    "Pending commands",

                    "Commandes en attente",

                    "Bekleyen komutlar"
                ),

                "\(robot.bluetooth.queuedCommands)"
            )

            informationRow(

                t(

                    "Target ping interval",

                    "Intervalle Ping prévu",

                    "Hedef Ping aralığı"
                ),

                "200 ms"
            )

            informationRow(

                t(

                    "Minimum write interval",

                    "Intervalle minimal d'écriture",

                    "Minimum yazma aralığı"
                ),

                "25 ms"
            )

            informationRow(

                t(

                    "Automatic reconnection",

                    "Reconnexion automatique",

                    "Otomatik yeniden bağlanma"
                ),

                t(

                    "Disabled",

                    "Désactivée",

                    "Kapalı"
                )
            )

            if !robot.lastDisconnectReason.isEmpty {

                VStack(alignment: .leading, spacing: 8) {

                    Label(

                        t(

                            "Last disconnection",

                            "Dernière déconnexion",

                            "Son bağlantı kesilmesi"
                        ),

                        systemImage:
                            "exclamationmark.triangle.fill"
                    )
                    .foregroundColor(.orange)

                    Text(robot.lastDisconnectReason)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .textSelection(.enabled)
                }
            }

            if !robot.logs.isEmpty {

                ShareLink(

                    item: robot.logs.joined(
                        separator: "\n"
                    )

                ) {

                    Label(

                        t(

                            "Export Bluetooth logs",

                            "Exporter les journaux Bluetooth",

                            "Bluetooth kayıtlarını dışa aktar"
                        ),

                        systemImage: "square.and.arrow.up"
                    )
                }

                Button(role: .destructive) {

                    robot.clearLogs()

                } label: {

                    Label(

                        t(

                            "Clear logs",

                            "Effacer les journaux",

                            "Kayıtları temizle"
                        ),

                        systemImage: "trash"
                    )
                }
            }

            if robot.connected
                || robot.ready
                || robot.connecting {

                Button(role: .destructive) {

                    robot.disconnect()

                } label: {

                    Label(

                        t(

                            "Disconnect Bluetooth",

                            "Déconnecter Bluetooth",

                            "Bluetooth bağlantısını kes"
                        ),

                        systemImage:
                            "antenna.radiowaves.left.and.right.slash"
                    )
                }
            }

        } header: {

            Label(

                "Bluetooth",

                systemImage:
                    "antenna.radiowaves.left.and.right"
            )
        }
    }

    // MARK: - Informations du firmware Arduino

    private var firmwareSection: some View {

        Section {

            informationRow(

                t(

                    "Target firmware",

                    "Firmware prévu",

                    "Hedef yazılım"
                ),

                "RF-Car V2.1",

                color: RFTheme.accent
            )

            informationRow(
                "Arduino",
                "UNO / ATmega328P"
            )

            informationRow(
                "Bluetooth UART",
                "9600 baud"
            )

            informationRow(

                t(

                    "Serial diagnostics",

                    "Diagnostic série",

                    "Seri tanılama"
                ),

                "115200 baud"
            )

            informationRow(

                t(
                    "Left IR",
                    "IR gauche",
                    "Sol IR"
                ),

                "A1"
            )

            informationRow(

                t(
                    "Center IR",
                    "IR central",
                    "Orta IR"
                ),

                "A2"
            )

            informationRow(

                t(
                    "Right IR",
                    "IR droit",
                    "Sağ IR"
                ),

                "A3"
            )

            informationRow(

                t(
                    "Ultrasonic trigger",
                    "Déclencheur ultrasonique",
                    "Ultrasonik tetikleme"
                ),

                "D2"
            )

            informationRow(
                "Ultrasonic Echo",
                "D3"
            )

            informationRow(

                t(
                    "Battery sensor",
                    "Capteur de batterie",
                    "Batarya sensörü"
                ),

                "A0"
            )

            informationRow(

                t(

                    "Communication watchdog",

                    "Surveillance de communication",

                    "Haberleşme zaman aşımı"
                ),

                "1000 ms"
            )

            informationRow(

                t(

                    "Target line-loss stop",

                    "Arrêt prévu après perte de ligne",

                    "Hedef çizgi kaybı duruşu"
                ),

                "500 ms"
            )

        } header: {

            Label(

                "Arduino Firmware",

                systemImage: "cpu"
            )

        } footer: {

            Text(

                t(

                    "These are the expected settings for firmware V2.1. The installed firmware version cannot be verified automatically over Bluetooth.",

                    "Ces informations correspondent au firmware V2.1 prévu. La version réellement installée ne peut pas être vérifiée automatiquement par Bluetooth.",

                    "Bu bilgiler hedef V2.1 yazılımına aittir. Yüklü yazılım sürümü Bluetooth üzerinden otomatik doğrulanamaz."
                )
            )
        }
    }

    // MARK: - Réinitialisation des paramètres

    private var resetSection: some View {

        Section {

            Button(role: .destructive) {

                showResetConfirmation = true

            } label: {

                Label(

                    t(

                        "Reset all settings",

                        "Réinitialiser les paramètres",

                        "Tüm ayarları sıfırla"
                    ),

                    systemImage: "arrow.counterclockwise"
                )
            }

        } header: {

            Label(

                t(

                    "Maintenance",

                    "Maintenance",

                    "Bakım"
                ),

                systemImage: "wrench.and.screwdriver"
            )

        } footer: {

            Text(

                t(

                    "Recorded drives will not be deleted.",

                    "Les trajets enregistrés ne seront pas supprimés.",

                    "Kaydedilmiş rotalar silinmeyecektir."
                )
            )
        }
    }

    // MARK: - À propos de l'application

    private var aboutSection: some View {

        Section {

            HStack(spacing: 15) {

                Image(systemName: "car.side.fill")
                    .font(.system(size: 32))
                    .foregroundColor(RFTheme.accent)
                    .frame(width: 58, height: 58)
                    .background(RFTheme.background)
                    .cornerRadius(12)

                VStack(alignment: .leading, spacing: 5) {

                    Text("RF-CAR PRO")
                        .font(.headline)

                    Text("iOS Version 3.0")
                        .font(.caption)
                        .foregroundColor(RFTheme.accent)

                    Text("Arduino V2.1 Target")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
            .padding(.vertical, 8)

            informationRow(
                "Platform",
                "iOS / SwiftUI"
            )

            informationRow(
                "Robot",
                "4WD"
            )

            informationRow(
                "Controller",
                "Arduino UNO"
            )

            informationRow(
                "Motor Driver",
                "L298N"
            )

            informationRow(
                "Line Sensors",
                "3 × TCRT5000"
            )

            informationRow(
                "Ultrasonic",
                "HC-SR04"
            )

            informationRow(
                "Bluetooth",
                "BLE"
            )

        } header: {

            Label(

                t(

                    "About",

                    "À propos",

                    "Hakkında"
                ),

                systemImage: "info.circle"
            )
        }
    }

    // MARK: - Curseur numérique réutilisable

    private func integerSlider(

        title: String,

        value: Binding<Int>,

        range: ClosedRange<Double>,

        suffix: String

    ) -> some View {

        VStack(alignment: .leading, spacing: 10) {

            HStack {

                Text(title)

                Spacer()

                Text("\(value.wrappedValue)\(suffix)")
                    .monospacedDigit()
                    .foregroundColor(RFTheme.accent)
            }

            Slider(

                value: Binding(

                    get: {

                        Double(value.wrappedValue)
                    },

                    set: {

                        value.wrappedValue = Int($0)
                    }
                ),

                in: range,

                step: 1
            )
            .tint(RFTheme.accent)
        }
        .padding(.vertical, 4)
    }

    // MARK: - Ligne d'information réutilisable

    private func informationRow(

        _ title: String,

        _ value: String,

        color: Color = .secondary

    ) -> some View {

        HStack(alignment: .center, spacing: 12) {

            Text(title)

            Spacer()

            Text(value)
                .foregroundColor(color)
                .multilineTextAlignment(.trailing)
        }
    }

    // MARK: - Restaurer les paramètres d'origine

    private func resetSettings() {

        // Arrêter et verrouiller les moteurs.

        robot.stop()

        // Direction des moteurs

        robot.reverseSteering = false

        robot.reverseThrottle = false

        robot.trim = 0

        // Joysticks

        robot.deadZone = 5

        robot.sensitivity = 100

        robot.soft = true

        // Interface

        robot.leftHanded = false

        robot.keepScreen = true

        robot.haptics = true

        robot.language = "System"

        // Inclinaison

        robot.tiltSteer = 30

        robot.tiltThrottle = 30

        robot.tiltInvert = false

        robot.tiltHold = false

        // Vitesse initiale

        robot.speed = 30

        // Reproduction des trajets

        robot.mirror = false

        robot.loop = false

        robot.bluetooth.addLog(

            "Default settings restored"
        )
    }
}
