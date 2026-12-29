import CryptoKit
import Foundation

/// Las llaves de este iPhone para Claude y ChatGPT: la que firma cada petición y la que cierra la copia. Nacen aquí al
/// conectar el primer asistente y se tiran al quitar el último. El formato es el que lee el servicio
/// (lo que habla el iPhone); `AsistentesFormatoTests` compara con lo que hizo él.
public struct CopyKeys: Sendable {
    let signing: P256.Signing.PrivateKey
    /// 32 bytes para AES-256-GCM y 32 para HMAC-SHA256.
    let material: Data

    public init() {
        signing = P256.Signing.PrivateKey()
        material = SymmetricKey(size: .init(bitCount: 512)).withUnsafeBytes { Data($0) }
    }

    init(signing: P256.Signing.PrivateKey, material: Data) {
        self.signing = signing
        self.material = material
    }

    // MARK: En el Llavero

    private struct Stored: Codable {
        var firma: String
        var copia: String
    }

    /// Como se guarda en el Llavero (un solo texto).
    public var secret: String {
        let stored = Stored(firma: signing.rawRepresentation.base64URL, copia: material.base64URL)
        return String(decoding: (try? JSONEncoder().encode(stored)) ?? Data(), as: UTF8.self)
    }

    public init?(secret: String) {
        guard let stored = try? JSONDecoder().decode(Stored.self, from: Data(secret.utf8)),
              let raw = Data(base64URL: stored.firma), let signing = try? P256.Signing.PrivateKey(rawRepresentation: raw),
              let material = Data(base64URL: stored.copia), material.count == 64 else { return nil }
        self.init(signing: signing, material: material)
    }

    // MARK: Quién es este iPhone

    public var publicKey: String { signing.publicKey.x963Representation.base64URL }

    /// Un número que sale de su llave pública: ni nombre, ni correo, ni nada del teléfono.
    public var deviceID: String {
        Data(SHA256.hash(data: signing.publicKey.x963Representation).prefix(16)).base64URL
    }

    /// Las cabeceras de una petición firmada.
    func headers(method: String, host: String, path: String, moment: Int64, body: Data) throws -> [String: String] {
        let digest = Data(SHA256.hash(data: body)).base64URL
        let message = ["cenit1", method, host, path, String(moment), digest].joined(separator: "\n")
        let signature = try signing.signature(for: Data(message.utf8))
        return ["X-Cenit-Aparato": deviceID, "X-Cenit-Momento": String(moment), "X-Cenit-Firma": signature.rawRepresentation.base64URL]
    }

    // MARK: La copia

    private var cipher: SymmetricKey { SymmetricKey(data: material.prefix(32)) }
    private var namer: SymmetricKey { SymmetricKey(data: material.suffix(32)) }

    /// El nombre de un trozo como lo ve el servicio: no dice de qué mes ni de qué ejercicio es.
    func name(_ text: String) -> String {
        Data(HMAC<SHA256>.authenticationCode(for: Data(text.utf8), using: namer).prefix(16)).base64URL
    }

    /// Cambia solo si cambia el contenido: así solo se sube lo nuevo.
    func version(of content: Data) -> String {
        var mac = HMAC<SHA256>(key: namer)
        mac.update(data: Data("v|".utf8))
        mac.update(data: content)
        return Data(mac.finalize().prefix(16)).base64URL
    }

    private func context(_ place: String) -> Data { Data("cenit1|\(deviceID)|\(place)".utf8) }

    /// `place` es `trozo|<id>` o `propuesta|<id>`: un dato no abre en el lugar de otro.
    func seal(_ content: Data, at place: String) throws -> String {
        let box = try AES.GCM.seal(content, using: cipher, authenticating: context(place))
        guard let combined = box.combined else { throw AssistantServiceError.unreadable }
        return combined.base64URL
    }

    func open(_ text: String, at place: String) throws -> Data {
        guard let data = Data(base64URL: text) else { throw AssistantServiceError.unreadable }
        return try AES.GCM.open(AES.GCM.SealedBox(combined: data), using: cipher, authenticating: context(place))
    }

    // MARK: El sobre

    /// La llave de la copia, cerrada para la página que pidió conectar: solo ese navegador la abre.
    func envelope(request: String, publicKey: String) throws -> String {
        guard let raw = Data(base64URL: publicKey), let theirs = try? P256.KeyAgreement.PublicKey(x963Representation: raw) else {
            throw AssistantServiceError.unreadable
        }
        let mine = P256.KeyAgreement.PrivateKey()
        let ephemeral = mine.publicKey.x963Representation
        let key = try mine.sharedSecretFromKeyAgreement(with: theirs)
            .hkdfDerivedSymmetricKey(using: SHA256.self, salt: ephemeral, sharedInfo: Data("cenit/sobre/1".utf8), outputByteCount: 32)
        let content = Data(#"{"k":"\#(material.base64URL)"}"#.utf8)
        let box = try AES.GCM.seal(content, using: key, authenticating: Data("cenit/sobre|\(request)|\(deviceID)".utf8))
        guard let combined = box.combined else { throw AssistantServiceError.unreadable }
        return (ephemeral + combined).base64URL
    }

    /// El código de 4 cifras que debe salir también en la página. Lo calcula el iPhone: no se fía del que le manden.
    public static func visibleCode(request: String, publicKey: String) -> String {
        let digest = Array(SHA256.hash(data: Data("cenit/codigo|\(request)|\(publicKey)".utf8)).prefix(4))
        let number = digest.reduce(UInt32(0)) { $0 << 8 | UInt32($1) } % 10_000
        let digits = String(number)
        return String(repeating: "0", count: 4 - digits.count) + digits
    }
}

extension Data {
    /// base64url sin relleno.
    var base64URL: String {
        base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    init?(base64URL text: String) {
        let plain = text.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        self.init(base64Encoded: plain + String(repeating: "=", count: (4 - plain.count % 4) % 4))
    }
}
