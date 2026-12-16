//===----------------------------------------------------------------------===//
//
// This source file is part of the Swift.org open source project
//
// Copyright (c) 2026 Apple Inc. and the Swift project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See https://swift.org/LICENSE.txt for license information
// See https://swift.org/CONTRIBUTORS.txt for the list of Swift project authors
//
//===----------------------------------------------------------------------===//

import Testing
import Serialization
import SerializationJSON

@Suite("Bytes visiting")
struct BytesVisitorTests {
    // MARK: - Visitors

    protocol ProbeVisitor: DeserializationBytesVisitor, ~Copyable {
        init()
    }

    /// Implements only the required method, so it relies on the default implementations to receive everything.
    struct RequiredMethodVisitor: ProbeVisitor {
        typealias DeserializedValue = [UInt8]
        func visitBytes(_ span: RawSpan) throws(DeserializationError) -> [UInt8] {
            span.withUnsafeBytes { Array($0) }
        }
    }

    /// Also implements the chunked method, which must see the same bytes as the required one.
    struct ChunkedVisitor: ProbeVisitor {
        typealias DeserializedValue = [UInt8]
        func visitBytes(_ span: RawSpan) throws(DeserializationError) -> [UInt8] {
            span.withUnsafeBytes { Array($0) }
        }
        func visitBytes(_ iterator: inout some (DeserializationBytesIterator & ~Copyable & ~Escapable)) throws(DeserializationError) -> [UInt8] {
            var all = [UInt8]()
            while let chunk = try iterator.nextChunk() {
                all += chunk.withUnsafeBytes { Array($0) }
            }
            return all
        }
    }

    /// Reads one chunk and stops, so the deserializer has to cope with unread input.
    struct FirstChunkVisitor: ProbeVisitor {
        typealias DeserializedValue = [UInt8]
        func visitBytes(_ span: RawSpan) throws(DeserializationError) -> [UInt8] {
            span.withUnsafeBytes { Array($0.prefix(1)) }
        }
        func visitBytes(_ iterator: inout some (DeserializationBytesIterator & ~Copyable & ~Escapable)) throws(DeserializationError) -> [UInt8] {
            guard let chunk = try iterator.nextChunk() else { return [] }
            return chunk.withUnsafeBytes { Array($0.prefix(1)) }
        }
    }

    /// A visitor that can't be copied.
    struct NoncopyableVisitor: ProbeVisitor, ~Copyable {
        typealias DeserializedValue = Int
        init() {}
        func visitBytes(_ span: RawSpan) throws(DeserializationError) -> Int { span.byteCount }
    }

    /// Deserializes bytes by handing them to a visitor of type `V`.
    struct Probe<V: ProbeVisitor & ~Copyable>: CommonDeserializable where V.DeserializedValue: Copyable & Escapable {
        var value: V.DeserializedValue
        static func deserialize(from deserializer: consuming some (CommonDeserializer & ~Copyable & ~Escapable)) throws(DeserializationError) -> Self {
            let visitor = V()
            return Self(value: try deserializer.deserializeBytes(visitor))
        }
    }

    // MARK: - Helpers

    /// Runs a visitor over the JSON with both the parser and the primitive deserializer.
    func run<V: ProbeVisitor & ~Copyable>(_ visitor: V.Type, _ json: String) throws -> [V.DeserializedValue] where V.DeserializedValue: Copyable & Escapable {
        let input = Array(json.utf8)
        let fromParser = try JSONDeserializer().deserialize(Probe<V>.self, from: input.span.bytes).value
        let primitive = try JSONDeserializer().deserialize(JSONPrimitive.self, from: input.span.bytes)
        var primitiveDeserializer = JSONPrimitiveDeserializer(value: primitive)
        let fromPrimitive = try primitiveDeserializer.deserialize(Probe<V>.self).value
        return [fromParser, fromPrimitive]
    }

    func base64(_ bytes: [UInt8]) -> String {
        let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/".utf8)
        var out = [UInt8]()
        var i = 0
        while i < bytes.count {
            let b0 = bytes[i], b1 = i + 1 < bytes.count ? bytes[i + 1] : 0, b2 = i + 2 < bytes.count ? bytes[i + 2] : 0
            out.append(alphabet[Int(b0 >> 2)])
            out.append(alphabet[Int((b0 & 3) << 4 | b1 >> 4)])
            out.append(i + 1 < bytes.count ? alphabet[Int((b1 & 15) << 2 | b2 >> 6)] : UInt8(ascii: "="))
            out.append(i + 2 < bytes.count ? alphabet[Int(b2 & 63)] : UInt8(ascii: "="))
            i += 3
        }
        return String(decoding: out, as: UTF8.self)
    }

    func pattern(_ count: Int) -> [UInt8] { (0..<count).map { UInt8(truncatingIfNeeded: $0 &* 31 &+ 7) } }
    func quoted(_ s: String) -> String { "\"" + s + "\"" }
    func intArray(_ bytes: [UInt8]) -> String { "[" + bytes.map(String.init).joined(separator: ",") + "]" }

    // MARK: - Tests

    /// Whichever methods a visitor implements, it sees exactly the bytes, for short and long values.
    @Test func everyVisitorSeesTheSameBytes() throws {
        for size in [0, 1, 16, 10_000] {
            let expected = pattern(size)
            for json in [quoted(base64(expected)), intArray(expected)] {
                #expect(try run(RequiredMethodVisitor.self, json) == [expected, expected], "size \(size)")
                #expect(try run(ChunkedVisitor.self, json) == [expected, expected], "size \(size)")
            }
        }
    }

    /// A visitor may stop reading, and the rest of the input must still be consumed and validated.
    @Test func stoppingEarlyDoesNotDerailTheRest() throws {
        let expected = pattern(1000)
        let json = "[" + intArray(expected) + "," + quoted(base64(expected)) + "]"
        let values = try JSONDeserializer().deserialize([Probe<FirstChunkVisitor>].self, from: Array(json.utf8).span.bytes)
        #expect(values.map(\.value) == [[expected[0]], [expected[0]]])

        // The unread part of the first value is still validated.
        let bad = "[" + String(intArray(expected).dropLast()) + ",null]]"
        #expect(throws: DeserializationError.self) {
            try JSONDeserializer().deserialize([Probe<FirstChunkVisitor>].self, from: Array(bad.utf8).span.bytes)
        }
    }

    @Test func noncopyableVisitorsAreAccepted() throws {
        #expect(try run(NoncopyableVisitor.self, quoted(base64(pattern(16)))) == [16, 16])
        #expect(try run(NoncopyableVisitor.self, intArray(pattern(16))) == [16, 16])
    }

    /// Elements that aren't bytes are an error from both deserializers, whether or not the visitor reads them.
    @Test func invalidArrayElementsThrow() throws {
        for json in ["[256]", "[-1]", "[1,2,300]", "[1.5]", "[\"a\"]", "[null]", "[[1]]"] {
            #expect(throws: DeserializationError.self, "\(json)") { try run(RequiredMethodVisitor.self, json) }
            #expect(throws: DeserializationError.self, "\(json)") { try run(ChunkedVisitor.self, json) }
        }
    }
}
