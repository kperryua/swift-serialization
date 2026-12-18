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

import SwiftSyntaxMacros
import SwiftSyntaxMacrosTestSupport
import SwiftSyntaxMacrosGenericTestSupport
import Testing
import SerializationMacros

/// Tests that verify correct behavior when multiple roundTrip macros are stacked
/// on a single type. When peers are present:
/// - The first macro lexically generates a shared base `Fields` enum
/// - Each macro generates its own wrapper struct (e.g. `JSONFields`, `CommonFields`)
///   that holds a `base: Fields` value and conforms to the format-specific field protocol.
/// - serialize/deserialize use wrapper struct field references.
@Suite("Combined Codable Macros")
struct CombinedMacroTests {

    // MARK: - @JSONSerializable @JSONDeserializable @CommonSerializable @CommonDeserializable (JSON first)

    @Test func jsonRoundTripAndCommonRoundTrip() {
        AssertMacroExpansion(
            """
            @JSONSerializable @JSONDeserializable @CommonSerializable @CommonDeserializable
            struct Person {
                let name: String
                let age: Int
            }
            """,
            expandedSource: """
            struct Person {
                let name: String
                let age: Int
            }

            extension Person {
                enum Fields {
                    case name
                    case age
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .name:
                            "name"
                        case .age:
                            "age"
                        case .unknown:
                            fatalError()
                        }
                    }

                    @inline(__always)
                    static func field(for key: UTF8Span, comparator: some DeserializationFieldUTF8SpanComparator & ~Escapable) throws(DeserializationError) -> Fields {
                        switch comparator {
                        case "name":
                            .name
                        case "age":
                            .age
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension Person {
                struct JSONFields: JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
                    var base: Fields
                    init(_ base: Fields) {
                        self.base = base
                    }

                    @_transparent
                    var staticString: StaticString {
                        base.staticString
                    }

                    @inline(__always)
                    static func field(for key: UTF8Span) throws(DeserializationError) -> JSONFields {
                        .init(try Fields.field(for: key, comparator: UTF8SpanComparator(key)))
                    }
                }
            }

            extension Person: JSONSerializable {
                func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 2) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: JSONFields(.name), value: self.name)
                        try structSerializer.serialize(field: JSONFields(.age), value: self.age)
                    }
                }
            }

            extension Person: JSONDeserializable {
                static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Person {
                    var structDeserializer = try deserializer.beginStruct()
                    var name: String?
                    var age: Int?
                    while let _field = try structDeserializer.nextField(JSONFields.self) {
                        switch _field.base {
                        case .name:
                            name = try structDeserializer.nextValue().deserialize(String.self)
                        case .age:
                            age = try structDeserializer.nextValue().deserialize(Int.self)
                        case .unknown:
                            try structDeserializer.nextValue().skip()
                        }
                    }
                    try structDeserializer.finish()
                    guard let name else {
                        throw .dataCorrupted(message: "Missing required field 'name'")
                    }
                    guard let age else {
                        throw .dataCorrupted(message: "Missing required field 'age'")
                    }
                    return Person(name: name, age: age)
                }
            }

            extension Person {
                struct CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
                    var base: Fields
                    init(_ base: Fields) {
                        self.base = base
                    }

                    @_transparent
                    var staticString: StaticString {
                        base.staticString
                    }

                    @inline(__always)
                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
                        .init(try Fields.field(for: key, comparator: UTF8SpanComparator(key)))
                    }
                }
            }

            extension Person: CommonSerializable {
                func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 2) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: CommonFields(.name), value: self.name)
                        try structSerializer.serialize(field: CommonFields(.age), value: self.age)
                    }
                }
            }

            extension Person: CommonDeserializable {
                static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Person {
                    var structDeserializer = try deserializer.beginStruct()
                    var name: String?
                    var age: Int?
                    while let _field = try structDeserializer.nextField(CommonFields.self) {
                        switch _field.base {
                        case .name:
                            name = try structDeserializer.nextValue().deserialize(String.self)
                        case .age:
                            age = try structDeserializer.nextValue().deserialize(Int.self)
                        case .unknown:
                            try structDeserializer.nextValue().skip()
                        }
                    }
                    try structDeserializer.finish()
                    guard let name else {
                        throw .dataCorrupted(message: "Missing required field 'name'")
                    }
                    guard let age else {
                        throw .dataCorrupted(message: "Missing required field 'age'")
                    }
                    return Person(name: name, age: age)
                }
            }
            """,
            macros: combinedTestMacros
        )
    }

    // MARK: - @CommonSerializable @CommonDeserializable @JSONSerializable @JSONDeserializable (Common first — order independence)

