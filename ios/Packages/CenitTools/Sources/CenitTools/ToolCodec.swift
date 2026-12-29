import Foundation
import CenitCore

/// Cómo se leen y escriben las entradas y salidas de las herramientas: llaves en `snake_case` (las propiedades de Swift
/// van en camelCase y se convierten solas: `pesoKg` ↔ `peso_kg`), fechas en ISO 8601 y llaves ordenadas.
public enum ToolCodec {
    public static func encoder(pretty: Bool = false) -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = pretty ? [.sortedKeys, .prettyPrinted, .withoutEscapingSlashes] : [.sortedKeys, .withoutEscapingSlashes]
        return encoder
    }

    public static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    public static func encode<T: Encodable>(_ value: T, pretty: Bool = false) -> Data {
        (try? encoder(pretty: pretty).encode(value)) ?? Data("{}".utf8)
    }

    public static func string<T: Encodable>(_ value: T, pretty: Bool = false) -> String {
        String(data: encode(value, pretty: pretty), encoding: .utf8) ?? "{}"
    }

    /// Un valor como `JSONValue` (para guardar el antes y el después en `AgentEdit`), con las mismas llaves que la salida.
    public static func jsonValue<T: Encodable>(_ value: T) -> JSONValue {
        (try? JSONDecoder().decode(JSONValue.self, from: encode(value))) ?? .null
    }

    /// De vuelta: un `JSONValue` de una edición al tipo.
    public static func value<T: Decodable>(_ type: T.Type, from json: JSONValue) -> T? {
        guard let data = try? JSONEncoder().encode(json) else { return nil }
        return try? decoder().decode(type, from: data)
    }

    // MARK: Fechas

    /// "2026-10-22" en el calendario de la persona.
    public static func day(_ date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// Lee "2026-10-22" (el inicio del día) o una fecha y hora ISO 8601 ("2026-10-22T09:41:00-06:00", con o sin
    /// segundos fraccionarios; sin zona se toma la del calendario).
    public static func parseDate(_ text: String, calendar: Calendar) -> Date? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let dayParts = trimmed.split(separator: "-").compactMap { Int($0) }
        if trimmed.count == 10, dayParts.count == 3 {
            return calendar.date(from: DateComponents(year: dayParts[0], month: dayParts[1], day: dayParts[2]))
        }
        for options: ISO8601DateFormatter.Options in [[.withInternetDateTime], [.withInternetDateTime, .withFractionalSeconds]] {
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = options
            if let date = formatter.date(from: trimmed) { return date }
        }
        // Sin zona: "2026-10-22T09:41" o "2026-10-22T09:41:00".
        let local = DateFormatter()
        local.calendar = calendar
        local.timeZone = calendar.timeZone
        local.locale = Locale(identifier: "en_US_POSIX")
        for format in ["yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd'T'HH:mm", "yyyy-MM-dd HH:mm"] {
            local.dateFormat = format
            if let date = local.date(from: trimmed) { return date }
        }
        return nil
    }
}
