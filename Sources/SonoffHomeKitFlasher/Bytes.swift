import Foundation

func le16(_ v: UInt16) -> [UInt8] {
    [UInt8(v & 0xFF), UInt8(v >> 8)]
}

func le32(_ v: UInt32) -> [UInt8] {
    [UInt8(v & 0xFF), UInt8((v >> 8) & 0xFF), UInt8((v >> 16) & 0xFF), UInt8(v >> 24)]
}

func readLE32(_ b: [UInt8], _ o: Int) -> UInt32 {
    let b0 = UInt32(b[o])
    let b1 = UInt32(b[o + 1]) << 8
    let b2 = UInt32(b[o + 2]) << 16
    let b3 = UInt32(b[o + 3]) << 24
    return b0 | b1 | b2 | b3
}

/// Контрольная сумма загрузчика ESP: XOR всех байт, начальное значение 0xEF.
func espChecksum(_ data: [UInt8]) -> UInt32 {
    var c: UInt8 = 0xEF
    for b in data { c ^= b }
    return UInt32(c)
}

extension Array where Element == UInt8 {
    var hex: String { map { String(format: "%02x", $0) }.joined() }
}