    @Test func commonRoundTripAndJSONRoundTrip() {
        AssertMacroExpansion(
            """
            @CommonSerializable @CommonDeserializable @JSONSerializable @JSONDeserializable
            struct Person {
                let name: String
                let age: Int
            }
            """,
            expandedSource: """
            struct Person {
                let name: String
                let age: Int
            }

            extension Person {
                enum Fields {
                    case name
                    case age
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .name:
                            "name"
                        case .age:
                            "age"
                        case .unknown:
                            fatalError()
                        }
                    }

                    @inline(__always)
                    static func field(for key: UTF8Span, comparator: some DeserializationFieldUTF8SpanComparator & ~Escapable) throws(DeserializationError) -> Fields {
                        switch comparator {
                        case "name":
                            .name
                        case "age":
                            .age
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension Person {
                struct CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
                    var base: Fields
                    init(_ base: Fields) {
                        self.base = base
                    }

                    @_transparent
                    var staticString: StaticString {
                        base.staticString
                    }

                    @inline(__always)
                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
                        .init(try Fields.field(for: key, comparator: UTF8SpanComparator(key)))
                    }
                }
            }

            extension Person: CommonSerializable {
                func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 2) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: CommonFields(.name), value: self.name)
                        try structSerializer.serialize(field: CommonFields(.age), value: self.age)
                    }
                }
            }

            extension Person: CommonDeserializable {
                static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Person {
                    var structDeserializer = try deserializer.beginStruct()
                    var name: String?
                    var age: Int?
                    while let _field = try structDeserializer.nextField(CommonFields.self) {
                        switch _field.base {
                        case .name:
                            name = try structDeserializer.nextValue().deserialize(String.self)
                        case .age:
                            age = try structDeserializer.nextValue().deserialize(Int.self)
                        case .unknown:
                            try structDeserializer.nextValue().skip()
                        }
                    }
                    try structDeserializer.finish()
                    guard let name else {
                        throw .dataCorrupted(message: "Missing required field 'name'")
                    }
                    guard let age else {
                        throw .dataCorrupted(message: "Missing required field 'age'")
                    }
                    return Person(name: name, age: age)
                }
            }

            extension Person {
                struct JSONFields: JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
                    var base: Fields
                    init(_ base: Fields) {
                        self.base = base
                    }

                    @_transparent
                    var staticString: StaticString {
                        base.staticString
                    }

                    @inline(__always)
                    static func field(for key: UTF8Span) throws(DeserializationError) -> JSONFields {
                        .init(try Fields.field(for: key, comparator: UTF8SpanComparator(key)))
                    }
                }
            }

            extension Person: JSONSerializable {
                func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 2) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: JSONFields(.name), value: self.name)
                        try structSerializer.serialize(field: JSONFields(.age), value: self.age)
                    }
                }
            }

            extension Person: JSONDeserializable {
                static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Person {
                    var structDeserializer = try deserializer.beginStruct()
                    var name: String?
                    var age: Int?
                    while let _field = try structDeserializer.nextField(JSONFields.self) {
                        switch _field.base {
                        case .name:
                            name = try structDeserializer.nextValue().deserialize(String.self)
                        case .age:
                            age = try structDeserializer.nextValue().deserialize(Int.self)
                        case .unknown:
                            try structDeserializer.nextValue().skip()
                        }
                    }
                    try structDeserializer.finish()
                    guard let name else {
                        throw .dataCorrupted(message: "Missing required field 'name'")
                    }
                    guard let age else {
                        throw .dataCorrupted(message: "Missing required field 'age'")
                    }
                    return Person(name: name, age: age)
                }
            }
            """,
            macros: combinedTestMacros
        )
    }

    // MARK: - Mixed partial macros

    @Test func jsonSerializableAndCommonDeserializable() {
        AssertMacroExpansion(
            """
            @JSONSerializable @CommonDeserializable
            struct Item {
                let name: String
                let value: Int
            }
            """,
            expandedSource: """
            struct Item {
                let name: String
                let value: Int
            }

            extension Item {
                enum Fields {
                    case name
                    case value
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .name:
                            "name"
                        case .value:
                            "value"
                        case .unknown:
                            fatalError()
                        }
                    }

                    @inline(__always)
                    static func field(for key: UTF8Span, comparator: some DeserializationFieldUTF8SpanComparator & ~Escapable) throws(DeserializationError) -> Fields {
                        switch comparator {
                        case "name":
                            .name
                        case "value":
                            .value
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension Item {
                struct JSONFields: JSONOptimizedSerializationField {
                    var base: Fields
                    init(_ base: Fields) {
                        self.base = base
                    }

                    @_transparent
                    var staticString: StaticString {
                        base.staticString
                    }
                }
            }

            extension Item: JSONSerializable {
                func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 2) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: JSONFields(.name), value: self.name)
                        try structSerializer.serialize(field: JSONFields(.value), value: self.value)
                    }
                }
            }

            extension Item {
                struct CommonFields: StaticStringDeserializationField {
                    var base: Fields
                    init(_ base: Fields) {
                        self.base = base
                    }

                    @_transparent
                    var staticString: StaticString {
                        base.staticString
                    }

                    @inline(__always)
                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
                        .init(try Fields.field(for: key, comparator: UTF8SpanComparator(key)))
                    }
                }
            }

            extension Item: CommonDeserializable {
                static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Item {
                    var structDeserializer = try deserializer.beginStruct()
                    var name: String?
                    var value: Int?
                    while let _field = try structDeserializer.nextField(CommonFields.self) {
                        switch _field.base {
                        case .name:
                            name = try structDeserializer.nextValue().deserialize(String.self)
                        case .value:
                            value = try structDeserializer.nextValue().deserialize(Int.self)
                        case .unknown:
                            try structDeserializer.nextValue().skip()
                        }
                    }
                    try structDeserializer.finish()
                    guard let name else {
                        throw .dataCorrupted(message: "Missing required field 'name'")
                    }
                    guard let value else {
                        throw .dataCorrupted(message: "Missing required field 'value'")
                    }
                    return Item(name: name, value: value)
                }
            }
            """,
            macros: combinedTestMacros
        )
    }

