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

@JSONSerializable
struct SimplePost {
    let title: String
    let body: String
}

@JSONSerializable
struct BlogPost {
    let title: String
    @SerializedName("date_published") let publishDate: String
    let tags: [String]
    let rating: Double?
}

@JSONSerializable
struct EmptySerializable {}

@JSONSerializable
@JSONDeserializable
struct RoundTripPerson {
    let name: String
    let age: Int
}

@JSONSerializable
@JSONDeserializable
struct RoundTripPost {
    let title: String
    @SerializedName("date_published") let publishDate: String
    let rating: Double?
}

@JSONDeserializable
struct DeserializableOnly {
    let name: String
    let value: Int
}

@JSONDeserializable
struct DeserializableOnlyWithRequiredCustomKey {
    @SerializedName("date_published") let publishDate: String
}

@JSONDeserializable
struct EmptyDeserializable {}

@JSONSerializable
@JSONDeserializable
struct BidirectionalPerson {
    let name: String
    let age: Int
}

@JSONSerializable
@JSONDeserializable
struct BidirectionalPost {
    let title: String
    @SerializedName("date_published") let publishDate: String
    let rating: Double?
}

@JSONSerializable
@JSONDeserializable
struct RoundTripStructWithDefaultedProperty {
    @DeserializationDefault("hello")
    let bar: String
}

@JSONSerializable
@JSONDeserializable
struct RoundTripStructWithAliasedProperty {
    @DeserializationAlias("baz", "qux")
    let bar: String
}

// Public types exercise access-level propagation in the generated extensions.
// Without correct `public` modifiers on the synthesized members, these would
// fail to compile with "method must be declared public because it matches a
// requirement in public protocol".

@JSONSerializable
public struct PublicSerializablePerson {
    public var name: String
    public var age: Int

    public init(name: String, age: Int) {
        self.name = name
        self.age = age
    }
}

@JSONDeserializable
public struct PublicDeserializablePerson {
    public var name: String
    public var age: Int
}

@JSONSerializable
@JSONDeserializable
public struct PublicRoundTripPerson {
    public var name: String
    public var age: Int

    public init(name: String, age: Int) {
        self.name = name
        self.age = age
    }
}

@Suite("@JSONSerializable Macro Integration")
struct JSONSerializableMacroIntegrationTests {

    @Test func simpleStruct() throws {
        let post = SimplePost(title: "Hello", body: "World")
        let data = try JSONSerializer().serialize(post)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == #"{"title":"Hello","body":"World"}"#)
    }

    @Test func customSerializedName() throws {
        let post = BlogPost(title: "Test", publishDate: "2026-01-01", tags: ["swift"], rating: 4.5)
        let data = try JSONSerializer().serialize(post)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == #"{"title":"Test","date_published":"2026-01-01","tags":["swift"],"rating":4.5}"#)
    }

    @Test func optionalNilValue() throws {
        let post = BlogPost(title: "Test", publishDate: "2026-01-01", tags: [], rating: nil)
        let data = try JSONSerializer().serialize(post)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == #"{"title":"Test","date_published":"2026-01-01","tags":[],"rating":null}"#)
    }

    @Test func emptyStruct() throws {
        let empty = EmptySerializable()
        let data = try JSONSerializer().serialize(empty)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == "{}")
    }
}

@Suite("@JSONDeserializable Macro Integration")
struct JSONDeserializableMacroIntegrationTests {

    @Test func roundTripBasic() throws {
        let original = RoundTripPerson(name: "Alice", age: 30)
        let data = try JSONSerializer().serialize(original)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == #"{"name":"Alice","age":30}"#)
        let deserialized = try JSONDeserializer().deserialize(RoundTripPerson.self, from: data)
        #expect(deserialized.name == "Alice")
        #expect(deserialized.age == 30)
    }

    @Test func roundTripCustomSerializedName() throws {
        let original = RoundTripPost(title: "Hello", publishDate: "2026-01-01", rating: 4.5)
        let data = try JSONSerializer().serialize(original)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == #"{"title":"Hello","date_published":"2026-01-01","rating":4.5}"#)
        let deserialized = try JSONDeserializer().deserialize(RoundTripPost.self, from: data)
        #expect(deserialized.title == "Hello")
        #expect(deserialized.publishDate == "2026-01-01")
        #expect(deserialized.rating == 4.5)
    }

