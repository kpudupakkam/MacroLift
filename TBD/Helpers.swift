import Foundation

// ======================= HELPERS =========================
func heightFeetAndInches(from inches: Double) -> (feet: Int, inches: Int) {
    let totalInches = Int(inches.rounded())
    return (totalInches / 12, totalInches % 12)
}
func inchesFrom(feet: Int, inches: Int) -> Double {
    Double(feet * 12 + inches)
}
@inline(__always) func clamp<T: Comparable>(_ x: T, _ a: T, _ b: T) -> T {
    min(max(x, a), b)
}

