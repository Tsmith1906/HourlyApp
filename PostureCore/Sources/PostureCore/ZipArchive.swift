import Foundation

/// A minimal ZIP writer (stored, no compression), which is all an .xlsx file needs.
struct ZipArchive {
    private var body = Data()
    private var directory = Data()
    private var count: UInt16 = 0

    mutating func add(_ name: String, _ text: String) {
        let data = Data(text.utf8), nameBytes = Data(name.utf8)
        let offset = UInt32(body.count), size = UInt32(data.count)

        // Fields shared by the local header and the central directory entry.
        var common = Data()
        common.append(le: UInt16(20))      // version needed
        common.append(le: UInt16(0x0800))  // UTF-8 names
        common.append(le: UInt16(0))       // stored
        common.append(le: UInt16(0))       // time 00:00
        common.append(le: UInt16(0x0021))  // date 1980-01-01
        common.append(le: Self.crc32(data))
        common.append(le: size)
        common.append(le: size)
        common.append(le: UInt16(nameBytes.count))
        common.append(le: UInt16(0))       // extra length

        body.append(le: UInt32(0x0403_4b50))
        body.append(common)
        body.append(nameBytes)
        body.append(data)

        directory.append(le: UInt32(0x0201_4b50))
        directory.append(le: UInt16(20))   // made by
        directory.append(common)
        directory.append(le: UInt16(0))    // comment length
        directory.append(le: UInt16(0))    // disk
        directory.append(le: UInt16(0))    // internal attributes
        directory.append(le: UInt32(0))    // external attributes
        directory.append(le: offset)
        directory.append(nameBytes)
        count += 1
    }

    func finish() -> Data {
        var out = body
        out.append(directory)
        out.append(le: UInt32(0x0605_4b50))
        out.append(le: UInt16(0))
        out.append(le: UInt16(0))
        out.append(le: count)
        out.append(le: count)
        out.append(le: UInt32(directory.count))
        out.append(le: UInt32(body.count))
        out.append(le: UInt16(0))
        return out
    }

    private static let table: [UInt32] = (0..<256).map { i in
        (0..<8).reduce(UInt32(i)) { c, _ in c & 1 == 1 ? 0xEDB8_8320 ^ (c >> 1) : c >> 1 }
    }

    static func crc32(_ data: Data) -> UInt32 {
        ~data.reduce(~UInt32(0)) { table[Int(($0 ^ UInt32($1)) & 0xFF)] ^ ($0 >> 8) }
    }
}

private extension Data {
    mutating func append<T: FixedWidthInteger>(le value: T) {
        Swift.withUnsafeBytes(of: value.littleEndian) { append(contentsOf: $0) }
    }
}