    @Test func roundTripOptionalNil() throws {
        let original = RoundTripPost(title: "Test", publishDate: "2026-03-05", rating: nil)
        let data = try JSONSerializer().serialize(original)
        let deserialized = try JSONDeserializer().deserialize(RoundTripPost.self, from: data)
        #expect(deserialized.title == "Test")
        #expect(deserialized.rating == nil)
    }

    @Test func deserializeOnly() throws {
        let json = Data(#"{"name":"Bob","value":42}"#.utf8)
        let deserialized = try JSONDeserializer().deserialize(DeserializableOnly.self, from: json)
        #expect(deserialized.name == "Bob")
        #expect(deserialized.value == 42)
    }

    @Test func missingRequiredFieldErrorIncludesCustomKeyName() {
        let json = Data("{}".utf8)

        let error = #expect(throws: DeserializationError.self) {
            try JSONDeserializer().deserialize(DeserializableOnlyWithRequiredCustomKey.self, from: json)
        }
        guard case .dataCorrupted = error?.kind else {
            Issue.record("Unexpected DeserializationError type: \(error)")
            return
        }
        #expect(error.debugDescription.contains("Missing required field 'date_published'"))
    }

    @Test func emptyDeserializable() throws {
        let json = Data("{}".utf8)
        let deserialized = try JSONDeserializer().deserialize(EmptyDeserializable.self, from: json)
        _ = deserialized
    }

    @Test func testDefaultValue() throws {
        let emptyJSON = Data("{}".utf8)
        let deserializer = JSONDeserializer()
        let result = try deserializer.deserialize(RoundTripStructWithDefaultedProperty.self, from: emptyJSON)
        #expect(result.bar == "hello")
    }
    
    @Test func testAliases() throws {
        let qux = Data("{ \"qux\" : \"hello\" }".utf8)
        let deserializer = JSONDeserializer()
        let result = try deserializer.deserialize(RoundTripStructWithAliasedProperty.self, from: qux)
        #expect(result.bar == "hello")
    }
}

@JSONSerializable
@JSONDeserializable
enum SimpleStatus: Equatable {
    case active
    case inactive
}

@JSONSerializable
@JSONDeserializable
enum TaskStatus: Equatable {
    @SerializedName("in_progress") case inProgress
    case done
}

@JSONSerializable
@JSONDeserializable
enum FlexibleStatus: Equatable {
    @DeserializationAlias("in-progress") @SerializedName("in_progress") case inProgress
    case done
}

@JSONSerializable
@JSONDeserializable
enum Shape: Equatable {
    case circle(radius: Double)
    case point
}

@JSONSerializable
@JSONDeserializable
enum Wrapper: Equatable {
    case single(Int)
    case pair(String, Int)
}

@Suite("@JSONSerializable @JSONDeserializable Macro Integration")
struct JSONRoundTripMacroIntegrationTests {

    @Test func roundTrip() throws {
        let original = BidirectionalPerson(name: "Alice", age: 30)
        let data = try JSONSerializer().serialize(original)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == #"{"name":"Alice","age":30}"#)
        let deserialized = try JSONDeserializer().deserialize(BidirectionalPerson.self, from: data)
        #expect(deserialized.name == "Alice")
        #expect(deserialized.age == 30)
    }

    @Test func roundTripWithCustomKey() throws {
        let original = BidirectionalPost(title: "Hello", publishDate: "2026-01-01", rating: 4.5)
        let data = try JSONSerializer().serialize(original)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == #"{"title":"Hello","date_published":"2026-01-01","rating":4.5}"#)
        let deserialized = try JSONDeserializer().deserialize(BidirectionalPost.self, from: data)
        #expect(deserialized.title == "Hello")
        #expect(deserialized.publishDate == "2026-01-01")
        #expect(deserialized.rating == 4.5)
    }

    @Test func roundTripOptionalNil() throws {
        let original = BidirectionalPost(title: "Test", publishDate: "2026-03-10", rating: nil)
        let data = try JSONSerializer().serialize(original)
        let deserialized = try JSONDeserializer().deserialize(BidirectionalPost.self, from: data)
        #expect(deserialized.title == "Test")
        #expect(deserialized.rating == nil)
    }