    @Test func commonSerializableAndJSONDeserializable() {
        AssertMacroExpansion(
            """
            @CommonSerializable @JSONDeserializable
            struct Item {
                let name: String
                let value: Int
            }
            """,
            expandedSource: """
            struct Item {
                let name: String
                let value: Int
            }

            extension Item {
                enum Fields {
                    case name
                    case value
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .name:
                            "name"
                        case .value:
                            "value"
                        case .unknown:
                            fatalError()
                        }
                    }

                    @inline(__always)
                    static func field(for key: UTF8Span, comparator: some DeserializationFieldUTF8SpanComparator & ~Escapable) throws(DeserializationError) -> Fields {
                        switch comparator {
                        case "name":
                            .name
                        case "value":
                            .value
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension Item {
                struct CommonFields: StaticStringSerializationField {
                    var base: Fields
                    init(_ base: Fields) {
                        self.base = base
                    }

                    @_transparent
                    var staticString: StaticString {
                        base.staticString
                    }
                }
            }

            extension Item: CommonSerializable {
                func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 2) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: CommonFields(.name), value: self.name)
                        try structSerializer.serialize(field: CommonFields(.value), value: self.value)
                    }
                }
            }

            extension Item {
                struct JSONFields: JSONOptimizedDeserializationField {
                    var base: Fields
                    init(_ base: Fields) {
                        self.base = base
                    }

                    @_transparent
                    var staticString: StaticString {
                        base.staticString
                    }

                    @inline(__always)
                    static func field(for key: UTF8Span) throws(DeserializationError) -> JSONFields {
                        .init(try Fields.field(for: key, comparator: UTF8SpanComparator(key)))
                    }
                }
            }

            extension Item: JSONDeserializable {
                static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Item {
                    var structDeserializer = try deserializer.beginStruct()
                    var name: String?
                    var value: Int?
                    while let _field = try structDeserializer.nextField(JSONFields.self) {
                        switch _field.base {
                        case .name:
                            name = try structDeserializer.nextValue().deserialize(String.self)
                        case .value:
                            value = try structDeserializer.nextValue().deserialize(Int.self)
                        case .unknown:
                            try structDeserializer.nextValue().skip()
                        }
                    }
                    try structDeserializer.finish()
                    guard let name else {
                        throw .dataCorrupted(message: "Missing required field 'name'")
                    }
                    guard let value else {
                        throw .dataCorrupted(message: "Missing required field 'value'")
                    }
                    return Item(name: name, value: value)
                }
            }
            """,
            macros: combinedTestMacros
        )
    }

    // MARK: - Empty struct with both macros

    @Test func emptyStructWithBothMacros() {
        AssertMacroExpansion(
            """
            @JSONSerializable @JSONDeserializable @CommonSerializable @CommonDeserializable
            struct Empty {
            }
            """,
            expandedSource: """
            struct Empty {
            }

            extension Empty: JSONSerializable {
                func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 0) { _ throws(SerializationError) in
                    }
                }
            }

            extension Empty: JSONDeserializable {
                static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Empty {
                    let structDeserializer = try deserializer.beginStruct()
                    try structDeserializer.finish()
                    return Empty()
                }
            }

            extension Empty: CommonSerializable {
                func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 0) { _ throws(SerializationError) in
                    }
                }
            }

            extension Empty: CommonDeserializable {
                static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Empty {
                    let structDeserializer = try deserializer.beginStruct()
                    try structDeserializer.finish()
                    return Empty()
                }
            }
            """,
            macros: combinedTestMacros
        )
    }

    // MARK: - Custom CodingKey with both macros

    @Test func customSerializedNameWithBothMacros() {
        AssertMacroExpansion(
            """
            @JSONSerializable @JSONDeserializable @CommonSerializable @CommonDeserializable
            struct Post {
                @SerializedName("date_published") let publishDate: String
                let title: String
            }
            """,
            expandedSource: """
            struct Post {
                let publishDate: String
                let title: String
            }

            extension Post {
                enum Fields {
                    case publishDate
                    case title
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .publishDate:
                            "date_published"
                        case .title:
                            "title"
                        case .unknown:
                            fatalError()
                        }
                    }

                    @inline(__always)
                    static func field(for key: UTF8Span, comparator: some DeserializationFieldUTF8SpanComparator & ~Escapable) throws(DeserializationError) -> Fields {
                        switch comparator {
                        case "date_published":
                            .publishDate
                        case "title":
                            .title
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension Post {
                struct JSONFields: JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
                    var base: Fields
                    init(_ base: Fields) {
                        self.base = base
                    }

                    @_transparent
                    var staticString: StaticString {
                        base.staticString
                    }

                    @inline(__always)
                    static func field(for key: UTF8Span) throws(DeserializationError) -> JSONFields {
                        .init(try Fields.field(for: key, comparator: UTF8SpanComparator(key)))
                    }
                }
            }

            extension Post: JSONSerializable {
                func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 2) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: JSONFields(.publishDate), value: self.publishDate)
                        try structSerializer.serialize(field: JSONFields(.title), value: self.title)
                    }
                }
            }

            extension Post: JSONDeserializable {
                static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Post {
                    var structDeserializer = try deserializer.beginStruct()
                    var publishDate: String?
                    var title: String?
                    while let _field = try structDeserializer.nextField(JSONFields.self) {
                        switch _field.base {
                        case .publishDate:
                            publishDate = try structDeserializer.nextValue().deserialize(String.self)
                        case .title:
                            title = try structDeserializer.nextValue().deserialize(String.self)
                        case .unknown:
                            try structDeserializer.nextValue().skip()
                        }
                    }
                    try structDeserializer.finish()
                    guard let publishDate else {
                        throw .dataCorrupted(message: "Missing required field 'date_published'")
                    }
                    guard let title else {
                        throw .dataCorrupted(message: "Missing required field 'title'")
                    }
                    return Post(publishDate: publishDate, title: title)
                }
            }

            extension Post {
                struct CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
                    var base: Fields
                    init(_ base: Fields) {
                        self.base = base
                    }

                    @_transparent
                    var staticString: StaticString {
                        base.staticString
                    }

                    @inline(__always)
                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
                        .init(try Fields.field(for: key, comparator: UTF8SpanComparator(key)))
                    }
                }
            }

            extension Post: CommonSerializable {
                func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 2) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: CommonFields(.publishDate), value: self.publishDate)
                        try structSerializer.serialize(field: CommonFields(.title), value: self.title)
                    }
                }
            }

            extension Post: CommonDeserializable {
                static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Post {
                    var structDeserializer = try deserializer.beginStruct()
                    var publishDate: String?
                    var title: String?
                    while let _field = try structDeserializer.nextField(CommonFields.self) {
                        switch _field.base {
                        case .publishDate:
                            publishDate = try structDeserializer.nextValue().deserialize(String.self)
                        case .title:
                            title = try structDeserializer.nextValue().deserialize(String.self)
                        case .unknown:
                            try structDeserializer.nextValue().skip()
                        }
                    }
                    try structDeserializer.finish()
                    guard let publishDate else {
                        throw .dataCorrupted(message: "Missing required field 'date_published'")
                    }
                    guard let title else {
                        throw .dataCorrupted(message: "Missing required field 'title'")
                    }
                    return Post(publishDate: publishDate, title: title)
                }
            }
            """,
            macros: combinedTestMacros
        )
    }

