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

/// Errors from malformed input must build their structure path from live path nodes (GitHub issue #32). Run these under
/// AddressSanitizer to check that.
struct StructurePathNodeLifetimeTests {
    typealias PathComponent = StructurePathKeyRepresentationTests.PathComponent

    static func error<T: JSONDeserializable>(deserializing type: T.Type, from json: String) -> DeserializationError? {
        let bytes = Array(json.utf8)
        return #expect(throws: DeserializationError.self) {
            _ = try JSONDeserializer().deserialize(type, from: bytes.span.bytes)
        }
    }

    static func path(_ error: DeserializationError?) -> [PathComponent]? {
        error?.structurePath.map(StructurePathKeyRepresentationTests.pathComponents(of:))
    }

    @Test func issueReproducer() {
        // The issue's input. A non-string key is now rejected before the key deserializer exists, so this no longer reaches
        // the stale node that the issue found; it must still be a clean error.
        let error = Self.error(deserializing: [String: [Int]].self, from: #"{{"":[}"#)
        #expect(Self.path(error) == [])
        #expect(error?.sourceLocation?.byteOffset == 1)
    }

    @Test func deepUnterminatedArraysInDictionary() {
        let error = Self.error(deserializing: [String: JSONPrimitive].self, from: #"{"c":[[[[[[[[[[[[[[["#)
        #expect(Self.path(error) == [.string("c")] + Array(repeating: .index(0), count: 14))
    }

    @Test func errorInArrayInDictionaryInArray() {
        let error = Self.error(deserializing: [[String: [Int]]].self, from: #"[{"a":[1]},{"b":[1,2,x]}]"#)
        #expect(Self.path(error) == [.index(1), .string("b"), .index(2)])
    }

    @Test func errorInDictionaryInArrayInDictionary() {
        let error = Self.error(deserializing: [String: [[String: Int]]].self, from: #"{"k":[{},{"y":1,"z":true}]}"#)
        #expect(Self.path(error) == [.string("k"), .index(1), .string("z")])
    }

    @Test func errorInDeeplyNestedContainers() {
        // 34 containers deep, each with its own path node.
        let depth = 17
        let json = String(repeating: #"{"k":["#, count: depth) + "x"
        let error = Self.error(deserializing: [String: [Int]].self, from: json)
        let expected: [PathComponent] = Array(repeating: [.string("k"), .index(0)], count: depth).flatMap { $0 }
        #expect(Self.path(error) == expected)
    }

    @Test func errorAfterNestedContainersFinish() {
        let error = Self.error(deserializing: [[Int]].self, from: #"[[1],[2,3],"x"]"#)
        #expect(Self.path(error) == [.index(2)])
    }

    @Test func truncatedDocumentStillReportsItsOwnError() {
        // Running out of input inside containers is an end-of-file error, not a nesting error.
        let error = Self.error(deserializing: [[[[Int]]]].self, from: "[[[")
        #expect(error?.message?.contains("nested") == false)
        #expect(Self.path(error) == [.index(0), .index(0)])
    }
}

/// The serializer reads its structure paths from path nodes that its containers lend to their children (`MutableRef`),
/// so it has no shared pointer to go stale. These check that each leaf sees the right path however containers nest and finish.
struct SerializationStructurePathTests {
    typealias PathComponent = StructurePathKeyRepresentationTests.PathComponent

    final class Recorder: @unchecked Sendable { var paths: [[PathComponent]] = [] }

    indirect enum Shape {
        case array([Shape])
        case dictionary([(String, Shape)])
        case leaf
    }

    struct Probe: JSONSerializable {
        let shape: Shape
        let recorder: Recorder

        func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
            try Self.write(shape, to: serializer, recorder: recorder)
        }

        static func write(_ shape: Shape, to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable, recorder: Recorder) throws(SerializationError) {
            switch shape {
            case .array(let elements):
                var array = try serializer.beginArray()
                for element in elements {
                    try write(element, to: array.elementSerializer(), recorder: recorder)
                }
                try array.finish()
            case .dictionary(let entries):
                var dictionary = try serializer.beginDictionary()
                for (key, value) in entries {
                    try write(value, to: dictionary.valueSerializer(forKey: key.utf8Span), recorder: recorder)
                }
                try dictionary.finish()
            case .leaf:
                recorder.paths.append(StructurePathKeyRepresentationTests.pathComponents(of: serializer.structurePath))
                try serializer.serialize(0)
            }
        }
    }

    /// The path each leaf of `shape` saw while serializing, and the JSON written.
    static func leafPaths(of shape: Shape) throws -> (paths: [[PathComponent]], json: String) {
        let recorder = Recorder()
        let bytes: [UInt8] = try JSONSerializer().serialize(Probe(shape: shape, recorder: recorder)) { span in
            span.withUnsafeBytes { Array($0) }
        }
        return (recorder.paths, String(decoding: bytes, as: UTF8.self))
    }

    @Test func arrayInDictionaryInArray() throws {
        let shape = Shape.array([
            .dictionary([("a", .array([.leaf]))]),
            .dictionary([("b", .array([.leaf, .leaf, .leaf]))]),
        ])
        let result = try Self.leafPaths(of: shape)
        #expect(result.paths == [
            [.index(0), .string("a"), .index(0)],
            [.index(1), .string("b"), .index(0)],
            [.index(1), .string("b"), .index(1)],
            [.index(1), .string("b"), .index(2)],
        ])
        #expect(result.json == #"[{"a":[0]},{"b":[0,0,0]}]"#)
    }

    @Test func dictionaryInArrayInDictionary() throws {
        let shape = Shape.dictionary([("k", .array([
            .dictionary([]),
            .dictionary([("y", .leaf), ("z", .leaf)]),
        ]))])
        let result = try Self.leafPaths(of: shape)
        #expect(result.paths == [
            [.string("k"), .index(1), .string("y")],
            [.string("k"), .index(1), .string("z")],
        ])
    }

    @Test func leafAfterNestedContainersFinish() throws {
        let shape = Shape.array([.array([.leaf]), .array([.leaf, .leaf]), .leaf])
        let result = try Self.leafPaths(of: shape)
        #expect(result.paths == [
            [.index(0), .index(0)],
            [.index(1), .index(0)],
            [.index(1), .index(1)],
            [.index(2)],
        ])
    }

    @Test func deeplyNestedContainers() throws {
        // 100 containers deep.
        let depth = 50
        var shape = Shape.leaf
        for _ in 0..<depth {
            shape = .dictionary([("k", .array([shape]))])
        }
        let result = try Self.leafPaths(of: shape)
        let expected: [PathComponent] = Array(repeating: [.string("k"), .index(0)], count: depth).flatMap { $0 }
        #expect(result.paths == [expected])
    }

    @Test func keysNeedingEscapes() throws {
        let shape = Shape.dictionary([(#"a"b"#, .array([.leaf])), ("c\nd", .leaf)])
        let result = try Self.leafPaths(of: shape)
        #expect(result.paths == [[.string(#"a"b"#), .index(0)], [.string("c\nd")]])
    }
}
