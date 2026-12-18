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

let commonTestMacros: [String: Macro.Type] = [
    "CommonSerializable": CommonSerializableMacro.self,
    "SerializedName": SerializedNameMacro.self,
    "DeserializationAlias": DeserializationAliasMacro.self,
]

@Suite("@CommonSerializable Macro")
struct CommonSerializableMacroTests {

    @Test func basicStruct() {
        AssertMacroExpansion(
            """
            @CommonSerializable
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
                enum CommonFields: StaticStringSerializationField {
                    case name
                    case age

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .name:
                            "name"
                        case .age:
                            "age"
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
            """,
            macros: commonTestMacros
        )
    }

    @Test func customSerializedName() {
        AssertMacroExpansion(
            """
            @CommonSerializable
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
                enum CommonFields: StaticStringSerializationField {
                    case publishDate
                    case title

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .publishDate:
                            "date_published"
                        case .title:
                            "title"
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
            """,
            macros: commonTestMacros
        )
    }

    @Test func optionalProperty() {
        AssertMacroExpansion(
            """
            @CommonSerializable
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
                enum CommonFields: StaticStringSerializationField {
                    case name
                    case rating

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .name:
                            "name"
                        case .rating:
                            "rating"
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
            """,
            macros: commonTestMacros
        )
    }

    @Test func computedPropertySkipped() {
        AssertMacroExpansion(
            """
            @CommonSerializable
            struct Thing {
                let name: String
                var displayName: String {
                    get { name.uppercased() }
                }
            }
            """,
            expandedSource: """
            struct Thing {
                let name: String
                var displayName: String {
                    get { name.uppercased() }
                }
            }

            extension Thing {
                enum CommonFields: StaticStringSerializationField {
                    case name

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .name:
                            "name"
                        }
                    }
                }
            }

            extension Thing: CommonSerializable {
                func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 1) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: CommonFields.name, value: self.name)
                    }
                }
            }
            """,
            macros: commonTestMacros
        )
    }

    @Test func staticPropertySkipped() {
        AssertMacroExpansion(
            """
            @CommonSerializable
            struct Config {
                static let defaultName = "test"
                let name: String
            }
            """,
            expandedSource: """
            struct Config {
                static let defaultName = "test"
                let name: String
            }

            extension Config {
                enum CommonFields: StaticStringSerializationField {
                    case name

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .name:
                            "name"
                        }
                    }
                }
            }

            extension Config: CommonSerializable {
                func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 1) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: CommonFields.name, value: self.name)
                    }
                }
            }
            """,
            macros: commonTestMacros
        )
    }

    @Test func errorOnNonStruct() {
        AssertMacroExpansion(
            """
            @CommonSerializable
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
                DiagnosticSpec(message: "@CommonSerializable can only be applied to structs or enums", line: 1, column: 1)
            ],
            macros: commonTestMacros
        )
    }

    @Test func emptyStruct() {
        AssertMacroExpansion(
            """
            @CommonSerializable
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
            """,
            macros: commonTestMacros
        )
    }

    @Test func lazyVarSkipped() {
        AssertMacroExpansion(
            """
            @CommonSerializable
            struct Cached {
                let name: String
                lazy var uppercasedName: String = name.uppercased()
            }
            """,
            expandedSource: """
            struct Cached {
                let name: String
                lazy var uppercasedName: String = name.uppercased()
            }

            extension Cached {
                enum CommonFields: StaticStringSerializationField {
                    case name

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .name:
                            "name"
                        }
                    }
                }
            }