    // MARK: - Enum with both macros

    @Test func enumWithBothMacros() {
        AssertMacroExpansion(
            """
            @JSONSerializable @JSONDeserializable @CommonSerializable @CommonDeserializable
            enum Direction {
                case north
                case south
            }
            """,
            expandedSource: """
            enum Direction {
                case north
                case south
            }

            extension Direction {
                enum Fields {
                    case north
                    case south

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .north:
                            "north"
                        case .south:
                            "south"
                        }
                    }

                    @inline(__always)
                    static func field(for key: UTF8Span, comparator: some DeserializationFieldUTF8SpanComparator & ~Escapable) throws(DeserializationError) -> Fields {
                        switch comparator {
                        case "north":
                            .north
                        case "south":
                            .south
                        default:
                            throw .unknownKey(key)
                        }
                    }
                }
            }

            extension Direction {
                struct JSONFields: JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
                    var base: Fields
                    init(_ base: Fields) {
                        self.base = base
                    }

                    @_transparent
                    var staticString: StaticString {
                        base.staticString
                    }

                    @inline(__always)
                    static func field(for key: UTF8Span) throws(DeserializationError) -> JSONFields {
                        .init(try Fields.field(for: key, comparator: UTF8SpanComparator(key)))
                    }
                }
            }

            extension Direction: JSONSerializable {
                func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                    @_transparent
                    func __macro_local_13serializeEnumfMu_<_EnumType: RawRepresentable>(_ value: borrowing _EnumType, to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) where _EnumType.RawValue: JSONSerializable {
                        try serializer.serialize(value.rawValue)
                    }
                    @_transparent
                    func __macro_local_13serializeEnumfMu_<_EnumType: ~Copyable>(_ value: borrowing _EnumType, to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                        switch self {
                        case .north:
                            try serializer.serializeEnumCase(JSONFields(.north))
                        case .south:
                            try serializer.serializeEnumCase(JSONFields(.south))
                        }
                    }
                    try __macro_local_13serializeEnumfMu_(self, to: serializer)
                }
            }

            extension Direction: JSONDeserializable {
                static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Direction {
                    @_transparent
                    func __macro_local_15deserializeEnumfMu_<_EnumType: RawRepresentable>(_ type: _EnumType.Type, from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> _EnumType where _EnumType.RawValue: JSONDeserializable {
                        let rawValue = try deserializer.deserialize(_EnumType.RawValue.self)
                        guard let result = _EnumType(rawValue: rawValue) else {
                            throw .dataCorrupted(message: "Invalid raw value \\(rawValue) for type \\(_EnumType.self)")
                        }
                        return result
                    }
                    @_transparent
                    func __macro_local_15deserializeEnumfMu_<_EnumType: ~Copyable>(_ type: _EnumType.Type, from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Direction {
                        var enumCase = try deserializer.beginEnumCase(JSONFields.self)
                        let result: Direction
                        switch enumCase.field.base {
                        case .north:
                            try enumCase.associatedValues().finish()
                            result = .north
                        case .south:
                            try enumCase.associatedValues().finish()
                            result = .south
                        }
                        try enumCase.finish()
                        return result
                    }
                    return try __macro_local_15deserializeEnumfMu_(Direction.self, from: deserializer)
                }
            }

            extension Direction {
                struct CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
                    var base: Fields
                    init(_ base: Fields) {
                        self.base = base
                    }

                    @_transparent
                    var staticString: StaticString {
                        base.staticString
                    }

                    @inline(__always)
                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
                        .init(try Fields.field(for: key, comparator: UTF8SpanComparator(key)))
                    }
                }
            }

            extension Direction: CommonSerializable {
                func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    @_transparent
                    func __macro_local_13serializeEnumfMu0_<_EnumType: RawRepresentable>(_ value: borrowing _EnumType, to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) where _EnumType.RawValue: CommonSerializable {
                        try serializer.serialize(value.rawValue)
                    }
                    @_transparent
                    func __macro_local_13serializeEnumfMu0_<_EnumType: ~Copyable>(_ value: borrowing _EnumType, to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                        switch self {
                        case .north:
                            try serializer.serializeEnumCase(CommonFields(.north))
                        case .south:
                            try serializer.serializeEnumCase(CommonFields(.south))
                        }
                    }
                    try __macro_local_13serializeEnumfMu0_(self, to: serializer)
                }
            }

            extension Direction: CommonDeserializable {
                static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Direction {
                    @_transparent
                    func __macro_local_15deserializeEnumfMu0_<_EnumType: RawRepresentable>(_ type: _EnumType.Type, from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> _EnumType where _EnumType.RawValue: CommonDeserializable {
                        let rawValue = try deserializer.deserialize(_EnumType.RawValue.self)
                        guard let result = _EnumType(rawValue: rawValue) else {
                            throw .dataCorrupted(message: "Invalid raw value \\(rawValue) for type \\(_EnumType.self)")
                        }
                        return result
                    }
                    @_transparent
                    func __macro_local_15deserializeEnumfMu0_<_EnumType: ~Copyable>(_ type: _EnumType.Type, from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Direction {
                        var enumCase = try deserializer.beginEnumCase(CommonFields.self)
                        let result: Direction
                        switch enumCase.field.base {
                        case .north:
                            try enumCase.associatedValues().finish()
                            result = .north
                        case .south:
                            try enumCase.associatedValues().finish()
                            result = .south
                        }
                        try enumCase.finish()
                        return result
                    }
                    return try __macro_local_15deserializeEnumfMu0_(Direction.self, from: deserializer)
                }
            }
            """,
            macros: combinedTestMacros
        )
    }

