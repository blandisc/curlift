import Foundation

/// El JSON de todo lo que viaja entre el iPhone y el reloj (y lo que el reloj guarda en archivo). Acepta números sin fin: la
/// zona de pulso más alta de Salud no tiene techo (`Double.infinity`) y el JSON normal no sabe escribirlo. Con el
/// codificador de siempre el estado de la sesión no se podía armar, el iPhone no mandaba nada y el reloj se quedaba en
/// «Conectando con tu iPhone».
public enum WatchJSON {
    private static let strategy = (positive: "inf", negative: "-inf", nan: "nan")

    public static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.nonConformingFloatEncodingStrategy = .convertToString(positiveInfinity: strategy.positive,
                                                                     negativeInfinity: strategy.negative, nan: strategy.nan)
        return encoder
    }

    public static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.nonConformingFloatDecodingStrategy = .convertFromString(positiveInfinity: strategy.positive,
                                                                       negativeInfinity: strategy.negative, nan: strategy.nan)
        return decoder
    }
}
