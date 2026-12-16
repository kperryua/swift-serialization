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
#if canImport(FoundationEssentials)
import FoundationEssentials
#elseif FOUNDATION_FRAMEWORK
import Foundation
#endif
import Serialization
import SerializationJSON

// MARK: - A format with typed keys

/// What the typed-key test format writes, and reads back.
enum TypedKeyToken: Equatable {
    case int(Int)
    case string(String)
    case map(Int)
    case end
}

/// A minimal format whose dictionary keys keep their type, as CBOR's do: an integer key is written as an integer.
struct TypedKeySerializer: CommonSerializer {
    typealias ArraySerializer = JSONDirectSerializer.ArraySerializer
    typealias StructSerializer = JSONDirectSerializer.StructSerializer
    typealias BytesSerializer = JSONDirectSerializer.BytesSerializer

    final class Output {
        var tokens: [TypedKeyToken] = []
    }
    let output: Output

    var structurePath: StructurePath { .init([]) }

    consuming func serialize(_ value: Int) throws(SerializationError) { output.tokens.append(.int(value)) }
    consuming func serialize(_ string: String) throws(SerializationError) { output.tokens.append(.string(string)) }
    consuming func serializeString(_ span: UTF8Span) throws(SerializationError) { output.tokens.append(.string(String(copying: span))) }

    consuming func beginDictionary(pairCount: Int?) throws(SerializationError) -> DictionarySerializer {
        output.tokens.append(.map(pairCount!))
        return DictionarySerializer(output: output)
    }

    struct DictionarySerializer: CommonDictionarySerializer {
        let output: Output
        var structurePath: StructurePath { .init([]) }
        mutating func keySerializer() throws(SerializationError) -> TypedKeySerializer { TypedKeySerializer(output: output) }
        mutating func valueSerializer() throws(SerializationError) -> TypedKeySerializer { TypedKeySerializer(output: output) }
        mutating func valueSerializer(forKey key: UTF8Span) throws(SerializationError) -> TypedKeySerializer {
            output.tokens.append(.string(String(copying: key)))
            return TypedKeySerializer(output: output)
        }
        consuming func finish() throws(SerializationError) { output.tokens.append(.end) }
    }

    static func serialize(_ value: some CommonSerializable) throws -> [TypedKeyToken] {
        let output = Output()
        try TypedKeySerializer(output: output).serialize(value)
        return output.tokens
    }
}

/// Reads what `TypedKeySerializer` writes. An integer key must arrive as an integer token, so a key read as a string fails.
struct TypedKeyDeserializer: CommonDeserializer {
    typealias StructDeserializer = JSONPrimitiveDeserializer.StructDeserializer
    typealias ArrayDeserializer = JSONPrimitiveDeserializer.ArrayDeserializer
    typealias FieldDeserializer = JSONPrimitiveDeserializer.FieldDeserializer

    final class Input {
        var tokens: [TypedKeyToken]
        init(_ tokens: [TypedKeyToken]) { self.tokens = tokens }
        func next() throws(DeserializationError) -> TypedKeyToken {
            guard !tokens.isEmpty else { throw .dataCorrupted(message: "Unexpected end of input") }
            return tokens.removeFirst()
        }
    }
    let input: Input

    var structurePath: StructurePath { .init([]) }

    consuming func deserialize(_: Int.Type) throws(DeserializationError) -> Int {
        guard case .int(let value) = try input.next() else { throw .dataCorrupted(message: "Expected an integer") }
        return value
    }

    consuming func deserialize(_: String.Type) throws(DeserializationError) -> String {
        guard case .string(let value) = try input.next() else { throw .dataCorrupted(message: "Expected a string") }
        return value
    }

    @_lifetime(immortal)
    consuming func deserializeString<V: DeserializationStringVisitor & ~Copyable>(_ visitor: borrowing V) throws(DeserializationError) -> V.DeserializedValue {
        try visitor.visitString(deserialize(String.self))
    }

