import Foundation
import Security
import Synchronization

/// Por qué no se pudo leer o guardar una clave.
public enum SecretStoreError: Error, Hashable, Sendable {
    /// El Llavero respondió con este código (`OSStatus`).
    case keychain(OSStatus)
    /// La clave guardada no es texto.
    case unreadable
}

/// Dónde vive la clave de un proveedor. En la app, el Llavero (`KeychainStore`); en las pruebas y las demos, uno en
/// memoria. **La clave nunca va a SwiftData, UserDefaults ni a una bitácora.**
public protocol SecretStore: Sendable {
    func read(_ account: String) throws(SecretStoreError) -> String?
    func save(_ secret: String, for account: String) throws(SecretStoreError)
    func delete(_ account: String) throws(SecretStoreError)
}

/// El Llavero de iOS: `kSecClassGenericPassword`, accesible solo después del primer desbloqueo y solo en este dispositivo
/// (`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`: no va en respaldos a otro iPhone), sin sincronizar con iCloud
/// (`kSecAttrSynchronizable = false`).
public struct KeychainStore: SecretStore {
    /// El servicio de las claves de los conectores.
    public static let defaultService = "com.cenit.app.conectores"

    public var service: String

    public init(service: String = KeychainStore.defaultService) {
        self.service = service
    }

    private func query(_ account: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecAttrSynchronizable as String: kCFBooleanFalse as Any,
            kSecUseDataProtectionKeychain as String: true,
        ]
    }

    public func read(_ account: String) throws(SecretStoreError) -> String? {
        var query = query(account)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw .keychain(status) }
        guard let data = result as? Data, let text = String(data: data, encoding: .utf8) else { throw .unreadable }
        return text
    }

    /// Guarda o reemplaza. Se borra y se vuelve a crear para que la accesibilidad sea siempre la de arriba.
    public func save(_ secret: String, for account: String) throws(SecretStoreError) {
        try delete(account)
        var attributes = query(account)
        attributes[kSecValueData as String] = Data(secret.utf8)
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        attributes[kSecAttrLabel as String] = "Cénit · \(account)"
        let status = SecItemAdd(attributes as CFDictionary, nil)
        guard status == errSecSuccess else { throw .keychain(status) }
    }

    public func delete(_ account: String) throws(SecretStoreError) {
        let status = SecItemDelete(query(account) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw .keychain(status) }
    }

    /// Los atributos guardados de una clave (sin la clave): para probar que la accesibilidad y la sincronización son las
    /// correctas.
    public func attributes(_ account: String) throws(SecretStoreError) -> [String: Any]? {
        var query = query(account)
        query[kSecReturnAttributes as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw .keychain(status) }
        return result as? [String: Any]
    }
}

/// Un Llavero en memoria (pruebas, demos y vistas previas). Cuenta las lecturas para probar que no se lee de más.
public final class InMemorySecretStore: SecretStore {
    private let values: Mutex<[String: String]>
    private let failure: Mutex<SecretStoreError?>

    public init(_ values: [String: String] = [:]) {
        self.values = Mutex(values)
        self.failure = Mutex(nil)
    }

    /// Hace que todo falle con este error (para probar la pantalla cuando el Llavero no responde).
    public func failAll(with error: SecretStoreError?) { failure.withLock { $0 = error } }

    public var accounts: [String] { values.withLock { $0.keys.sorted() } }

    public func read(_ account: String) throws(SecretStoreError) -> String? {
        if let error = failure.withLock({ $0 }) { throw error }
        return values.withLock { $0[account] }
    }

    public func save(_ secret: String, for account: String) throws(SecretStoreError) {
        if let error = failure.withLock({ $0 }) { throw error }
        values.withLock { $0[account] = secret }
    }

    public func delete(_ account: String) throws(SecretStoreError) {
        if let error = failure.withLock({ $0 }) { throw error }
        _ = values.withLock { $0.removeValue(forKey: account) }
    }
}