            extension Cached: CommonSerializable {
                func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 1) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: CommonFields.name, value: self.name)
                    }
                }
            }
            """,
            macros: commonTestMacros
        )
    }

    @Test func propertyWithDefaultValue() {
        AssertMacroExpansion(
            """
            @CommonSerializable
            struct WithDefault {
                let name: String = "default"
                let age: Int
            }
            """,
            expandedSource: """
            struct WithDefault {
                let name: String = "default"
                let age: Int
            }

            extension WithDefault {
                enum CommonFields: StaticStringSerializationField {
                    case name
                    case age

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .name:
                            "name"
                        case .age:
                            "age"
                        }
                    }
                }
            }

            extension WithDefault: CommonSerializable {
                func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 2) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: CommonFields.name, value: self.name)
                        try structSerializer.serialize(field: CommonFields.age, value: self.age)
                    }
                }
            }
            """,
            macros: commonTestMacros
        )
    }

    @Test func deserializableAliasIgnoredForSerializationOnly() {
        AssertMacroExpansion(
            """
            @CommonSerializable
            struct User {
                @DeserializationAlias("user_name", "username") let userName: String
                let age: Int
            }
            """,
            expandedSource: """
            struct User {
                let userName: String
                let age: Int
            }

            extension User {
                enum CommonFields: StaticStringSerializationField {
                    case userName
                    case age

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .userName:
                            "userName"
                        case .age:
                            "age"
                        }
                    }
                }
            }

            extension User: CommonSerializable {
                func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 2) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: CommonFields.userName, value: self.userName)
                        try structSerializer.serialize(field: CommonFields.age, value: self.age)
                    }
                }
            }
            """,
            macros: commonTestMacros
        )
    }

    @Test func propertyWithObservers() {
        AssertMacroExpansion(
            """
            @CommonSerializable
            struct Observed {
                var count: Int {
                    didSet { print(count) }
                }
                let name: String
            }
            """,
            expandedSource: """
            struct Observed {
                var count: Int {
                    didSet { print(count) }
                }
                let name: String
            }

            extension Observed {
                enum CommonFields: StaticStringSerializationField {
                    case count
                    case name

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .count:
                            "count"
                        case .name:
                            "name"
                        }
                    }
                }
            }

            extension Observed: CommonSerializable {
                func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 2) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: CommonFields.count, value: self.count)
                        try structSerializer.serialize(field: CommonFields.name, value: self.name)
                    }
                }
            }
            """,
            macros: commonTestMacros
        )
    }

    @Test func publicStructEmitsPublicMembers() {
        AssertMacroExpansion(
            """
            @CommonSerializable
            public struct Person {
                public let name: String
            }
            """,
            expandedSource: """
            public struct Person {
                public let name: String
            }

            extension Person {
                enum CommonFields: StaticStringSerializationField {
                    case name

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .name:
                            "name"
                        }
                    }
                }
            }

            extension Person: CommonSerializable {
                public func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 1) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: CommonFields.name, value: self.name)
                    }
                }
            }
            """,
            macros: commonTestMacros
        )
    }

    // MARK: - Enum Tests

    @Test func enumNoAssociatedValues() {
        AssertMacroExpansion(
            """
            @CommonSerializable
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
                enum CommonFields: StaticStringSerializationField {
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
            """,
            macros: commonTestMacros
        )
    }

    @Test func enumWithAssociatedValues() {
        AssertMacroExpansion(
            """
            @CommonSerializable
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
                enum CommonFields: StaticStringSerializationField {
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

                    enum CircleFields: StaticStringSerializationField {
                        case radius

                        @_transparent
                        var staticString: StaticString {
                            switch self {
                            case .radius:
                                "radius"
                            }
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
            """,
            macros: commonTestMacros
        )
    }

    @Test func enumWithUnlabeledAssociatedValues() {
        AssertMacroExpansion(
            """
            @CommonSerializable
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
                enum CommonFields: StaticStringSerializationField {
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

                    enum SingleFields: StaticStringSerializationField {
                        case _0

                        @_transparent
                        var staticString: StaticString {
                            switch self {
                            case ._0:
                                "_0"
                            }
                        }
                    }

                    enum PairFields: StaticStringSerializationField {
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
            """,
            macros: commonTestMacros
        )
    }

    @Test func enumWithCustomSerializedName() {
        AssertMacroExpansion(
            """
            @CommonSerializable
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
                enum CommonFields: StaticStringSerializationField {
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
            """,
            macros: commonTestMacros
        )
    }
}