    // MARK: - Enum with associated values and both macros

    @Test func enumWithAssociatedValuesAndBothMacros() {
        AssertMacroExpansion(
            """
            @JSONSerializable @JSONDeserializable @CommonSerializable @CommonDeserializable
            enum Shape {
                case circle(radius: Double)
                case point
            }
            """,
            expandedSource: """
            enum Shape {
                case circle(radius: Double)
                case point
            }

            extension Shape {
                enum Fields {
                    case circle
                    case point

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .circle:
                            "circle"
                        case .point:
                            "point"
                        }
                    }

                    @inline(__always)
                    static func field(for key: UTF8Span, comparator: some DeserializationFieldUTF8SpanComparator & ~Escapable) throws(DeserializationError) -> Fields {
                        switch comparator {
                        case "circle":
                            .circle
                        case "point":
                            .point
                        default:
                            throw .unknownKey(key)
                        }
                    }

                    enum CircleFields {
                        case radius

                        @_transparent
                        var staticString: StaticString {
                            switch self {
                            case .radius:
                                "radius"
                            }
                        }

                        @inline(__always)
                        static func field(for key: UTF8Span, comparator: some DeserializationFieldUTF8SpanComparator & ~Escapable) throws(DeserializationError) -> CircleFields {
                            switch comparator {
                            case "radius":
                                .radius
                            default:
                                throw .unknownKey(key)
                            }
                        }
                    }
                }
            }

            extension Shape {
                struct JSONFields: JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
                    var base: Fields
                    init(_ base: Fields) {
                        self.base = base
                    }

                    @_transparent
                    var staticString: StaticString {
                        base.staticString
                    }

                    @inline(__always)
                    static func field(for key: UTF8Span) throws(DeserializationError) -> JSONFields {
                        .init(try Fields.field(for: key, comparator: UTF8SpanComparator(key)))
                    }

                    struct CircleFields: JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
                        var base: Fields.CircleFields
                        init(_ base: Fields.CircleFields) {
                            self.base = base
                        }

                        @_transparent
                        var staticString: StaticString {
                            base.staticString
                        }

                        @inline(__always)
                        static func field(for key: UTF8Span) throws(DeserializationError) -> CircleFields {
                            .init(try Fields.CircleFields.field(for: key, comparator: UTF8SpanComparator(key)))
                        }

                        static func deserialize(from deserializer: consuming some JSONDictionaryDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Shape {
                            var radius: Double?
                            while let _field = try deserializer.nextField(CircleFields.self) {
                                switch _field.base {
                                case .radius:
                                    radius = try deserializer.nextValue().deserialize(Double.self)
                                }
                            }
                            try deserializer.finish()
                            guard let radius else {
                                throw .dataCorrupted(message: "Missing required fields")
                            }
                            return .circle(radius: radius)
                        }
                    }
                }
            }

            extension Shape: JSONSerializable {
                func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                    @_transparent
                    func __macro_local_13serializeEnumfMu_<_EnumType: RawRepresentable>(_ value: borrowing _EnumType, to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) where _EnumType.RawValue: JSONSerializable {
                        try serializer.serialize(value.rawValue)
                    }
                    @_transparent
                    func __macro_local_13serializeEnumfMu_<_EnumType: ~Copyable>(_ value: borrowing _EnumType, to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                        switch self {
                        case .circle(let radius):
                            var valueSerializer = try serializer.beginEnumCase(JSONFields(.circle), associatedValueCount: 1)
                            try valueSerializer.serialize(field: JSONFields.CircleFields(.radius), value: radius)
                            try valueSerializer.finish()
                        case .point:
                            try serializer.serializeEnumCase(JSONFields(.point))
                        }
                    }
                    try __macro_local_13serializeEnumfMu_(self, to: serializer)
                }
            }

            extension Shape: JSONDeserializable {
                static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Shape {
                    @_transparent
                    func __macro_local_15deserializeEnumfMu_<_EnumType: RawRepresentable>(_ type: _EnumType.Type, from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> _EnumType where _EnumType.RawValue: JSONDeserializable {
                        let rawValue = try deserializer.deserialize(_EnumType.RawValue.self)
                        guard let result = _EnumType(rawValue: rawValue) else {
                            throw .dataCorrupted(message: "Invalid raw value \\(rawValue) for type \\(_EnumType.self)")
                        }
                        return result
                    }
                    @_transparent
                    func __macro_local_15deserializeEnumfMu_<_EnumType: ~Copyable>(_ type: _EnumType.Type, from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Shape {
                        var enumCase = try deserializer.beginEnumCase(JSONFields.self)
                        let result: Shape
                        switch enumCase.field.base {
                        case .circle:
                            result = try JSONFields.CircleFields.deserialize(from: enumCase.associatedValues())
                        case .point:
                            try enumCase.associatedValues().finish()
                            result = .point
                        }
                        try enumCase.finish()
                        return result
                    }
                    return try __macro_local_15deserializeEnumfMu_(Shape.self, from: deserializer)
                }
            }

            extension Shape {
                struct CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
                    var base: Fields
                    init(_ base: Fields) {
                        self.base = base
                    }

                    @_transparent
                    var staticString: StaticString {
                        base.staticString
                    }

                    @inline(__always)
                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
                        .init(try Fields.field(for: key, comparator: UTF8SpanComparator(key)))
                    }

                    struct CircleFields: StaticStringSerializationField, StaticStringDeserializationField {
                        var base: Fields.CircleFields
                        init(_ base: Fields.CircleFields) {
                            self.base = base
                        }

                        @_transparent
                        var staticString: StaticString {
                            base.staticString
                        }

                        @inline(__always)
                        static func field(for key: UTF8Span) throws(DeserializationError) -> CircleFields {
                            .init(try Fields.CircleFields.field(for: key, comparator: UTF8SpanComparator(key)))
                        }

                        static func deserialize(from deserializer: consuming some CommonStructDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Shape {
                            var radius: Double?
                            while let _field = try deserializer.nextField(CircleFields.self) {
                                switch _field.base {
                                case .radius:
                                    radius = try deserializer.nextValue().deserialize(Double.self)
                                }
                            }
                            try deserializer.finish()
                            guard let radius else {
                                throw .dataCorrupted(message: "Missing required fields")
                            }
                            return .circle(radius: radius)
                        }
                    }
                }
            }

            extension Shape: CommonSerializable {
                func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    @_transparent
                    func __macro_local_13serializeEnumfMu0_<_EnumType: RawRepresentable>(_ value: borrowing _EnumType, to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) where _EnumType.RawValue: CommonSerializable {
                        try serializer.serialize(value.rawValue)
                    }
                    @_transparent
                    func __macro_local_13serializeEnumfMu0_<_EnumType: ~Copyable>(_ value: borrowing _EnumType, to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                        switch self {
                        case .circle(let radius):
                            var valueSerializer = try serializer.beginEnumCase(CommonFields(.circle), associatedValueCount: 1)
                            try valueSerializer.serialize(field: CommonFields.CircleFields(.radius), value: radius)
                            try valueSerializer.finish()
                        case .point:
                            try serializer.serializeEnumCase(CommonFields(.point))
                        }
                    }
                    try __macro_local_13serializeEnumfMu0_(self, to: serializer)
                }
            }

            extension Shape: CommonDeserializable {
                static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Shape {
                    @_transparent
                    func __macro_local_15deserializeEnumfMu0_<_EnumType: RawRepresentable>(_ type: _EnumType.Type, from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> _EnumType where _EnumType.RawValue: CommonDeserializable {
                        let rawValue = try deserializer.deserialize(_EnumType.RawValue.self)
                        guard let result = _EnumType(rawValue: rawValue) else {
                            throw .dataCorrupted(message: "Invalid raw value \\(rawValue) for type \\(_EnumType.self)")
                        }
                        return result
                    }
                    @_transparent
                    func __macro_local_15deserializeEnumfMu0_<_EnumType: ~Copyable>(_ type: _EnumType.Type, from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Shape {
                        var enumCase = try deserializer.beginEnumCase(CommonFields.self)
                        let result: Shape
                        switch enumCase.field.base {
                        case .circle:
                            result = try CommonFields.CircleFields.deserialize(from: enumCase.associatedValues())
                        case .point:
                            try enumCase.associatedValues().finish()
                            result = .point
                        }
                        try enumCase.finish()
                        return result
                    }
                    return try __macro_local_15deserializeEnumfMu0_(Shape.self, from: deserializer)
                }
            }
            """,
            macros: combinedTestMacros
        )
    }

