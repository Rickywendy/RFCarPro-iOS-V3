import Foundation

// MARK: - Protocole Bluetooth Arduino V2.1

enum RFProtocol {

    // Limiter une valeur numérique
    static func limit(
        _ value: Int,
        min minimum: Int,
        max maximum: Int
    ) -> Int {

        return Swift.min(
            maximum,
            Swift.max(minimum, value)
        )
    }

    // MARK: - Commandes des moteurs

    // Axe X : direction gauche / droite
    static func steering(_ value: Int) -> String {

        let result = limit(
            value,
            min: -100,
            max: 100
        )

        return "$X\(result)\n"
    }

    // Axe Y : avancer / reculer
    static func throttle(_ value: Int) -> String {

        let result = limit(
            value,
            min: -100,
            max: 100
        )

        return "$Y\(result)\n"
    }

    // Limite de vitesse des moteurs
    static func speed(_ value: Int) -> String {

        let result = limit(
            value,
            min: 0,
            max: 100
        )

        return "$S\(result)\n"
    }

    // MARK: - Communication

    // Maintenir le système Arduino actif
    static func ping() -> String {

        return "$P1\n"
    }

    // MARK: - Klaxon

    static func horn(_ enabled: Bool) -> String {

        return "$H\(enabled ? 1 : 0)\n"
    }

    // MARK: - Capteurs et modes autonomes

    static func lineTracking(
        _ enabled: Bool
    ) -> String {

        return "$L\(enabled ? 1 : 0)\n"
    }

    static func obstacleDetection(
        _ enabled: Bool
    ) -> String {

        return "$O\(enabled ? 1 : 0)\n"
    }

    // MARK: - Arrêt d'urgence

    static func emergencyStop() -> [String] {

        return [

            // Arrêter immédiatement les moteurs
            speed(0),

            // Désactiver les modes autonomes
            lineTracking(false),
            obstacleDetection(false),

            // Réinitialiser les joysticks
            steering(0),
            throttle(0),

            // Désactiver le klaxon
            horn(false)
        ]
    }

    // MARK: - Initialisation sécurisée

    static func initializeRobot() -> [String] {

        return emergencyStop()
    }

    // MARK: - Mode manuel

    static func manualMode() -> [String] {

        return [

            speed(0),

            lineTracking(false),
            obstacleDetection(false),

            steering(0),
            throttle(0),

            horn(false)
        ]
    }

    // MARK: - Suivi de ligne

    static func lineMode(
        speed value: Int
    ) -> [String] {

        return [

            // Arrêter avant de changer de mode
            speed(0),

            // Désactiver l'ancien mode
            lineTracking(false),
            obstacleDetection(false),

            // Neutraliser les commandes manuelles
            steering(0),
            throttle(0),

            horn(false),

            // Activer le suivi de ligne
            lineTracking(true),

            // Appliquer la vitesse sélectionnée
            speed(value)
        ]
    }

    // MARK: - Détection d'obstacles

    static func obstacleMode(
        speed value: Int
    ) -> [String] {

        return [

            speed(0),

            lineTracking(false),
            obstacleDetection(false),

            steering(0),
            throttle(0),

            horn(false),

            // Activer la protection ultrasonique
            obstacleDetection(true),

            speed(value)
        ]
    }

    // MARK: - Smart Line

    static func smartLineMode(
        speed value: Int
    ) -> [String] {

        return [

            speed(0),

            lineTracking(false),
            obstacleDetection(false),

            steering(0),
            throttle(0),

            horn(false),

            // Activer la détection d'obstacles
            // avant le suivi de ligne
            obstacleDetection(true),

            // Activer le suivi de ligne
            lineTracking(true),

            // Démarrer à la vitesse sélectionnée
            speed(value)
        ]
    }

    // MARK: - Conversion Bluetooth

    static func encode(
        _ command: String
    ) -> Data {

        return Data(command.utf8)
    }

    // MARK: - Informations de batterie

    struct BatteryStatus {

        let level: Int

        let percentage: Int
    }

    // Décoder les données reçues depuis Arduino.
    //
    // Exemple :
    // 60,54,\r\n
    //
    // Niveau de batterie : 60
    // Pourcentage réel : 54 %

    static func decodeBattery(
        _ message: String
    ) -> BatteryStatus? {

        let cleanMessage =
            message.trimmingCharacters(
                in: .whitespacesAndNewlines
            )

        let values = cleanMessage.split(

            separator: ",",

            omittingEmptySubsequences: false
        )

        // Accepter uniquement le format Arduino
        // avec ou sans virgule finale.

        guard values.count == 2
                || values.count == 3 else {

            return nil
        }

        if values.count == 3 {

            guard values[2].isEmpty else {
                return nil
            }
        }

        let levelText = String(values[0])
            .trimmingCharacters(in: .whitespaces)

        let percentageText = String(values[1])
            .trimmingCharacters(in: .whitespaces)

        guard let level = Int(levelText),

              let percentage = Int(percentageText),

              (0...100).contains(level),

              (0...100).contains(percentage) else {

            return nil
        }

        return BatteryStatus(

            level: level,

            percentage: percentage
        )
    }
}