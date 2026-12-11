import Foundation

/// Discord RPC wire format: UInt32 opcode, UInt32 payload length (both
/// little-endian), then a UTF-8 JSON payload.
enum DiscordFrame {
    static let headerSize = 8
    static let maxPayloadSize = 16 * 1024 * 1024

    static func encode(opcode: UInt32, payload: Data) -> Data {
        var frame = Data(capacity: headerSize + payload.count)
        var littleOpcode = opcode.littleEndian
        var littleLength = UInt32(payload.count).littleEndian
        withUnsafeBytes(of: &littleOpcode) { frame.append(contentsOf: $0) }
        withUnsafeBytes(of: &littleLength) { frame.append(contentsOf: $0) }
        frame.append(payload)
        return frame
    }

    /// Removes and returns every complete frame at the front of `buffer`,
    /// leaving an incomplete trailing frame in place.
    /// Returns `nil` if the buffer contains an implausibly large length.
    static func drain(from buffer: inout Data) -> [(opcode: UInt32, payload: Data)]? {
        var frames: [(opcode: UInt32, payload: Data)] = []

        while buffer.count >= headerSize {
            let header = buffer.prefix(headerSize)
            let opcode = header.prefix(4).withUnsafeBytes {
                UInt32(littleEndian: $0.loadUnaligned(as: UInt32.self))
            }
            let length = UInt32(littleEndian: header.dropFirst(4).withUnsafeBytes {
                $0.loadUnaligned(as: UInt32.self)
            })

            guard length <= maxPayloadSize else { return nil }

            // Data keeps absolute indices after removeFirst, so derive the
            // payload range from the current startIndex instead of assuming 0.
            let payloadStart = buffer.startIndex + headerSize
            let payloadEnd = payloadStart + Int(length)
            guard buffer.endIndex >= payloadEnd else { break }

            let payload = buffer.subdata(in: payloadStart..<payloadEnd)
            buffer.removeFirst(headerSize + Int(length))
            frames.append((opcode, payload))
        }

        return frames
    }
}
