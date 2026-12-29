import Foundation

public enum WeightFormat {
    /// "100", "97.5", or "+10" for load added to bodyweight.
    public static func string(_ weight: Double, addedToBodyweight: Bool = false, locale: Locale = .current) -> String {
        let number = weight.formatted(.number.precision(.fractionLength(0...2)).grouping(.never).locale(locale))
        return addedToBodyweight && weight > 0 ? "+" + number : number
    }

    /// Plain-number variant for wider displays such as volume ("6 420").
    public static func grouped(_ value: Double, locale: Locale = .current) -> String {
        value.formatted(.number.precision(.fractionLength(0)).locale(locale))
    }
}
