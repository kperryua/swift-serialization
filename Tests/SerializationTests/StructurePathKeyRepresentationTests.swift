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

struct StructurePathKeyRepresentationTests {
    static let combinedEscapedKey = "slash/\u{08}\u{0C}\n\r\t"

    struct KeyCase: Sendable {
        let json: String
        let expected: String
    }

    static let cases: [KeyCase] = [
        .init(json: #"{"name": 1}"#, expected: "name"),
        .init(json: #"{"café": 1}"#, expected: "café"),
        .init(json: #"{"n\u0061me": 1}"#, expected: "name"),
        .init(json: #"{"quo\"te": 1}"#, expected: "quo\"te"),
        .init(json: #"{"slash\\key": 1}"#, expected: "slash\\key"),
        .init(json: #"{"slash\/\b\f\n\r\t": 1}"#, expected: combinedEscapedKey),
        .init(json: #"{"": 1}"#, expected: ""),
        .init(json: #"{"\uD83D\uDE80": 1}"#, expected: "🚀"),
    ]

    enum PathComponent: Equatable {
        case string(String)
        case integer(Int)
        case index(Int)
    }

    static func pathComponents(of path: StructurePath) -> [PathComponent] {
        path.components.map { component in
            switch component {
            case .stringKey(let key): .string(key)
            case .integerKey(let key): .integer(key)
            case .index(let index): .index(index)
            }
        }
    }

    /// A field that records its unescaped key, so tests can assert on the name the deserializer reports.
    struct KeyCapture: DeserializationField {
        let key: String

        static func field(for key: UTF8Span) throws(DeserializationError) -> Self {
            Self(key: String(copying: key))
        }

        func withUTF8Span<T: ~Copyable, E>(_ closure: (UTF8Span) throws(E) -> T) throws(E) -> T {
            try closure(key.utf8Span)
        }
    }

    struct Capture: JSONDeserializable {
        var keys: [String] = []
        var pathKeys: [String] = []

        static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(
            from deserializer: consuming D
        ) throws(DeserializationError) -> Self {
            var result = Self()
            try deserializer.deserializeStruct { object throws(DeserializationError) in
                try object.deserializeEachKeyAndValue { key, value throws(DeserializationError) in
                    result.keys.append(key)
                    for component in value.structurePath.components {
                        if case .stringKey(let pathKey) = component {
                            result.pathKeys.append(pathKey)
                        }
                    }
                    _ = try value.deserialize(Int.self)
                    return false
                }
            }
            return result
        }
    }

    @Test(arguments: cases)
    func parserUsesSemanticKeys(testCase: KeyCase) throws {
        let result = try JSONDeserializer().deserialize(Capture.self, from: Data(testCase.json.utf8))
        #expect(result.keys == [testCase.expected])
        #expect(result.pathKeys == [testCase.expected])
    }

    @Test(arguments: cases)
    func primitiveUsesSemanticKeys(testCase: KeyCase) throws {
        let value = try JSONDeserializer().deserialize(JSONPrimitive.self, from: Data(testCase.json.utf8))
        var deserializer = JSONPrimitiveDeserializer(value: value)
        let result = try deserializer.deserialize(Capture.self)
        #expect(result.keys == [testCase.expected])
        #expect(result.pathKeys == [testCase.expected])
    }

    @Test
    func deserializeEachFieldUsesSemanticKeyAfterFieldCallbackReturns() throws {
        struct FieldCapture: JSONDeserializable {
            let path: [PathComponent]

            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(
                from deserializer: consuming D
            ) throws(DeserializationError) -> Self {
                var path: [PathComponent] = []
                try deserializer.deserializeStruct { object throws(DeserializationError) in
                    try object.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                        let field = try fieldDeserializer.deserialize(KeyCapture.self)
                        #expect(field.key == "slash/\u{08}\u{0C}\n\r\t")
                    } andValue: { valueDeserializer throws(DeserializationError) in
                        path = StructurePathKeyRepresentationTests.pathComponents(of: valueDeserializer.structurePath)
                        _ = try valueDeserializer.deserialize(Int.self)
                    }
                }
                return Self(path: path)
            }
        }

        let json = #"{"slash\/\b\f\n\r\t": 1}"#
        let result = try JSONDeserializer().deserialize(FieldCapture.self, from: Data(json.utf8))
        #expect(result.path == [.string(Self.combinedEscapedKey)])
    }

    @Test
    func deserializeEnumCaseReportsSemanticCaseKeyBeforeAssociatedFields() throws {
        struct EnumCapture: JSONDeserializable {
            let path: [PathComponent]

            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(
                from deserializer: consuming D
            ) throws(DeserializationError) -> Self {
                var path: [PathComponent] = []
                try deserializer.deserializeEnumCase { fieldDeserializer throws(DeserializationError) in
                    let field = try fieldDeserializer.deserialize(KeyCapture.self)
                    #expect(field.key == "slash/\u{08}\u{0C}\n\r\t")
                } associatedValues: { valuesDeserializer throws(DeserializationError) in
                    path = StructurePathKeyRepresentationTests.pathComponents(of: valuesDeserializer.structurePath)
                }
                return Self(path: path)
            }
        }

        let json = #"{"slash\/\b\f\n\r\t":{}}"#
        let result = try JSONDeserializer().deserialize(EnumCapture.self, from: Data(json.utf8))
        #expect(result.path == [.string(Self.combinedEscapedKey)])
    }

    @Test
    func nestedObjectArrayErrorReportsSemanticPathComponents() throws {
        struct NestedFailure: JSONDeserializable {
            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(
                from deserializer: consuming D
            ) throws(DeserializationError) -> Self {
                try deserializer.deserializeStruct { root throws(DeserializationError) in
                    try root.deserializeEachKeyAndValue { _, valueDeserializer throws(DeserializationError) in
                        try valueDeserializer.deserializeStruct { object throws(DeserializationError) in
                            try object.deserializeEachKeyAndValue { _, valueDeserializer throws(DeserializationError) in
                                try valueDeserializer.deserializeArray { array throws(DeserializationError) in
                                    try array.deserializeEachElement { element throws(DeserializationError) in
                                        try element.deserializeStruct { item throws(DeserializationError) in
                                            try item.deserializeEachKeyAndValue { _, valueDeserializer throws(DeserializationError) in
                                                _ = try valueDeserializer.deserialize(Int.self)
                                                return false
                                            }
                                        }
                                    }
                                }
                                return false
                            }
                        }
                        return false
                    }
                }
                return Self()
            }
        }

        let json = #"{"outer\/\b\f\n\r\t":{"items\/\b\f\n\r\t":[{"leaf\/\b\f\n\r\t":"not-an-int"}]}}"#
        do {
            _ = try JSONDeserializer().deserialize(NestedFailure.self, from: Data(json.utf8))
            Issue.record("Expected nested deserialize to throw")
        } catch {
            let structurePath = try #require(error.structurePath)
            #expect(StructurePathKeyRepresentationTests.pathComponents(of: structurePath) == [
                .string("outer/\u{08}\u{0C}\n\r\t"),
                .string("items/\u{08}\u{0C}\n\r\t"),
                .index(0),
                .string("leaf/\u{08}\u{0C}\n\r\t"),
            ])
        }
    }

    @Test
    func optimizedExpectedOrderFieldReportsPlainKey() throws {
        struct OrderedCapture: JSONDeserializable {
            let path: [PathComponent]

            enum Field: JSONOptimizedDeserializationField {
                case name

                var staticString: StaticString { "name" }

                static func field(for key: UTF8Span) throws(DeserializationError) -> Self {
                    switch UTF8SpanComparator(key) {
                    case "name": .name
                    default: throw .unknownKey(key)
                    }
                }
            }

            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(
                from deserializer: consuming D
            ) throws(DeserializationError) -> Self {
                var path: [PathComponent] = []
                try deserializer.deserializeStruct { object throws(DeserializationError) in
                    var inOrder = true
                    if let valueDeserializer = try object.expectField(Field.name, inOrder: &inOrder) {
                        path = StructurePathKeyRepresentationTests.pathComponents(of: valueDeserializer.structurePath)
                        _ = try valueDeserializer.deserialize(Int.self)
                    }
                    #expect(inOrder)
                }
                return Self(path: path)
            }
        }

        let json = #"{"name":1}"#
        let result = try JSONDeserializer().deserialize(OrderedCapture.self, from: Data(json.utf8))
        #expect(result.path == [.string("name")])
    }
}