    // MARK: - @SerializeBy with both macros

    @Test func roundTripByWithBothMacros() {
        AssertMacroExpansion(
            """
            @JSONSerializable @JSONDeserializable @CommonSerializable @CommonDeserializable
            struct Event {
                @SerializeBy(.dateFormat(.iso8601))
                let timestamp: Date
                let name: String
            }
            """,
            expandedSource: """
            struct Event {
                let timestamp: Date
                let name: String
            }

            extension Event {
                enum Fields {
                    case timestamp
                    case name
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .timestamp:
                            "timestamp"
                        case .name:
                            "name"
                        case .unknown:
                            fatalError()
                        }
                    }

                    @inline(__always)
                    static func field(for key: UTF8Span, comparator: some DeserializationFieldUTF8SpanComparator & ~Escapable) throws(DeserializationError) -> Fields {
                        switch comparator {
                        case "timestamp":
                            .timestamp
                        case "name":
                            .name
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension Event {
                struct JSONFields: JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
                    var base: Fields
                    init(_ base: Fields) {
                        self.base = base
                    }

                    @_transparent
                    var staticString: StaticString {
                        base.staticString
                    }

                    @inline(__always)
                    static func field(for key: UTF8Span) throws(DeserializationError) -> JSONFields {
                        .init(try Fields.field(for: key, comparator: UTF8SpanComparator(key)))
                    }
                }
            }

            extension Event: JSONSerializable {
                func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 2) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: JSONFields(.timestamp)) { valueSerializer throws(SerializationError) in
                            try valueSerializer.serialize(self.timestamp, using: .dateFormat(.iso8601))
                        }
                        try structSerializer.serialize(field: JSONFields(.name), value: self.name)
                    }
                }
            }

            extension Event: JSONDeserializable {
                static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Event {
                    var structDeserializer = try deserializer.beginStruct()
                    var timestamp: Date?
                    var name: String?
                    while let _field = try structDeserializer.nextField(JSONFields.self) {
                        switch _field.base {
                        case .timestamp:
                            timestamp = try structDeserializer.nextValue().deserialize(using: .dateFormat(.iso8601))
                        case .name:
                            name = try structDeserializer.nextValue().deserialize(String.self)
                        case .unknown:
                            try structDeserializer.nextValue().skip()
                        }
                    }
                    try structDeserializer.finish()
                    guard let timestamp else {
                        throw .dataCorrupted(message: "Missing required field 'timestamp'")
                    }
                    guard let name else {
                        throw .dataCorrupted(message: "Missing required field 'name'")
                    }
                    return Event(timestamp: timestamp, name: name)
                }
            }

            extension Event {
                struct CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
                    var base: Fields
                    init(_ base: Fields) {
                        self.base = base
                    }

                    @_transparent
                    var staticString: StaticString {
                        base.staticString
                    }

                    @inline(__always)
                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
                        .init(try Fields.field(for: key, comparator: UTF8SpanComparator(key)))
                    }
                }
            }

            extension Event: CommonSerializable {
                func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 2) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: CommonFields(.timestamp)) { valueSerializer throws(SerializationError) in
                            try valueSerializer.serialize(self.timestamp, using: .dateFormat(.iso8601))
                        }
                        try structSerializer.serialize(field: CommonFields(.name), value: self.name)
                    }
                }
            }

            extension Event: CommonDeserializable {
                static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Event {
                    var structDeserializer = try deserializer.beginStruct()
                    var timestamp: Date?
                    var name: String?
                    while let _field = try structDeserializer.nextField(CommonFields.self) {
                        switch _field.base {
                        case .timestamp:
                            timestamp = try structDeserializer.nextValue().deserialize(using: .dateFormat(.iso8601))
                        case .name:
                            name = try structDeserializer.nextValue().deserialize(String.self)
                        case .unknown:
                            try structDeserializer.nextValue().skip()
                        }
                    }
                    try structDeserializer.finish()
                    guard let timestamp else {
                        throw .dataCorrupted(message: "Missing required field 'timestamp'")
                    }
                    guard let name else {
                        throw .dataCorrupted(message: "Missing required field 'name'")
                    }
                    return Event(timestamp: timestamp, name: name)
                }
            }
            """,
            macros: combinedTestMacros
        )
    }

