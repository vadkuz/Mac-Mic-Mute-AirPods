import Foundation
import Testing
@testable import MacMicMuteAirPodsCore

@Suite("Discord frame codec")
struct DiscordFrameTests {
    private func payload(_ string: String) -> Data { Data(string.utf8) }

    @Test func encodesLittleEndianHeader() {
        let frame = DiscordFrame.encode(opcode: 1, payload: payload("{}"))

        #expect(frame.count == 10)
        #expect(Array(frame.prefix(8)) == [1, 0, 0, 0, 2, 0, 0, 0])
        #expect(frame.suffix(2) == Data("{}".utf8))
    }

    @Test func drainsEveryCompleteFrame() throws {
        var buffer = Data()
        buffer.append(DiscordFrame.encode(opcode: 0, payload: payload("{\"v\":1}")))
        buffer.append(DiscordFrame.encode(opcode: 3, payload: payload("ping")))

        let frames = try #require(DiscordFrame.drain(from: &buffer))

        #expect(frames.count == 2)
        #expect(frames[0].opcode == 0)
        #expect(String(data: frames[0].payload, encoding: .utf8) == "{\"v\":1}")
        #expect(frames[1].opcode == 3)
        #expect(String(data: frames[1].payload, encoding: .utf8) == "ping")
        #expect(buffer.isEmpty)
    }

    @Test func keepsIncompleteTail() throws {
        let first = DiscordFrame.encode(opcode: 1, payload: payload("{\"cmd\":\"GET\"}"))
        let second = DiscordFrame.encode(opcode: 1, payload: payload("second"))

        var buffer = Data()
        buffer.append(first)
        buffer.append(second.prefix(10))

        let firstDrain = try #require(DiscordFrame.drain(from: &buffer))
        #expect(firstDrain.count == 1)
        #expect(!buffer.isEmpty)

        buffer.append(second.dropFirst(10))
        let rest = try #require(DiscordFrame.drain(from: &buffer))
        #expect(rest.count == 1)
        #expect(String(data: rest[0].payload, encoding: .utf8) == "second")
    }

    @Test func rejectsOversizedLength() {
        var buffer = Data([0, 0, 0, 0, 0xFF, 0xFF, 0xFF, 0x7F])
        #expect(DiscordFrame.drain(from: &buffer) == nil)
    }

    @Test func emptyBufferHasNoFrames() throws {
        var buffer = Data()
        let frames = try #require(DiscordFrame.drain(from: &buffer))
        #expect(frames.isEmpty)
    }
}