    consuming func beginDictionary() throws(DeserializationError) -> DictionaryDeserializer {
        guard case .map(let count) = try input.next() else { throw .dataCorrupted(message: "Expected a map") }
        return DictionaryDeserializer(input: input, remaining: count)
    }

    struct DictionaryDeserializer: CommonDictionaryDeserializer {
        let input: Input
        var remaining: Int
        var capacityHint: Int? { remaining }
        var structurePath: StructurePath { .init([]) }
        mutating func nextKeyDeserializer() throws(DeserializationError) -> TypedKeyDeserializer? {
            guard remaining > 0 else { return nil }
            remaining -= 1
            return TypedKeyDeserializer(input: input)
        }
        mutating func nextValue() throws(DeserializationError) -> TypedKeyDeserializer { TypedKeyDeserializer(input: input) }
        consuming func finish() throws(DeserializationError) {
            guard try input.next() == .end else { throw .dataCorrupted(message: "Expected the end of the map") }
        }
    }

    static func deserialize<T: CommonDeserializable>(_: T.Type, from tokens: [TypedKeyToken]) throws -> T {
        try TypedKeyDeserializer(input: Input(tokens)).deserialize(T.self)
    }
}

// MARK: - Key types

/// A key type with a string representation and nothing else: it adopts the general protocols, as any other value does.
enum Fruit: String, Hashable, CommonSerializable, CommonDeserializable {
    case apple, pear
}

/// A key that is a struct, which a JSON object can't have as a key.
struct PointKey: Hashable, CommonSerializable {
    var x: Int
    func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serializeStruct(fieldCount: 1) { (s: inout _) throws(SerializationError) in
            try s.valueSerializer(forKey: "x".utf8Span).serialize(x)
        }
    }
}

// MARK: - Tests

@Suite struct DictionaryKeyTests {
    /// Goes through `CommonSerializable`, so the dictionary uses JSON's key serializer rather than its string-key fast path.
    private func commonJSON(_ value: some CommonSerializable) throws -> String {
        let bytes = try JSONSerializer().serialize(value)
        return bytes.withUnsafeBytes { String(decoding: $0, as: UTF8.self) }
    }

    /// Goes through `CommonDeserializable`, so the dictionary uses JSON's key deserializer.
    private func commonJSON<T: CommonDeserializable>(_: T.Type, from json: String) throws -> T {
        try JSONDeserializer().deserialize(T.self, from: json.utf8Span)
    }

    /// Deserializes from a `JSONPrimitive` dictionary, which uses the primitive deserializer's key deserializer.
    private func commonPrimitive<T: CommonDeserializable>(_: T.Type, keys: [String]) throws -> T {
        let entries = keys.map { (key: $0, value: JSONPrimitive.number(.init(extendedPrecisionRepresentation: "0"))) }
        return try T.deserialize(from: JSONPrimitiveDeserializer(value: .dictionary(entries)))
    }

    // MARK: Native keys