    @Test func roundTripByComplexWithBothMacros() {
        AssertMacroExpansion(
            """
            @JSONSerializable @JSONDeserializable @CommonSerializable @CommonDeserializable
            struct Schedule {
                @SerializeBy([.losslessStringConversion : [.dateFormat(.iso8601)]])
                let events: [(Int, [Date])]
            }
            """,
            expandedSource: """
            struct Schedule {
                let events: [(Int, [Date])]
            }

            extension Schedule {
                enum Fields {
                    case events
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .events:
                            "events"
                        case .unknown:
                            fatalError()
                        }
                    }

                    @inline(__always)
                    static func field(for key: UTF8Span, comparator: some DeserializationFieldUTF8SpanComparator & ~Escapable) throws(DeserializationError) -> Fields {
                        switch comparator {
                        case "events":
                            .events
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension Schedule {
                struct JSONFields: JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
                    var base: Fields
                    init(_ base: Fields) {
                        self.base = base
                    }

                    @_transparent
                    var staticString: StaticString {
                        base.staticString
                    }

                    @inline(__always)
                    static func field(for key: UTF8Span) throws(DeserializationError) -> JSONFields {
                        .init(try Fields.field(for: key, comparator: UTF8SpanComparator(key)))
                    }
                }
            }

            extension Schedule: JSONSerializable {
                func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 1) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: JSONFields(.events)) { valueSerializer throws(SerializationError) in
                            try valueSerializer.serialize(self.events, using: .dictionary(key: .losslessStringConversion(), value: .array(.dateFormat(.iso8601))))
                        }
                    }
                }
            }

            extension Schedule: JSONDeserializable {
                static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Schedule {
                    var structDeserializer = try deserializer.beginStruct()
                    var events: [(Int, [Date])]?
                    while let _field = try structDeserializer.nextField(JSONFields.self) {
                        switch _field.base {
                        case .events:
                            events = try structDeserializer.nextValue().deserialize(using: .dictionary(key: .losslessStringConversion(), value: .array(.dateFormat(.iso8601))))
                        case .unknown:
                            try structDeserializer.nextValue().skip()
                        }
                    }
                    try structDeserializer.finish()
                    guard let events else {
                        throw .dataCorrupted(message: "Missing required field 'events'")
                    }
                    return Schedule(events: events)
                }
            }

            extension Schedule {
                struct CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
                    var base: Fields
                    init(_ base: Fields) {
                        self.base = base
                    }

                    @_transparent
                    var staticString: StaticString {
                        base.staticString
                    }

                    @inline(__always)
                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
                        .init(try Fields.field(for: key, comparator: UTF8SpanComparator(key)))
                    }
                }
            }

            extension Schedule: CommonSerializable {
                func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 1) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: CommonFields(.events)) { valueSerializer throws(SerializationError) in
                            try valueSerializer.serialize(self.events, using: .dictionary(key: .losslessStringConversion(), value: .array(.dateFormat(.iso8601))))
                        }
                    }
                }
            }

            extension Schedule: CommonDeserializable {
                static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Schedule {
                    var structDeserializer = try deserializer.beginStruct()
                    var events: [(Int, [Date])]?
                    while let _field = try structDeserializer.nextField(CommonFields.self) {
                        switch _field.base {
                        case .events:
                            events = try structDeserializer.nextValue().deserialize(using: .dictionary(key: .losslessStringConversion(), value: .array(.dateFormat(.iso8601))))
                        case .unknown:
                            try structDeserializer.nextValue().skip()
                        }
                    }
                    try structDeserializer.finish()
                    guard let events else {
                        throw .dataCorrupted(message: "Missing required field 'events'")
                    }
                    return Schedule(events: events)
                }
            }
            """,
            macros: combinedTestMacros
        )
    }

