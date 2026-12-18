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

@Suite("JSONPrimitive equality")
struct JSONPrimitiveEqualityTests {
    private func parse(_ json: String) throws -> JSONPrimitive {
        let bytes = Array(json.utf8)
        return try JSONDeserializer().deserialize(JSONPrimitive.self, from: bytes.span.bytes)
    }

    private func expectEqual(_ lhs: String, _ rhs: String) throws {
        let left = try parse(lhs)
        let right = try parse(rhs)
        #expect(left == right)
        #expect(right == left)
    }

    private func expectNotEqual(_ lhs: String, _ rhs: String) throws {
        let left = try parse(lhs)
        let right = try parse(rhs)
        #expect(left != right)
        #expect(right != left)
    }

    @Test func emptyDictionaries() throws {
        try expectEqual("{}", "{}")
        try expectNotEqual("{}", #"{"a":1}"#)
        try expectNotEqual("{}", #"{"a":{}}"#)
        try expectNotEqual(#"{"a":1}"#, "{}")
    }

    @Test func dictionariesOfDifferentSizes() throws {
        try expectNotEqual(#"{"a":1}"#, #"{"a":1,"b":2}"#)
        try expectNotEqual(#"{"b":2}"#, #"{"a":1,"b":2}"#)
        try expectNotEqual(#"{"a":1,"b":2}"#, #"{"a":1,"b":2,"c":3}"#)
        try expectNotEqual(#"{"a":1,"b":2,"c":3}"#, #"{"a":1,"b":2}"#)
    }

    @Test func sameSizeDictionariesWithDifferentKeys() throws {
        try expectNotEqual(#"{"a":1}"#, #"{"b":1}"#)
        try expectNotEqual(#"{"a":1,"b":2}"#, #"{"a":1,"c":2}"#)
        try expectNotEqual(#"{"a":1,"b":2}"#, #"{"c":1,"d":2}"#)
        // Key equality is byte-for-byte, so canonically equivalent strings with different UTF-8 bytes differ.
        try expectNotEqual("{\"\u{00E9}\":1}", "{\"e\u{0301}\":1}")
    }

    @Test func sameKeysWithDifferentValues() throws {
        try expectNotEqual(#"{"a":1}"#, #"{"a":2}"#)
        try expectNotEqual(#"{"a":1}"#, #"{"a":"1"}"#)
        try expectNotEqual(#"{"a":true}"#, #"{"a":1}"#)
        try expectNotEqual(#"{"a":null}"#, #"{"a":false}"#)
        try expectNotEqual(#"{"a":1}"#, #"{"a":1.0}"#)
        try expectNotEqual(#"{"a":[1,2]}"#, #"{"a":[2,1]}"#)
        try expectNotEqual(#"{"a":{"x":1}}"#, #"{"a":{"x":2}}"#)
    }

    @Test func nestedDictionaries() throws {
        try expectEqual(#"{"a":{"b":1}}"#, #"{"a":{"b":1}}"#)
        try expectNotEqual(#"{"a":{}}"#, #"{"a":{"b":1}}"#)
        try expectNotEqual(#"{"a":{"b":1}}"#, #"{"a":{"b":1,"c":2}}"#)
        try expectNotEqual(#"{"a":{"b":1}}"#, #"{"a":{"c":1}}"#)
        try expectNotEqual(#"{"a":{"b":1,"c":2}}"#, #"{"a":{"c":2,"d":1}}"#)
        try expectNotEqual(#"{"a":{}}"#, #"{"b":{}}"#)
        try expectEqual(#"{"a":{"b":1,"c":2}}"#, #"{"a":{"c":2,"b":1}}"#)
    }

    @Test func equalDictionariesIgnoreEntryOrder() throws {
        try expectEqual(#"{"a":1,"b":2}"#, #"{"b":2,"a":1}"#)
        try expectEqual(#"{"a":1,"b":2,"c":3}"#, #"{"c":3,"a":1,"b":2}"#)
        try expectEqual(#"{"a":{"x":1,"y":2},"b":[1,2]}"#, #"{"b":[1,2],"a":{"y":2,"x":1}}"#)
    }

    @Test func duplicateKeys() throws {
        try expectEqual(#"{"a":1,"a":2}"#, #"{"a":1,"a":2}"#)
        try expectNotEqual(#"{"a":1,"a":2}"#, #"{"a":1}"#)
        try expectNotEqual(#"{"a":1,"a":1}"#, #"{"a":1,"a":2}"#)
        try expectNotEqual(#"{"a":1,"a":2}"#, #"{"a":1,"a":1}"#)
        try expectEqual(#"{"a":1,"a":2}"#, #"{"a":2,"a":1}"#)
        try expectNotEqual(#"{"a":1,"a":1}"#, #"{"a":1,"b":1}"#)
    }

    @Test func arraysRemainOrdered() throws {
        try expectEqual("[1,2,3]", "[1,2,3]")
        try expectNotEqual("[1,2,3]", "[3,2,1]")
        try expectNotEqual("[]", "[1]")
        try expectNotEqual("[1]", "[]")
        try expectEqual(#"[{"a":1,"b":2}]"#, #"[{"b":2,"a":1}]"#)
        try expectNotEqual(#"[{"a":1,"b":2},{"c":3}]"#, #"[{"c":3},{"b":2,"a":1}]"#)
        try expectNotEqual("[[1,2],[3]]", "[[3],[1,2]]")
        try expectNotEqual(#"[{"a":1}]"#, #"[{"a":1},{"b":2}]"#)
    }

    @Test func valuesOfDifferentTypesAreNotEqual() throws {
        try expectNotEqual("{}", "[]")
        try expectNotEqual("{}", "null")
        try expectNotEqual("{}", "\"\"")
        try expectNotEqual("{}", "0")
        try expectNotEqual("{}", "false")
        try expectNotEqual("[]", "{}")
        try expectNotEqual("null", "false")
        try expectNotEqual("1", "\"1\"")
        try expectNotEqual("true", "1")
    }
}
