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

// An enum with a raw value that the library can serialize uses the raw value, like `Codable` does. Any other enum, including
// one whose raw type can't be serialized, keeps the macros' case-by-case representation. (GitHub issue #26)

@JSONSerializable
@JSONDeserializable
enum RawStatus: String {
    case began
    case ended = "END"
}

@JSONSerializable
@JSONDeserializable
enum RawPriority: Int {
    case low = 1
    case high = 10
}

@JSONSerializable
@JSONDeserializable
struct RawEvent {
    var status: RawStatus
    var priority: RawPriority
}

@CommonSerializable
@CommonDeserializable
enum CommonRawStatus: String {
    case began
    case ended = "END"
}

@CommonSerializable
@CommonDeserializable
struct CommonRawEvent {
    var status: CommonRawStatus
}

/// A raw type that is not one of the standard types.
struct Slug: Equatable, ExpressibleByStringLiteral, JSONSerializable, JSONDeserializable {
    var text: String
    init(stringLiteral value: String) { text = value }
    func serialize<S: JSONSerializerProtocol & ~Copyable & ~Escapable>(to serializer: consuming S) throws(SerializationError) {
        try serializer.serialize(text)
    }
    static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Slug {
        Slug(stringLiteral: try deserializer.deserialize(String.self))
    }
}

@JSONSerializable
@JSONDeserializable
enum Page: Slug {
    case home = "index"
    case about = "about-us"
}

/// `Character` has no serializable conformance, so this enum can't use its raw value.
@JSONSerializable
@JSONDeserializable
enum Grade: Character {
    case a = "A"
    case b = "B"
}

@JSONSerializable
@JSONDeserializable
enum Compass: CaseIterable {
    case north
    case south
}

@JSONSerializable
@JSONDeserializable
public enum PublicRawStatus: String {
    case began
    case ended = "END"
}

@JSONSerializable
@JSONDeserializable
enum Token: ~Copyable {
    case open
    case close
}

private func json<T: JSONSerializable>(_ value: T) throws -> String {
    String(decoding: try JSONSerializer().serialize(value) as Data, as: UTF8.self)
}

private func decode<T: JSONDeserializable>(_ type: T.Type, _ text: String) throws -> T {
    try JSONDeserializer().deserialize(type, from: Data(text.utf8))
}

private func commonJSON<T: CommonSerializable>(_ value: T) throws -> String {
    String(decoding: try JSONSerializer().serialize(value) as Data, as: UTF8.self)
}

private func commonDecode<T: CommonDeserializable>(_ type: T.Type, _ text: String) throws -> T {
    try JSONDeserializer().deserialize(type, from: Data(text.utf8))
}

@Suite("Enums with raw values")
struct RawValueEnumMacroTests {
    @Test func jsonEnumUsesItsRawValue() throws {
        #expect(try json(RawStatus.ended) == #""END""#)
        #expect(try json(RawStatus.began) == #""began""#)
        #expect(try json(RawPriority.high) == "10")
        #expect(try decode(RawStatus.self, #""END""#) == .ended)
        #expect(try decode(RawPriority.self, "1") == .low)
    }

    @Test func jsonEnumPropertyUsesItsRawValue() throws {
        #expect(try json(RawEvent(status: .ended, priority: .high)) == #"{"status":"END","priority":10}"#)
        let event = try decode(RawEvent.self, #"{"status":"began","priority":1}"#)
        #expect(event.status == .began)
        #expect(event.priority == .low)
    }

    @Test func jsonEnumRejectsAnUnknownRawValue() {
        #expect(throws: DeserializationError.self) { try decode(RawStatus.self, #""nope""#) }
        #expect(throws: DeserializationError.self) { try decode(RawStatus.self, #"{"ended":{}}"#) }
        #expect(throws: DeserializationError.self) { try decode(RawPriority.self, "11") }
    }

    @Test func commonEnumUsesItsRawValue() throws {
        #expect(try commonJSON(CommonRawEvent(status: .ended)) == #"{"status":"END"}"#)
        #expect(try commonDecode(CommonRawEvent.self, #"{"status":"began"}"#).status == .began)
        #expect(throws: DeserializationError.self) { try commonDecode(CommonRawEvent.self, #"{"status":"nope"}"#) }
    }

    @Test func enumWithACustomRawTypeUsesItsRawValue() throws {
        #expect(try json(Page.about) == #""about-us""#)
        #expect(try decode(Page.self, #""index""#) == .home)
    }

    @Test func enumWhoseRawTypeCannotBeSerializedKeepsTheKeyedForm() throws {
        #expect(try json(Grade.a) == #"{"a":{}}"#)
        #expect(try decode(Grade.self, #"{"b":{}}"#) == .b)
    }

    @Test func enumWithoutARawTypeKeepsTheKeyedForm() throws {
        #expect(try json(Compass.north) == #"{"north":{}}"#)
        #expect(try decode(Compass.self, #"{"south":{}}"#) == .south)
    }

    @Test func publicEnumUsesItsRawValue() throws {
        #expect(try json(PublicRawStatus.ended) == #""END""#)
        #expect(try decode(PublicRawStatus.self, #""began""#) == .began)
    }

    @Test func noncopyableEnumKeepsTheKeyedForm() throws {
        let data: Data = try JSONSerializer().serialize(Token.close)
        #expect(String(decoding: data, as: UTF8.self) == #"{"close":{}}"#)
        let token = try JSONDeserializer().deserialize(Token.self, from: Data(#"{"open":{}}"#.utf8))
        switch token {
        case .open: break
        case .close: Issue.record("Expected .open")
        }
    }
}