    // MARK: - Same-format split macros (@JSONSerializable @JSONDeserializable)

    @Test func jsonSerializableAndJsonDeserializable() {
        AssertMacroExpansion(
            """
            @JSONSerializable @JSONDeserializable
            struct Person {
                let name: String
                let age: Int
            }
            """,
            expandedSource: """
            struct Person {
                let name: String
                let age: Int
            }

            extension Person {
                enum JSONFields: JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
                    case name
                    case age
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .name:
                            "name"
                        case .age:
                            "age"
                        case .unknown:
                            fatalError()
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> JSONFields {
                        switch UTF8SpanComparator(key) {
                        case "name":
                            .name
                        case "age":
                            .age
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension Person: JSONSerializable {
                func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 2) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: JSONFields.name, value: self.name)
                        try structSerializer.serialize(field: JSONFields.age, value: self.age)
                    }
                }
            }

            extension Person: JSONDeserializable {
                static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Person {
                    var structDeserializer = try deserializer.beginStruct()
                    var name: String?
                    var age: Int?
                    while let _field = try structDeserializer.nextField(JSONFields.self) {
                        switch _field {
                        case .name:
                            name = try structDeserializer.nextValue().deserialize(String.self)
                        case .age:
                            age = try structDeserializer.nextValue().deserialize(Int.self)
                        case .unknown:
                            try structDeserializer.nextValue().skip()
                        }
                    }
                    try structDeserializer.finish()
                    guard let name else {
                        throw .dataCorrupted(message: "Missing required field 'name'")
                    }
                    guard let age else {
                        throw .dataCorrupted(message: "Missing required field 'age'")
                    }
                    return Person(name: name, age: age)
                }
            }
            """,
            macros: combinedTestMacros
        )
    }

    @Test func commonSerializableAndCommonDeserializable() {
        AssertMacroExpansion(
            """
            @CommonSerializable @CommonDeserializable
            struct Person {
                let name: String
                let age: Int
            }
            """,
            expandedSource: """
            struct Person {
                let name: String
                let age: Int
            }

            extension Person {
                enum CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
                    case name
                    case age
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .name:
                            "name"
                        case .age:
                            "age"
                        case .unknown:
                            fatalError()
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
                        switch UTF8SpanComparator(key) {
                        case "name":
                            .name
                        case "age":
                            .age
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension Person: CommonSerializable {
                func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 2) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: CommonFields.name, value: self.name)
                        try structSerializer.serialize(field: CommonFields.age, value: self.age)
                    }
                }
            }

            extension Person: CommonDeserializable {
                static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Person {
                    var structDeserializer = try deserializer.beginStruct()
                    var name: String?
                    var age: Int?
                    while let _field = try structDeserializer.nextField(CommonFields.self) {
                        switch _field {
                        case .name:
                            name = try structDeserializer.nextValue().deserialize(String.self)
                        case .age:
                            age = try structDeserializer.nextValue().deserialize(Int.self)
                        case .unknown:
                            try structDeserializer.nextValue().skip()
                        }
                    }
                    try structDeserializer.finish()
                    guard let name else {
                        throw .dataCorrupted(message: "Missing required field 'name'")
                    }
                    guard let age else {
                        throw .dataCorrupted(message: "Missing required field 'age'")
                    }
                    return Person(name: name, age: age)
                }
            }
            """,
            macros: combinedTestMacros
        )
    }
}

private let combinedTestMacros: [String: Macro.Type] = [
    "JSONSerializable": JSONSerializableMacro.self,
    "JSONDeserializable": JSONDeserializableMacro.self,
    "CommonSerializable": CommonSerializableMacro.self,
    "CommonDeserializable": CommonDeserializableMacro.self,
    "SerializedName": SerializedNameMacro.self,
    "DeserializationDefault": DeserializationDefaultMacro.self,
    "SerializeBy": SerializeByMacro.self,
    "DeserializeBy": DeserializeByMacro.self,
    "DeserializationAlias": DeserializationAliasMacro.self,
]