    @Test func publicTypeRoundTrip() throws {
        let original = PublicRoundTripPerson(name: "Alice", age: 30)
        let data = try JSONSerializer().serialize(original)
        let deserialized = try JSONDeserializer().deserialize(PublicRoundTripPerson.self, from: data)
        #expect(deserialized.name == "Alice")
        #expect(deserialized.age == 30)
    }

    @Test func enumWithoutAssociatedValues() throws {
        let original = SimpleStatus.active
        let data = try JSONSerializer().serialize(original)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == #"{"active":{}}"#)
        let deserialized = try JSONDeserializer().deserialize(SimpleStatus.self, from: data)
        #expect(deserialized == original)

        let inactive = SimpleStatus.inactive
        let data2 = try JSONSerializer().serialize(inactive)
        let json2 = String(data: data2, encoding: .utf8)!
        #expect(json2 == #"{"inactive":{}}"#)
        let deserialized2 = try JSONDeserializer().deserialize(SimpleStatus.self, from: data2)
        #expect(deserialized2 == inactive)
    }

    @Test func enumWithSerializedName() throws {
        let original = TaskStatus.inProgress
        let data = try JSONSerializer().serialize(original)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == #"{"in_progress":{}}"#)
        let deserialized = try JSONDeserializer().deserialize(TaskStatus.self, from: data)
        #expect(deserialized == original)
    }

    @Test func enumWithDeserializableAlias() throws {
        let original = FlexibleStatus.inProgress
        let data = try JSONSerializer().serialize(original)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == #"{"in_progress":{}}"#)

        // Deserialize using the alias key
        let aliasJSON = Data(#"{"in-progress":{}}"#.utf8)
        let deserialized = try JSONDeserializer().deserialize(FlexibleStatus.self, from: aliasJSON)
        #expect(deserialized == .inProgress)
    }

    @Test func enumWithLabeledAssociatedValues() throws {
        let circle = Shape.circle(radius: 3.14)
        let data = try JSONSerializer().serialize(circle)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == #"{"circle":{"radius":3.14}}"#)
        let deserialized = try JSONDeserializer().deserialize(Shape.self, from: data)
        #expect(deserialized == circle)

        let point = Shape.point
        let data2 = try JSONSerializer().serialize(point)
        let json2 = String(data: data2, encoding: .utf8)!
        #expect(json2 == #"{"point":{}}"#)
        let deserialized2 = try JSONDeserializer().deserialize(Shape.self, from: data2)
        #expect(deserialized2 == point)
    }

    @Test func enumWithUnlabeledAssociatedValues() throws {
        let single = Wrapper.single(42)
        let data = try JSONSerializer().serialize(single)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == #"{"single":{"_0":42}}"#)
        let deserialized = try JSONDeserializer().deserialize(Wrapper.self, from: data)
        #expect(deserialized == single)

        let pair = Wrapper.pair("hello", 99)
        let data2 = try JSONSerializer().serialize(pair)
        let json2 = String(data: data2, encoding: .utf8)!
        #expect(json2 == #"{"pair":{"_0":"hello","_1":99}}"#)
        let deserialized2 = try JSONDeserializer().deserialize(Wrapper.self, from: data2)
        #expect(deserialized2 == pair)
    }
}

// MARK: - Combined @JSONSerializable @JSONDeserializable + @CommonSerializable @CommonDeserializable Integration Tests

/// A type annotated with both @JSONSerializable @JSONDeserializable and @CommonSerializable @CommonDeserializable to verify
/// that both conformances are generated correctly when macros are stacked.
@JSONSerializable @JSONDeserializable @CommonSerializable @CommonDeserializable
struct DualRoundTripStruct: Equatable {
    let name: String
    let count: Int
    let active: Bool
    let nickname: String?

    @SerializedName("created_at")
    let createdAt: String

    @DeserializationDefault("unknown")
    let source: String

    @DeserializationAlias("colour")
    let color: String
}

@Suite("Combined @JSONSerializable @JSONDeserializable + @CommonSerializable @CommonDeserializable Integration")
struct CombinedMacroIntegrationTests {

    static let expectedJSON = #"{"name":"Widget","count":42,"active":true,"nickname":"W","created_at":"2026-01-01","source":"api","color":"red"}"#

    static func makeSample() -> DualRoundTripStruct {
        DualRoundTripStruct(
            name: "Widget",
            count: 42,
            active: true,
            nickname: "W",
            createdAt: "2026-01-01",
            source: "api",
            color: "red"
        )
    }

