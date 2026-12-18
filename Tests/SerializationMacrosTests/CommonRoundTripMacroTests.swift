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

@Suite("@CommonSerializable @CommonDeserializable Macro")
struct CommonRoundTripMacroTests {

    @Test func basicStruct() {
        AssertMacroExpansion(
            """
            @CommonSerializable
            @CommonDeserializable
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
            macros: roundTripTestMacros
        )
    }

    @Test func optionalProperty() {
        AssertMacroExpansion(
            """
            @CommonSerializable
            @CommonDeserializable
            struct Item {
                let name: String
                let rating: Double?
            }
            """,
            expandedSource: """
            struct Item {
                let name: String
                let rating: Double?
            }
            
            extension Item {
                enum CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
                    case name
                    case rating
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .name:
                            "name"
                        case .rating:
                            "rating"
                        case .unknown:
                            fatalError()
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
                        switch UTF8SpanComparator(key) {
                        case "name":
                            .name
                        case "rating":
                            .rating
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension Item: CommonSerializable {
                func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 2) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: CommonFields.name, value: self.name)
                        try structSerializer.serialize(field: CommonFields.rating, value: self.rating)
                    }
                }
            }

            extension Item: CommonDeserializable {
                static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Item {
                    var structDeserializer = try deserializer.beginStruct()
                    var name: String?
                    var rating: Double?
                    while let _field = try structDeserializer.nextField(CommonFields.self) {
                        switch _field {
                        case .name:
                            name = try structDeserializer.nextValue().deserialize(String.self)
                        case .rating:
                            rating = try structDeserializer.nextValue().deserialize(Double?.self)
                        case .unknown:
                            try structDeserializer.nextValue().skip()
                        }
                    }
                    try structDeserializer.finish()
                    guard let name else {
                        throw .dataCorrupted(message: "Missing required field 'name'")
                    }
                    return Item(name: name, rating: rating)
                }
            }
            """,
            macros: roundTripTestMacros
        )
    }

    @Test func customSerializedName() {
        AssertMacroExpansion(
            """
            @CommonSerializable
            @CommonDeserializable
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
                enum CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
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

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
                        switch UTF8SpanComparator(key) {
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

            extension Post: CommonSerializable {
                func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 2) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: CommonFields.publishDate, value: self.publishDate)
                        try structSerializer.serialize(field: CommonFields.title, value: self.title)
                    }
                }
            }

            extension Post: CommonDeserializable {
                static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Post {
                    var structDeserializer = try deserializer.beginStruct()
                    var publishDate: String?
                    var title: String?
                    while let _field = try structDeserializer.nextField(CommonFields.self) {
                        switch _field {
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
            macros: roundTripTestMacros
        )
    }

    @Test func emptyStruct() {
        AssertMacroExpansion(
            """
            @CommonSerializable
            @CommonDeserializable
            struct Empty {
            }
            """,
            expandedSource: """
            struct Empty {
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
            macros: roundTripTestMacros
        )
    }

    @Test func defaultValue() {
        AssertMacroExpansion(
            """
            @CommonSerializable
            @CommonDeserializable
            struct Config {
                let name: String
                @DeserializationDefault("en") let locale: String
            }
            """,
            expandedSource: """
            struct Config {
                let name: String
                let locale: String
            }
            
            extension Config {
                enum CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
                    case name
                    case locale
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .name:
                            "name"
                        case .locale:
                            "locale"
                        case .unknown:
                            fatalError()
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
                        switch UTF8SpanComparator(key) {
                        case "name":
                            .name
                        case "locale":
                            .locale
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension Config: CommonSerializable {
                func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 2) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: CommonFields.name, value: self.name)
                        try structSerializer.serialize(field: CommonFields.locale, value: self.locale)
                    }
                }
            }

            extension Config: CommonDeserializable {
                static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Config {
                    var structDeserializer = try deserializer.beginStruct()
                    var name: String?
                    var locale: String?
                    while let _field = try structDeserializer.nextField(CommonFields.self) {
                        switch _field {
                        case .name:
                            name = try structDeserializer.nextValue().deserialize(String.self)
                        case .locale:
                            locale = try structDeserializer.nextValue().deserialize(String.self)
                        case .unknown:
                            try structDeserializer.nextValue().skip()
                        }
                    }
                    try structDeserializer.finish()
                    guard let name else {
                        throw .dataCorrupted(message: "Missing required field 'name'")
                    }
                    return Config(name: name, locale: locale ?? "en")
                }
            }
            """,
            macros: roundTripTestMacros
        )
    }
    
    @Test func varDefaultValue() {
        AssertMacroExpansion(
            """
            @CommonSerializable
            @CommonDeserializable
            struct Config {
                let name: String
                var locale: String = "en"
            }
            """,
            expandedSource: """
            struct Config {
                let name: String
                var locale: String = "en"
            }

            extension Config {
                enum CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
                    case name
                    case locale
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .name:
                            "name"
                        case .locale:
                            "locale"
                        case .unknown:
                            fatalError()
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
                        switch UTF8SpanComparator(key) {
                        case "name":
                            .name
                        case "locale":
                            .locale
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension Config: CommonSerializable {
                func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 2) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: CommonFields.name, value: self.name)
                        try structSerializer.serialize(field: CommonFields.locale, value: self.locale)
                    }
                }
            }

            extension Config: CommonDeserializable {
                static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Config {
                    var structDeserializer = try deserializer.beginStruct()
                    var name: String?
                    var locale: String?
                    while let _field = try structDeserializer.nextField(CommonFields.self) {
                        switch _field {
                        case .name:
                            name = try structDeserializer.nextValue().deserialize(String.self)
                        case .locale:
                            locale = try structDeserializer.nextValue().deserialize(String.self)
                        case .unknown:
                            try structDeserializer.nextValue().skip()
                        }
                    }
                    try structDeserializer.finish()
                    guard let name else {
                        throw .dataCorrupted(message: "Missing required field 'name'")
                    }
                    return Config(name: name, locale: locale ?? "en")
                }
            }
            """,
            macros: roundTripTestMacros
        )
    }
    
    @Test func varWithoutTypeAnnotationProducesDiagnostic() {
        AssertMacroExpansion(
            """
            @CommonSerializable
            @CommonDeserializable
            struct Config {
                let name: String
                var locale = "en"
            }
            """,
            expandedSource: """
            struct Config {
                let name: String
                var locale = "en"
            }
            """,
            diagnostics: [
                DiagnosticSpec(message: "@CommonSerializable requires all stored properties to have explicit type annotations", line: 5, column: 9),
                DiagnosticSpec(message: "@CommonDeserializable requires all stored properties to have explicit type annotations", line: 5, column: 9)
            ],
            macros: roundTripTestMacros
        )
    }
    
    @Test func aliasFullRoundtrip() {
        AssertMacroExpansion(
            """
            @CommonSerializable
            @CommonDeserializable
            struct User {
                @DeserializationAlias("user_name") let userName: String
            }
            """,
            expandedSource: """
            struct User {
                let userName: String
            }
            
            extension User {
                enum CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
                    case userName
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .userName:
                            "userName"
                        case .unknown:
                            fatalError()
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
                        switch UTF8SpanComparator(key) {
                        case "userName":
                            .userName
                        case "user_name":
                            .userName
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension User: CommonSerializable {
                func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 1) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: CommonFields.userName, value: self.userName)
                    }
                }
            }

            extension User: CommonDeserializable {
                static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> User {
                    var structDeserializer = try deserializer.beginStruct()
                    var userName: String?
                    while let _field = try structDeserializer.nextField(CommonFields.self) {
                        switch _field {
                        case .userName:
                            userName = try structDeserializer.nextValue().deserialize(String.self)
                        case .unknown:
                            try structDeserializer.nextValue().skip()
                        }
                    }
                    try structDeserializer.finish()
                    guard let userName else {
                        throw .dataCorrupted(message: "Missing required field 'userName'")
                    }
                    return User(userName: userName)
                }
            }
            """,
            macros: roundTripTestMacros
        )
    }

    @Test func aliasCombinedWithSerializedName() {
        AssertMacroExpansion(
            """
            @CommonSerializable
            @CommonDeserializable
            struct User {
                @SerializedName("user_name") @DeserializationAlias("username") let userName: String
            }
            """,
            expandedSource: """
            struct User {
                let userName: String
            }
            
            extension User {
                enum CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
                    case userName
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .userName:
                            "user_name"
                        case .unknown:
                            fatalError()
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
                        switch UTF8SpanComparator(key) {
                        case "user_name":
                            .userName
                        case "username":
                            .userName
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension User: CommonSerializable {
                func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 1) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: CommonFields.userName, value: self.userName)
                    }
                }
            }

            extension User: CommonDeserializable {
                static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> User {
                    var structDeserializer = try deserializer.beginStruct()
                    var userName: String?
                    while let _field = try structDeserializer.nextField(CommonFields.self) {
                        switch _field {
                        case .userName:
                            userName = try structDeserializer.nextValue().deserialize(String.self)
                        case .unknown:
                            try structDeserializer.nextValue().skip()
                        }
                    }
                    try structDeserializer.finish()
                    guard let userName else {
                        throw .dataCorrupted(message: "Missing required field 'user_name'")
                    }
                    return User(userName: userName)
                }
            }
            """,
            macros: roundTripTestMacros
        )
    }

    @Test func publicStructEmitsPublicMembers() {
        AssertMacroExpansion(
            """
            @CommonSerializable
            @CommonDeserializable
            public struct Person {
                public let name: String
                public let age: Int
            }
            """,
            expandedSource: """
            public struct Person {
                public let name: String
                public let age: Int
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
                public func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 2) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: CommonFields.name, value: self.name)
                        try structSerializer.serialize(field: CommonFields.age, value: self.age)
                    }
                }
            }

            extension Person: CommonDeserializable {
                public static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Person {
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
            macros: roundTripTestMacros
        )
    }

    @Test func errorOnNonStruct() {
        AssertMacroExpansion(
            """
            @CommonSerializable
            @CommonDeserializable
            class NotAStruct {
                let name: String = ""
            }
            """,
            expandedSource: """
            class NotAStruct {
                let name: String = ""
            }
            """,
            diagnostics: [
                DiagnosticSpec(message: "@CommonSerializable can only be applied to structs or enums", line: 1, column: 1),
                DiagnosticSpec(message: "@CommonDeserializable can only be applied to structs or enums", line: 2, column: 1),
            ],
            macros: roundTripTestMacros
        )
    }

    // MARK: - Enum Tests

    @Test func enumNoAssociatedValues() {
        AssertMacroExpansion(
            """
            @CommonSerializable
            @CommonDeserializable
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
                enum CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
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

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
                        switch UTF8SpanComparator(key) {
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

            extension Direction: CommonSerializable {
                func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    @_transparent
                    func __macro_local_13serializeEnumfMu_<_EnumType: RawRepresentable>(_ value: borrowing _EnumType, to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) where _EnumType.RawValue: CommonSerializable {
                        try serializer.serialize(value.rawValue)
                    }
                    @_transparent
                    func __macro_local_13serializeEnumfMu_<_EnumType: ~Copyable>(_ value: borrowing _EnumType, to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                        switch self {
                        case .north:
                            try serializer.serializeEnumCase(CommonFields.north)
                        case .south:
                            try serializer.serializeEnumCase(CommonFields.south)
                        }
                    }
                    try __macro_local_13serializeEnumfMu_(self, to: serializer)
                }
            }

            extension Direction: CommonDeserializable {
                static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Direction {
                    @_transparent
                    func __macro_local_15deserializeEnumfMu_<_EnumType: RawRepresentable>(_ type: _EnumType.Type, from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> _EnumType where _EnumType.RawValue: CommonDeserializable {
                        let rawValue = try deserializer.deserialize(_EnumType.RawValue.self)
                        guard let result = _EnumType(rawValue: rawValue) else {
                            throw .dataCorrupted(message: "Invalid raw value \\(rawValue) for type \\(_EnumType.self)")
                        }
                        return result
                    }
                    @_transparent
                    func __macro_local_15deserializeEnumfMu_<_EnumType: ~Copyable>(_ type: _EnumType.Type, from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Direction {
                        var enumCase = try deserializer.beginEnumCase(CommonFields.self)
                        let result: Direction
                        switch enumCase.field {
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
            """,
            macros: roundTripTestMacros
        )
    }

    @Test func enumWithAssociatedValues() {
        AssertMacroExpansion(
            """
            @CommonSerializable
            @CommonDeserializable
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
                enum CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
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

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
                        switch UTF8SpanComparator(key) {
                        case "circle":
                            .circle
                        case "point":
                            .point
                        default:
                            throw .unknownKey(key)
                        }
                    }

                    enum CircleFields: StaticStringSerializationField, StaticStringDeserializationField {
                        case radius

                        @_transparent
                        var staticString: StaticString {
                            switch self {
                            case .radius:
                                "radius"
                            }
                        }

                        static func field(for key: UTF8Span) throws(DeserializationError) -> CircleFields {
                            switch UTF8SpanComparator(key) {
                            case "radius":
                                .radius
                            default:
                                throw .unknownKey(key)
                            }
                        }

                        static func deserialize(from deserializer: consuming some CommonStructDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Shape {
                            var radius: Double?
                            while let _field = try deserializer.nextField(CircleFields.self) {
                                switch _field {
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
                    func __macro_local_13serializeEnumfMu_<_EnumType: RawRepresentable>(_ value: borrowing _EnumType, to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) where _EnumType.RawValue: CommonSerializable {
                        try serializer.serialize(value.rawValue)
                    }
                    @_transparent
                    func __macro_local_13serializeEnumfMu_<_EnumType: ~Copyable>(_ value: borrowing _EnumType, to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                        switch self {
                        case .circle(let radius):
                            var valueSerializer = try serializer.beginEnumCase(CommonFields.circle, associatedValueCount: 1)
                            try valueSerializer.serialize(field: CommonFields.CircleFields.radius, value: radius)
                            try valueSerializer.finish()
                        case .point:
                            try serializer.serializeEnumCase(CommonFields.point)
                        }
                    }
                    try __macro_local_13serializeEnumfMu_(self, to: serializer)
                }
            }

            extension Shape: CommonDeserializable {
                static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Shape {
                    @_transparent
                    func __macro_local_15deserializeEnumfMu_<_EnumType: RawRepresentable>(_ type: _EnumType.Type, from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> _EnumType where _EnumType.RawValue: CommonDeserializable {
                        let rawValue = try deserializer.deserialize(_EnumType.RawValue.self)
                        guard let result = _EnumType(rawValue: rawValue) else {
                            throw .dataCorrupted(message: "Invalid raw value \\(rawValue) for type \\(_EnumType.self)")
                        }
                        return result
                    }
                    @_transparent
                    func __macro_local_15deserializeEnumfMu_<_EnumType: ~Copyable>(_ type: _EnumType.Type, from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Shape {
                        var enumCase = try deserializer.beginEnumCase(CommonFields.self)
                        let result: Shape
                        switch enumCase.field {
                        case .circle:
                            result = try CommonFields.CircleFields.deserialize(from: enumCase.associatedValues())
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
            """,
            macros: roundTripTestMacros
        )
    }

    @Test func enumWithUnlabeledAssociatedValues() {
        AssertMacroExpansion(
            """
            @CommonSerializable
            @CommonDeserializable
            enum Wrapper {
                case single(Int)
                case pair(String, Int)
            }
            """,
            expandedSource: """
            enum Wrapper {
                case single(Int)
                case pair(String, Int)
            }

            extension Wrapper {
                enum CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
                    case single
                    case pair

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .single:
                            "single"
                        case .pair:
                            "pair"
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
                        switch UTF8SpanComparator(key) {
                        case "single":
                            .single
                        case "pair":
                            .pair
                        default:
                            throw .unknownKey(key)
                        }
                    }

                    enum SingleFields: StaticStringSerializationField, StaticStringDeserializationField {
                        case _0

                        @_transparent
                        var staticString: StaticString {
                            switch self {
                            case ._0:
                                "_0"
                            }
                        }

                        static func field(for key: UTF8Span) throws(DeserializationError) -> SingleFields {
                            switch UTF8SpanComparator(key) {
                            case "_0":
                                ._0
                            default:
                                throw .unknownKey(key)
                            }
                        }

                        static func deserialize(from deserializer: consuming some CommonStructDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Wrapper {
                            var _0: Int?
                            while let _field = try deserializer.nextField(SingleFields.self) {
                                switch _field {
                                case ._0:
                                    _0 = try deserializer.nextValue().deserialize(Int.self)
                                }
                            }
                            try deserializer.finish()
                            guard let _0 else {
                                throw .dataCorrupted(message: "Missing required fields")
                            }
                            return .single(_0)
                        }
                    }

                    enum PairFields: StaticStringSerializationField, StaticStringDeserializationField {
                        case _0
                        case _1

                        @_transparent
                        var staticString: StaticString {
                            switch self {
                            case ._0:
                                "_0"
                            case ._1:
                                "_1"
                            }
                        }

                        static func field(for key: UTF8Span) throws(DeserializationError) -> PairFields {
                            switch UTF8SpanComparator(key) {
                            case "_0":
                                ._0
                            case "_1":
                                ._1
                            default:
                                throw .unknownKey(key)
                            }
                        }

                        static func deserialize(from deserializer: consuming some CommonStructDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Wrapper {
                            var _0: String?
                            var _1: Int?
                            while let _field = try deserializer.nextField(PairFields.self) {
                                switch _field {
                                case ._0:
                                    _0 = try deserializer.nextValue().deserialize(String.self)
                                case ._1:
                                    _1 = try deserializer.nextValue().deserialize(Int.self)
                                }
                            }
                            try deserializer.finish()
                            guard let _0, let _1 else {
                                throw .dataCorrupted(message: "Missing required fields")
                            }
                            return .pair(_0, _1)
                        }
                    }
                }
            }

            extension Wrapper: CommonSerializable {
                func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    @_transparent
                    func __macro_local_13serializeEnumfMu_<_EnumType: RawRepresentable>(_ value: borrowing _EnumType, to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) where _EnumType.RawValue: CommonSerializable {
                        try serializer.serialize(value.rawValue)
                    }
                    @_transparent
                    func __macro_local_13serializeEnumfMu_<_EnumType: ~Copyable>(_ value: borrowing _EnumType, to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                        switch self {
                        case .single(let _0):
                            var valueSerializer = try serializer.beginEnumCase(CommonFields.single, associatedValueCount: 1)
                            try valueSerializer.serialize(field: CommonFields.SingleFields._0, value: _0)
                            try valueSerializer.finish()
                        case .pair(let _0, let _1):
                            var valueSerializer = try serializer.beginEnumCase(CommonFields.pair, associatedValueCount: 2)
                            try valueSerializer.serialize(field: CommonFields.PairFields._0, value: _0)
                            try valueSerializer.serialize(field: CommonFields.PairFields._1, value: _1)
                            try valueSerializer.finish()
                        }
                    }
                    try __macro_local_13serializeEnumfMu_(self, to: serializer)
                }
            }

            extension Wrapper: CommonDeserializable {
                static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Wrapper {
                    @_transparent
                    func __macro_local_15deserializeEnumfMu_<_EnumType: RawRepresentable>(_ type: _EnumType.Type, from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> _EnumType where _EnumType.RawValue: CommonDeserializable {
                        let rawValue = try deserializer.deserialize(_EnumType.RawValue.self)
                        guard let result = _EnumType(rawValue: rawValue) else {
                            throw .dataCorrupted(message: "Invalid raw value \\(rawValue) for type \\(_EnumType.self)")
                        }
                        return result
                    }
                    @_transparent
                    func __macro_local_15deserializeEnumfMu_<_EnumType: ~Copyable>(_ type: _EnumType.Type, from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Wrapper {
                        var enumCase = try deserializer.beginEnumCase(CommonFields.self)
                        let result: Wrapper
                        switch enumCase.field {
                        case .single:
                            result = try CommonFields.SingleFields.deserialize(from: enumCase.associatedValues())
                        case .pair:
                            result = try CommonFields.PairFields.deserialize(from: enumCase.associatedValues())
                        }
                        try enumCase.finish()
                        return result
                    }
                    return try __macro_local_15deserializeEnumfMu_(Wrapper.self, from: deserializer)
                }
            }
            """,
            macros: roundTripTestMacros
        )
    }

    @Test func enumWithCustomSerializedName() {
        AssertMacroExpansion(
            """
            @CommonSerializable
            @CommonDeserializable
            enum Status {
                @SerializedName("in_progress") case inProgress
                case done
            }
            """,
            expandedSource: """
            enum Status {
                case inProgress
                case done
            }

            extension Status {
                enum CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
                    case inProgress
                    case done

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .inProgress:
                            "in_progress"
                        case .done:
                            "done"
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
                        switch UTF8SpanComparator(key) {
                        case "in_progress":
                            .inProgress
                        case "done":
                            .done
                        default:
                            throw .unknownKey(key)
                        }
                    }
                }
            }

            extension Status: CommonSerializable {
                func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    @_transparent
                    func __macro_local_13serializeEnumfMu_<_EnumType: RawRepresentable>(_ value: borrowing _EnumType, to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) where _EnumType.RawValue: CommonSerializable {
                        try serializer.serialize(value.rawValue)
                    }
                    @_transparent
                    func __macro_local_13serializeEnumfMu_<_EnumType: ~Copyable>(_ value: borrowing _EnumType, to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                        switch self {
                        case .inProgress:
                            try serializer.serializeEnumCase(CommonFields.inProgress)
                        case .done:
                            try serializer.serializeEnumCase(CommonFields.done)
                        }
                    }
                    try __macro_local_13serializeEnumfMu_(self, to: serializer)
                }
            }

            extension Status: CommonDeserializable {
                static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Status {
                    @_transparent
                    func __macro_local_15deserializeEnumfMu_<_EnumType: RawRepresentable>(_ type: _EnumType.Type, from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> _EnumType where _EnumType.RawValue: CommonDeserializable {
                        let rawValue = try deserializer.deserialize(_EnumType.RawValue.self)
                        guard let result = _EnumType(rawValue: rawValue) else {
                            throw .dataCorrupted(message: "Invalid raw value \\(rawValue) for type \\(_EnumType.self)")
                        }
                        return result
                    }
                    @_transparent
                    func __macro_local_15deserializeEnumfMu_<_EnumType: ~Copyable>(_ type: _EnumType.Type, from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Status {
                        var enumCase = try deserializer.beginEnumCase(CommonFields.self)
                        let result: Status
                        switch enumCase.field {
                        case .inProgress:
                            try enumCase.associatedValues().finish()
                            result = .inProgress
                        case .done:
                            try enumCase.associatedValues().finish()
                            result = .done
                        }
                        try enumCase.finish()
                        return result
                    }
                    return try __macro_local_15deserializeEnumfMu_(Status.self, from: deserializer)
                }
            }
            """,
            macros: roundTripTestMacros
        )
    }

    @Test func enumWithDeserializableAlias() {
        AssertMacroExpansion(
            """
            @CommonSerializable
            @CommonDeserializable
            enum Status {
                @DeserializationAlias("in-progress") @SerializedName("in_progress") case inProgress
                case done
            }
            """,
            expandedSource: """
            enum Status {
                case inProgress
                case done
            }

            extension Status {
                enum CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
                    case inProgress
                    case done

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .inProgress:
                            "in_progress"
                        case .done:
                            "done"
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
                        switch UTF8SpanComparator(key) {
                        case "in_progress":
                            .inProgress
                        case "in-progress":
                            .inProgress
                        case "done":
                            .done
                        default:
                            throw .unknownKey(key)
                        }
                    }
                }
            }

            extension Status: CommonSerializable {
                func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    @_transparent
                    func __macro_local_13serializeEnumfMu_<_EnumType: RawRepresentable>(_ value: borrowing _EnumType, to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) where _EnumType.RawValue: CommonSerializable {
                        try serializer.serialize(value.rawValue)
                    }
                    @_transparent
                    func __macro_local_13serializeEnumfMu_<_EnumType: ~Copyable>(_ value: borrowing _EnumType, to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                        switch self {
                        case .inProgress:
                            try serializer.serializeEnumCase(CommonFields.inProgress)
                        case .done:
                            try serializer.serializeEnumCase(CommonFields.done)
                        }
                    }
                    try __macro_local_13serializeEnumfMu_(self, to: serializer)
                }
            }

            extension Status: CommonDeserializable {
                static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Status {
                    @_transparent
                    func __macro_local_15deserializeEnumfMu_<_EnumType: RawRepresentable>(_ type: _EnumType.Type, from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> _EnumType where _EnumType.RawValue: CommonDeserializable {
                        let rawValue = try deserializer.deserialize(_EnumType.RawValue.self)
                        guard let result = _EnumType(rawValue: rawValue) else {
                            throw .dataCorrupted(message: "Invalid raw value \\(rawValue) for type \\(_EnumType.self)")
                        }
                        return result
                    }
                    @_transparent
                    func __macro_local_15deserializeEnumfMu_<_EnumType: ~Copyable>(_ type: _EnumType.Type, from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Status {
                        var enumCase = try deserializer.beginEnumCase(CommonFields.self)
                        let result: Status
                        switch enumCase.field {
                        case .inProgress:
                            try enumCase.associatedValues().finish()
                            result = .inProgress
                        case .done:
                            try enumCase.associatedValues().finish()
                            result = .done
                        }
                        try enumCase.finish()
                        return result
                    }
                    return try __macro_local_15deserializeEnumfMu_(Status.self, from: deserializer)
                }
            }
            """,
            macros: roundTripTestMacros
        )
    }


    // MARK: - SerializeBy tests

    @Test func roundTripBy() {
        AssertMacroExpansion(
            """
            @CommonSerializable
            @CommonDeserializable
            struct MyType {
                @SerializeBy(.dateFormat(.iso8601))
                let foo: Date
            }
            """,
            expandedSource: """
            struct MyType {
                let foo: Date
            }

            extension MyType {
                enum CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
                    case foo
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .foo:
                            "foo"
                        case .unknown:
                            fatalError()
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
                        switch UTF8SpanComparator(key) {
                        case "foo":
                            .foo
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension MyType: CommonSerializable {
                func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 1) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: CommonFields.foo) { valueSerializer throws(SerializationError) in
                            try valueSerializer.serialize(self.foo, using: .dateFormat(.iso8601))
                        }
                    }
                }
            }

            extension MyType: CommonDeserializable {
                static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> MyType {
                    var structDeserializer = try deserializer.beginStruct()
                    var foo: Date?
                    while let _field = try structDeserializer.nextField(CommonFields.self) {
                        switch _field {
                        case .foo:
                            foo = try structDeserializer.nextValue().deserialize(using: .dateFormat(.iso8601))
                        case .unknown:
                            try structDeserializer.nextValue().skip()
                        }
                    }
                    try structDeserializer.finish()
                    guard let foo else {
                        throw .dataCorrupted(message: "Missing required field 'foo'")
                    }
                    return MyType(foo: foo)
                }
            }
            """,
            macros: roundTripTestMacros
        )
    }

    @Test func roundTripByBase64() {
        AssertMacroExpansion(
            """
            @CommonSerializable
            @CommonDeserializable
            struct MyType {
                @SerializeBy(.base64)
                let payload: Data
            }
            """,
            expandedSource: """
            struct MyType {
                let payload: Data
            }

            extension MyType {
                enum CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
                    case payload
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .payload:
                            "payload"
                        case .unknown:
                            fatalError()
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
                        switch UTF8SpanComparator(key) {
                        case "payload":
                            .payload
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension MyType: CommonSerializable {
                func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 1) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: CommonFields.payload) { valueSerializer throws(SerializationError) in
                            try valueSerializer.serialize(self.payload, using: .base64)
                        }
                    }
                }
            }

            extension MyType: CommonDeserializable {
                static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> MyType {
                    var structDeserializer = try deserializer.beginStruct()
                    var payload: Data?
                    while let _field = try structDeserializer.nextField(CommonFields.self) {
                        switch _field {
                        case .payload:
                            payload = try structDeserializer.nextValue().deserialize(using: .base64)
                        case .unknown:
                            try structDeserializer.nextValue().skip()
                        }
                    }
                    try structDeserializer.finish()
                    guard let payload else {
                        throw .dataCorrupted(message: "Missing required field 'payload'")
                    }
                    return MyType(payload: payload)
                }
            }
            """,
            macros: roundTripTestMacros
        )
    }

    @Test func roundTripByMultipleFields() {
        AssertMacroExpansion(
            """
            @CommonSerializable
            @CommonDeserializable
            struct MyType {
                @SerializeBy(.dateFormat(.iso8601))
                let createdAt: Date
                let name: String
                @SerializeBy(.base64)
                let data: Data
            }
            """,
            expandedSource: """
            struct MyType {
                let createdAt: Date
                let name: String
                let data: Data
            }

            extension MyType {
                enum CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
                    case createdAt
                    case name
                    case data
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .createdAt:
                            "createdAt"
                        case .name:
                            "name"
                        case .data:
                            "data"
                        case .unknown:
                            fatalError()
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
                        switch UTF8SpanComparator(key) {
                        case "createdAt":
                            .createdAt
                        case "name":
                            .name
                        case "data":
                            .data
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension MyType: CommonSerializable {
                func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 3) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: CommonFields.createdAt) { valueSerializer throws(SerializationError) in
                            try valueSerializer.serialize(self.createdAt, using: .dateFormat(.iso8601))
                        }
                        try structSerializer.serialize(field: CommonFields.name, value: self.name)
                        try structSerializer.serialize(field: CommonFields.data) { valueSerializer throws(SerializationError) in
                            try valueSerializer.serialize(self.data, using: .base64)
                        }
                    }
                }
            }

            extension MyType: CommonDeserializable {
                static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> MyType {
                    var structDeserializer = try deserializer.beginStruct()
                    var createdAt: Date?
                    var name: String?
                    var data: Data?
                    while let _field = try structDeserializer.nextField(CommonFields.self) {
                        switch _field {
                        case .createdAt:
                            createdAt = try structDeserializer.nextValue().deserialize(using: .dateFormat(.iso8601))
                        case .name:
                            name = try structDeserializer.nextValue().deserialize(String.self)
                        case .data:
                            data = try structDeserializer.nextValue().deserialize(using: .base64)
                        case .unknown:
                            try structDeserializer.nextValue().skip()
                        }
                    }
                    try structDeserializer.finish()
                    guard let createdAt else {
                        throw .dataCorrupted(message: "Missing required field 'createdAt'")
                    }
                    guard let name else {
                        throw .dataCorrupted(message: "Missing required field 'name'")
                    }
                    guard let data else {
                        throw .dataCorrupted(message: "Missing required field 'data'")
                    }
                    return MyType(createdAt: createdAt, name: name, data: data)
                }
            }
            """,
            macros: roundTripTestMacros
        )
    }
}

private let roundTripTestMacros: [String: Macro.Type] = [
    "CommonSerializable": CommonSerializableMacro.self,
    "CommonDeserializable": CommonDeserializableMacro.self,
    "SerializedName": SerializedNameMacro.self,
    "DeserializationDefault": DeserializationDefaultMacro.self,
    "DeserializationAlias": DeserializationAliasMacro.self,
    "SerializeBy": SerializeByMacro.self,
    "DeserializeBy": DeserializeByMacro.self,
]