    @Test func integerKeysAreNativeInATypedKeyFormat() throws {
        #expect(try TypedKeySerializer.serialize([1: "a"]) == [.map(1), .int(1), .string("a"), .end])
        #expect(try TypedKeyDeserializer.deserialize([Int: String].self, from: [.map(1), .int(1), .string("a"), .end]) == [1: "a"])
        // An integer key is not interchangeable with its string form.
        #expect(throws: DeserializationError.self) {
            try TypedKeyDeserializer.deserialize([Int: String].self, from: [.map(1), .string("1"), .string("a"), .end])
        }
    }

    @Test func stringKeysAreStringsInATypedKeyFormat() throws {
        #expect(try TypedKeySerializer.serialize(["k": 1]) == [.map(1), .string("k"), .int(1), .end])
        #expect(try TypedKeySerializer.serialize([Fruit.pear: 1]) == [.map(1), .string("pear"), .int(1), .end])
        #expect(try TypedKeyDeserializer.deserialize([Fruit: Int].self, from: [.map(1), .string("pear"), .int(1), .end]) == [.pear: 1])
    }

    // MARK: JSON keys

    @Test func jsonKeySerializerQuotesIntegers() throws {
        #expect(try commonJSON([1: "a"]) == #"{"1":"a"}"#)
        #expect(try commonJSON([-7: 0]) == #"{"-7":0}"#)
        #expect(try commonJSON([Int.min: true]) == "{\"\(Int.min)\":true}")
        #expect(try commonJSON([UInt8.max: true]) == #"{"255":true}"#)
        #expect(try commonJSON(["k": 1]) == #"{"k":1}"#)
        #expect(try commonJSON([Fruit.apple: 1]) == #"{"apple":1}"#)
    }

    @Test func jsonKeySerializerRejectsNonStringKeys() throws {
        #expect(throws: SerializationError.self) { try commonJSON([PointKey(x: 1): 1]) }
    }

    @Test func jsonKeyDeserializerReadsIntegersFromKeyText() throws {
        #expect(try commonJSON([Int: String].self, from: #"{"1":"a","-7":"b"}"#) == [1: "a", -7: "b"])
        #expect(try commonJSON([Int: Bool].self, from: "{\"\(Int.min)\":true}") == [Int.min: true])
        #expect(try commonJSON([Int8: Bool].self, from: #"{"-128":true,"127":false}"#) == [-128: true, 127: false])
        #expect(try commonJSON([UInt64: Bool].self, from: "{\"\(UInt64.max)\":true}") == [UInt64.max: true])
        // The same text the `Int` key visitor accepts, so both of JSON's dictionary paths agree.
        #expect(try commonJSON([Int: Bool].self, from: #"{"+5":true}"#) == [5: true])
        // Escapes are decoded before the integer is parsed.
        #expect(try commonJSON([Int: Bool].self, from: #"{"\u0031\u0032":true}"#) == [12: true])
        #expect(try commonJSON([Fruit: Int].self, from: #"{"pear":1}"#) == [.pear: 1])
    }

    @Test(arguments: [#"{"":1}"#, #"{"-":1}"#, #"{"abc":1}"#, #"{"1.5":1}"#, #"{" 1":1}"#, #"{"128":1}"#, #"{"-129":1}"#])
    func jsonKeyDeserializerRejectsInvalidInt8Keys(json: String) throws {
        #expect(throws: DeserializationError.self) { try commonJSON([Int8: Int].self, from: json) }
    }

    @Test func jsonKeyDeserializerRejectsNegativeUnsignedKeys() throws {
        #expect(throws: DeserializationError.self) { try commonJSON([UInt: Int].self, from: #"{"-1":1}"#) }
    }

    @Test func primitiveKeyDeserializerReadsIntegersFromKeyText() throws {
        #expect(try commonPrimitive([Int: Int].self, keys: ["1", "-7", "\(Int.min)"]) == [1: 0, -7: 0, Int.min: 0])
        #expect(try commonPrimitive([String: Int].self, keys: ["a"]) == ["a": 0])
        // Throws rather than trapping, unlike a `JSONPrimitive.Number` parsed from non-numeric text.
        #expect(throws: DeserializationError.self) { try commonPrimitive([Int: Int].self, keys: ["abc"]) }
        #expect(throws: DeserializationError.self) { try commonPrimitive([UInt8: Int].self, keys: ["256"]) }
    }

    @Test func bothJSONDictionaryPathsProduceTheSameOutput() throws {
        let dictionary = [3: "c"]
        let viaJSONPath = try JSONSerializer().serialize(dictionary).withUnsafeBytes { String(decoding: $0, as: UTF8.self) }
        #expect(try commonJSON(dictionary) == viaJSONPath)
    }
}