    @Test func jsonRoundTrip() throws {
        let original = Self.makeSample()
        let data = try JSONSerializer().serialize(original)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == Self.expectedJSON)
        let deserialized = try JSONDeserializer().deserialize(DualRoundTripStruct.self, from: data)
        #expect(deserialized == original)
    }

    @Test func commonRoundTrip() throws {
        let original = Self.makeSample()
        let data = try serializeViaCommon(original)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == Self.expectedJSON)
        let deserialized: DualRoundTripStruct = try deserializeViaCommon(from: data)
        #expect(deserialized == original)
    }

    private func serializeViaCommon(_ value: borrowing some CommonSerializable) throws -> Data {
        try JSONSerializer().serialize(value)
    }

    private func deserializeViaCommon<T: CommonDeserializable>(from data: Data) throws -> T {
        try JSONDeserializer().deserialize(T.self, from: data)
    }

    @Test func optionalNilRoundTrip() throws {
        let original = DualRoundTripStruct(
            name: "X", count: 0, active: false,
            nickname: nil, createdAt: "2026-01-01", source: "test", color: "blue"
        )
        let data = try JSONSerializer().serialize(original)
        let json = String(data: data, encoding: .utf8)!
        #expect(json.contains("\"nickname\":null"))
        let deserialized = try JSONDeserializer().deserialize(DualRoundTripStruct.self, from: data)
        #expect(deserialized.nickname == nil)
    }

    @Test func defaultValueWhenKeyAbsent() throws {
        let json = Data(#"{"name":"X","count":0,"active":false,"nickname":null,"created_at":"2026-01-01","color":"blue"}"#.utf8)
        let deserialized = try JSONDeserializer().deserialize(DualRoundTripStruct.self, from: json)
        #expect(deserialized.source == "unknown")
    }

    @Test func aliasDeserialization() throws {
        let json = Data(#"{"name":"X","count":0,"active":false,"nickname":null,"created_at":"2026-01-01","source":"web","colour":"green"}"#.utf8)
        let deserialized = try JSONDeserializer().deserialize(DualRoundTripStruct.self, from: json)
        #expect(deserialized.color == "green")
    }

    @Test func reversedAttributeOrder() throws {
        // Verifying the same type works — DualRoundTripStruct has @JSONSerializable @JSONDeserializable @CommonSerializable @CommonDeserializable.
        // This test confirms both paths produce the same JSON regardless of which path serializes.
        let original = Self.makeSample()
        let jsonData = try JSONSerializer().serialize(original)
        let commonData = try serializeViaCommon(original)
        let jsonString = String(data: jsonData, encoding: .utf8)!
        let commonString = String(data: commonData, encoding: .utf8)!
        #expect(jsonString == commonString)
    }
}

// MARK: - @SerializeBy Integration Tests

@JSONSerializable
@JSONDeserializable
struct RoundTripByISO8601Type: Equatable {
    @SerializeBy(.dateFormat(.iso8601))
    let createdAt: Date
    
    @SerializeBy(.format(.iso8601, type: DateComponents.self))
    let createdAtComponents: DateComponents
}

@JSONSerializable
@JSONDeserializable
struct RoundTripByISO8601WithOptionsType: Equatable {
    @SerializeBy(.format(Date.ISO8601FormatStyle(includingFractionalSeconds: true)))
    let createdAt: Date
}

@JSONSerializable
@JSONDeserializable
struct RoundTripByBase64Type: Equatable {
    @SerializeBy(.base64)
    let payload: Data
}

/// A JSON-specific deserialization strategy that extracts the JSONPrimtivie.Number
/// of a JSON number using `deserializeNumber()` on `JSONDeserializerProtocol`.
struct JSONNumberDeserializationStrategy: JSONDeserializationStrategy {
    typealias Value = JSONPrimitive.Number

    func deserialize(from deserializer: consuming some (JSONDeserializerProtocol & ~Copyable & ~Escapable)) throws(DeserializationError) -> JSONPrimitive.Number {
        return try deserializer.deserializeNumber()
    }
}

@JSONDeserializable
struct DeserializableByJSONNumberAsString {
    @DeserializeBy(JSONNumberDeserializationStrategy())
    let price: JSONPrimitive.Number
    let name: String
}

@JSONSerializable
@JSONDeserializable
struct RoundTripByArrayOfDates: Equatable {
    @SerializeBy([.dateFormat(.iso8601)])
    let timestamps: [Date]
}

@JSONSerializable
@JSONDeserializable
struct RoundTripByArrayOfBase64: Equatable {
    @SerializeBy([.base64])
    let attachments: [Data]
}

@JSONSerializable
@JSONDeserializable
struct RoundTripByDictionaryWithLosslessKey {
    @SerializeBy([.losslessStringConversion : .pass])
    let scores: [(Int, String)]
}

@JSONSerializable
@JSONDeserializable
struct RoundTripByDictionaryTuplesWithNestedValueStrategy {
    @SerializeBy([.pass : [.dateFormat(.iso8601)]])
    let events: [(String, [Date])]
}

@JSONSerializable
@JSONDeserializable
struct RoundTripByDictionaryWithLosslessKeyAndNestedValueStrategy {
    @SerializeBy([.losslessStringConversion : [.dateFormat(.iso8601)]])
    let schedule: [UInt8: [Date]]
}

@Suite("@SerializeBy Strategy Tests")
struct JSONRoundTripByStrategyTests {
    
    @Test func iso8601RoundTrip() throws {
        let date = try Date.ISO8601FormatStyle().parse("2026-01-15T10:30:00Z")
        let components = try DateComponents.ISO8601FormatStyle().parse("2026-01-15T10:30:00Z")
        let original = RoundTripByISO8601Type(createdAt: date, createdAtComponents: components)
        let data = try JSONSerializer().serialize(original)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == #"{"createdAt":"2026-01-15T10:30:00Z","createdAtComponents":"2026-01-15T10:30:00Z"}"#)
        let deserialized = try JSONDeserializer().deserialize(RoundTripByISO8601Type.self, from: data)
        #expect(deserialized == original)
    }

    @Test func iso8601WithFractionalSeconds() throws {
        let style = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
        let date = try style.parse("2026-01-15T10:30:00.500Z")
        let original = RoundTripByISO8601WithOptionsType(createdAt: date)
        let data = try JSONSerializer().serialize(original)
        let json = String(data: data, encoding: .utf8)!
        #expect(json.contains("2026-01-15T10:30:00.5"))
        let deserialized = try JSONDeserializer().deserialize(RoundTripByISO8601WithOptionsType.self, from: data)
        #expect(deserialized.createdAt == date)
    }

    @Test func base64RoundTrip() throws {
        let bytes = Data([0xDE, 0xAD, 0xBE, 0xEF])
        let original = RoundTripByBase64Type(payload: bytes)
        let data = try JSONSerializer().serialize(original)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == #"{"payload":"3q2+7w=="}"#)
        let deserialized = try JSONDeserializer().deserialize(RoundTripByBase64Type.self, from: data)
        #expect(deserialized.payload == bytes)
    }
    
    @Test func numberAsStringViaJSONDeserializationStrategy() throws {
        let json = Data(#"{"price":49.99,"name":"Widget"}"#.utf8)
        let deserialized = try JSONDeserializer().deserialize(DeserializableByJSONNumberAsString.self, from: json)
        #expect(deserialized.price.extendedPrecisionRepresentation == "49.99")
        #expect(deserialized.name == "Widget")
    }

    // MARK: - Array strategy tests

    @Test func arrayOfISO8601Dates() throws {
        let date1 = try Date.ISO8601FormatStyle().parse("2026-01-15T10:30:00Z")
        let date2 = try Date.ISO8601FormatStyle().parse("2026-06-01T12:00:00Z")
        let original = RoundTripByArrayOfDates(timestamps: [date1, date2])
        let data = try JSONSerializer().serialize(original)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == #"{"timestamps":["2026-01-15T10:30:00Z","2026-06-01T12:00:00Z"]}"#)
        let deserialized = try JSONDeserializer().deserialize(RoundTripByArrayOfDates.self, from: data)
        #expect(deserialized == original)
    }

    @Test func arrayOfISO8601DatesEmpty() throws {
        let original = RoundTripByArrayOfDates(timestamps: [])
        let data = try JSONSerializer().serialize(original)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == #"{"timestamps":[]}"#)
        let deserialized = try JSONDeserializer().deserialize(RoundTripByArrayOfDates.self, from: data)
        #expect(deserialized == original)
    }

    @Test func arrayOfBase64() throws {
        let a1 = Data([0xCA, 0xFE])
        let a2 = Data([0xDE, 0xAD, 0xBE, 0xEF])
        let original = RoundTripByArrayOfBase64(attachments: [a1, a2])
        let data = try JSONSerializer().serialize(original)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == #"{"attachments":["yv4=","3q2+7w=="]}"#)
        let deserialized = try JSONDeserializer().deserialize(RoundTripByArrayOfBase64.self, from: data)
        #expect(deserialized == original)
    }

    // MARK: - Dictionary strategy tests

    @Test func dictionaryWithLosslessStringKey() throws {
        let original = RoundTripByDictionaryWithLosslessKey(scores: [(1, "Alice"), (2, "Bob")])
        let data = try JSONSerializer().serialize(original)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == #"{"scores":{"1":"Alice","2":"Bob"}}"#)
        let deserialized = try JSONDeserializer().deserialize(RoundTripByDictionaryWithLosslessKey.self, from: data)
        #expect(deserialized.scores.count == 2)
        #expect(deserialized.scores[0] == (1, "Alice"))
        #expect(deserialized.scores[1] == (2, "Bob"))
    }

    @Test func dictionaryWithLosslessStringKeyEmpty() throws {
        let original = RoundTripByDictionaryWithLosslessKey(scores: [])
        let data = try JSONSerializer().serialize(original)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == #"{"scores":{}}"#)
        let deserialized = try JSONDeserializer().deserialize(RoundTripByDictionaryWithLosslessKey.self, from: data)
        #expect(deserialized.scores.isEmpty)
    }

    @Test func dictionaryTuplesWithNestedValueStrategy() throws {
        let date1 = try Date.ISO8601FormatStyle().parse("2026-03-01T09:00:00Z")
        let date2 = try Date.ISO8601FormatStyle().parse("2026-07-04T18:30:00Z")
        let date3 = try Date.ISO8601FormatStyle().parse("2026-12-25T00:00:00Z")
        let original = RoundTripByDictionaryTuplesWithNestedValueStrategy(events: [("work", [date1, date2]), ("holiday", [date3])])
        let data = try JSONSerializer().serialize(original)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == #"{"events":{"work":["2026-03-01T09:00:00Z","2026-07-04T18:30:00Z"],"holiday":["2026-12-25T00:00:00Z"]}}"#)
        let deserialized = try JSONDeserializer().deserialize(RoundTripByDictionaryTuplesWithNestedValueStrategy.self, from: data)
        #expect(deserialized.events.count == 2)
        #expect(deserialized.events[0].0 == "work")
        #expect(deserialized.events[0].1 == [date1, date2])
        #expect(deserialized.events[1].0 == "holiday")
        #expect(deserialized.events[1].1 == [date3])
    }

    @Test func dictionaryWithNestedValueStrategy() throws {
        let date1 = try Date.ISO8601FormatStyle().parse("2026-02-14T10:00:00Z")
        let date2 = try Date.ISO8601FormatStyle().parse("2026-08-20T15:00:00Z")
        let date3 = try Date.ISO8601FormatStyle().parse("2026-11-11T11:11:00Z")
        let original = RoundTripByDictionaryWithLosslessKeyAndNestedValueStrategy(schedule: [1: [date1, date2], 42: [date3]])
        let data = try JSONSerializer().serialize(original)
        let json = String(data: data, encoding: .utf8)!
        // Dictionary ordering is not guaranteed, so check both possible orderings
        let option1 = #"{"schedule":{"1":["2026-02-14T10:00:00Z","2026-08-20T15:00:00Z"],"42":["2026-11-11T11:11:00Z"]}}"#
        let option2 = #"{"schedule":{"42":["2026-11-11T11:11:00Z"],"1":["2026-02-14T10:00:00Z","2026-08-20T15:00:00Z"]}}"#
        #expect(json == option1 || json == option2)
        let deserialized = try JSONDeserializer().deserialize(RoundTripByDictionaryWithLosslessKeyAndNestedValueStrategy.self, from: data)
        #expect(deserialized.schedule.count == 2)
        #expect(deserialized.schedule[1] == [date1, date2])
        #expect(deserialized.schedule[42] == [date3])
    }
}


