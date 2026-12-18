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

let testMacros: [String: Macro.Type] = [
    "JSONSerializable": JSONSerializableMacro.self,
    "SerializedName": SerializedNameMacro.self,
    "DeserializationAlias": DeserializationAliasMacro.self,
]

@Suite("@JSONSerializable Macro")
struct JSONSerializableMacroTests {

    @Test func basicStruct() {
        AssertMacroExpansion(
            """
            @JSONSerializable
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
                enum JSONFields: JSONOptimizedSerializationField {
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

            extension Person: JSONSerializable {
                func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 2) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: JSONFields.name, value: self.name)
                        try structSerializer.serialize(field: JSONFields.age, value: self.age)
                    }
                }
            }
            """,
            macros: testMacros
        )
    }

    @Test func customSerializedName() {
        AssertMacroExpansion(
            """
            @JSONSerializable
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
                enum JSONFields: JSONOptimizedSerializationField {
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

            extension Post: JSONSerializable {
                func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 2) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: JSONFields.publishDate, value: self.publishDate)
                        try structSerializer.serialize(field: JSONFields.title, value: self.title)
                    }
                }
            }
            """,
            macros: testMacros
        )
    }

    @Test func optionalProperty() {
        AssertMacroExpansion(
            """
            @JSONSerializable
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
                enum JSONFields: JSONOptimizedSerializationField {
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

            extension Item: JSONSerializable {
                func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 2) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: JSONFields.name, value: self.name)
                        try structSerializer.serialize(field: JSONFields.rating, value: self.rating)
                    }
                }
            }
            """,
            macros: testMacros
        )
    }

    @Test func computedPropertySkipped() {
        AssertMacroExpansion(
            """
            @JSONSerializable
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
                enum JSONFields: JSONOptimizedSerializationField {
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

            extension Thing: JSONSerializable {
                func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 1) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: JSONFields.name, value: self.name)
                    }
                }
            }
            """,
            macros: testMacros
        )
    }

    @Test func staticPropertySkipped() {
        AssertMacroExpansion(
            """
            @JSONSerializable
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
                enum JSONFields: JSONOptimizedSerializationField {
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

            extension Config: JSONSerializable {
                func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 1) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: JSONFields.name, value: self.name)
                    }
                }
            }
            """,
            macros: testMacros
        )
    }

    @Test func errorOnNonStruct() {
        AssertMacroExpansion(
            """
            @JSONSerializable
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
                DiagnosticSpec(message: "@JSONSerializable can only be applied to structs or enums", line: 1, column: 1)
            ],
            macros: testMacros
        )
    }

    @Test func emptyStruct() {
        AssertMacroExpansion(
            """
            @JSONSerializable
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
            """,
            macros: testMacros
        )
    }

    @Test func lazyVarSkipped() {
        AssertMacroExpansion(
            """
            @JSONSerializable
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
                enum JSONFields: JSONOptimizedSerializationField {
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

            extension Cached: JSONSerializable {
                func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 1) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: JSONFields.name, value: self.name)
                    }
                }
            }
            """,
            macros: testMacros
        )
    }

    @Test func propertyWithDefaultValue() {
        AssertMacroExpansion(
            """
            @JSONSerializable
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
                enum JSONFields: JSONOptimizedSerializationField {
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

            extension WithDefault: JSONSerializable {
                func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 2) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: JSONFields.name, value: self.name)
                        try structSerializer.serialize(field: JSONFields.age, value: self.age)
                    }
                }
            }
            """,
            macros: testMacros
        )
    }

    @Test func deserializableAliasIgnoredForSerializationOnly() {
        AssertMacroExpansion(
            """
            @JSONSerializable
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
                enum JSONFields: JSONOptimizedSerializationField {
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

            extension User: JSONSerializable {
                func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 2) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: JSONFields.userName, value: self.userName)
                        try structSerializer.serialize(field: JSONFields.age, value: self.age)
                    }
                }
            }
            """,
            macros: testMacros
        )
    }

    @Test func propertyWithObservers() {
        AssertMacroExpansion(
            """
            @JSONSerializable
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
                enum JSONFields: JSONOptimizedSerializationField {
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

            extension Observed: JSONSerializable {
                func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 2) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: JSONFields.count, value: self.count)
                        try structSerializer.serialize(field: JSONFields.name, value: self.name)
                    }
                }
            }
            """,
            macros: testMacros
        )
    }

    @Test func publicStructEmitsPublicMembers() {
        AssertMacroExpansion(
            """
            @JSONSerializable
            public struct Person {
                public let name: String
            }
            """,
            expandedSource: """
            public struct Person {
                public let name: String
            }

            extension Person {
                enum JSONFields: JSONOptimizedSerializationField {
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

            extension Person: JSONSerializable {
                public func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStruct(fieldCount: 1) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: JSONFields.name, value: self.name)
                    }
                }
            }
            """,
            macros: testMacros
        )
    }

    // MARK: - Enum Tests

    @Test func enumNoAssociatedValues() {
        AssertMacroExpansion(
            """
            @JSONSerializable
            enum Direction {
                case north
                case south
                case east
                case west
            }
            """,
            expandedSource: """
            enum Direction {
                case north
                case south
                case east
                case west
            }

            extension Direction {
                enum JSONFields: JSONOptimizedSerializationField {
                    case north
                    case south
                    case east
                    case west

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .north:
                            "north"
                        case .south:
                            "south"
                        case .east:
                            "east"
                        case .west:
                            "west"
                        }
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
                            try serializer.serializeEnumCase(JSONFields.north)
                        case .south:
                            try serializer.serializeEnumCase(JSONFields.south)
                        case .east:
                            try serializer.serializeEnumCase(JSONFields.east)
                        case .west:
                            try serializer.serializeEnumCase(JSONFields.west)
                        }
                    }
                    try __macro_local_13serializeEnumfMu_(self, to: serializer)
                }
            }
            """,
            macros: testMacros
        )
    }

    @Test func enumWithLabeledAssociatedValues() {
        AssertMacroExpansion(
            """
            @JSONSerializable
            enum Shape {
                case circle(radius: Double)
                case rectangle(width: Int, height: Int)
            }
            """,
            expandedSource: """
            enum Shape {
                case circle(radius: Double)
                case rectangle(width: Int, height: Int)
            }

            extension Shape {
                enum JSONFields: JSONOptimizedSerializationField {
                    case circle
                    case rectangle

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .circle:
                            "circle"
                        case .rectangle:
                            "rectangle"
                        }
                    }

                    enum CircleFields: JSONOptimizedSerializationField {
                        case radius

                        @_transparent
                        var staticString: StaticString {
                            switch self {
                            case .radius:
                                "radius"
                            }
                        }
                    }

                    enum RectangleFields: JSONOptimizedSerializationField {
                        case width
                        case height

                        @_transparent
                        var staticString: StaticString {
                            switch self {
                            case .width:
                                "width"
                            case .height:
                                "height"
                            }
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
                            var valueSerializer = try serializer.beginEnumCase(JSONFields.circle, associatedValueCount: 1)
                            try valueSerializer.serialize(field: JSONFields.CircleFields.radius, value: radius)
                            try valueSerializer.finish()
                        case .rectangle(let width, let height):
                            var valueSerializer = try serializer.beginEnumCase(JSONFields.rectangle, associatedValueCount: 2)
                            try valueSerializer.serialize(field: JSONFields.RectangleFields.width, value: width)
                            try valueSerializer.serialize(field: JSONFields.RectangleFields.height, value: height)
                            try valueSerializer.finish()
                        }
                    }
                    try __macro_local_13serializeEnumfMu_(self, to: serializer)
                }
            }
            """,
            macros: testMacros
        )
    }

    @Test func enumMixedCases() {
        AssertMacroExpansion(
            """
            @JSONSerializable
            enum Result {
                case success(value: String)
                case failure
            }
            """,
            expandedSource: """
            enum Result {
                case success(value: String)
                case failure
            }

            extension Result {
                enum JSONFields: JSONOptimizedSerializationField {
                    case success
                    case failure

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .success:
                            "success"
                        case .failure:
                            "failure"
                        }
                    }

                    enum SuccessFields: JSONOptimizedSerializationField {
                        case value

                        @_transparent
                        var staticString: StaticString {
                            switch self {
                            case .value:
                                "value"
                            }
                        }
                    }
                }
            }

            extension Result: JSONSerializable {
                func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                    @_transparent
                    func __macro_local_13serializeEnumfMu_<_EnumType: RawRepresentable>(_ value: borrowing _EnumType, to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) where _EnumType.RawValue: JSONSerializable {
                        try serializer.serialize(value.rawValue)
                    }
                    @_transparent
                    func __macro_local_13serializeEnumfMu_<_EnumType: ~Copyable>(_ value: borrowing _EnumType, to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                        switch self {
                        case .success(let value):
                            var valueSerializer = try serializer.beginEnumCase(JSONFields.success, associatedValueCount: 1)
                            try valueSerializer.serialize(field: JSONFields.SuccessFields.value, value: value)
                            try valueSerializer.finish()
                        case .failure:
                            try serializer.serializeEnumCase(JSONFields.failure)
                        }
                    }
                    try __macro_local_13serializeEnumfMu_(self, to: serializer)
                }
            }
            """,
            macros: testMacros
        )
    }

    @Test func enumWithUnlabeledAssociatedValues() {
        AssertMacroExpansion(
            """
            @JSONSerializable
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
                enum JSONFields: JSONOptimizedSerializationField {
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

                    enum SingleFields: JSONOptimizedSerializationField {
                        case _0

                        @_transparent
                        var staticString: StaticString {
                            switch self {
                            case ._0:
                                "_0"
                            }
                        }
                    }

                    enum PairFields: JSONOptimizedSerializationField {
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

            extension Wrapper: JSONSerializable {
                func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                    @_transparent
                    func __macro_local_13serializeEnumfMu_<_EnumType: RawRepresentable>(_ value: borrowing _EnumType, to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) where _EnumType.RawValue: JSONSerializable {
                        try serializer.serialize(value.rawValue)
                    }
                    @_transparent
                    func __macro_local_13serializeEnumfMu_<_EnumType: ~Copyable>(_ value: borrowing _EnumType, to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                        switch self {
                        case .single(let _0):
                            var valueSerializer = try serializer.beginEnumCase(JSONFields.single, associatedValueCount: 1)
                            try valueSerializer.serialize(field: JSONFields.SingleFields._0, value: _0)
                            try valueSerializer.finish()
                        case .pair(let _0, let _1):
                            var valueSerializer = try serializer.beginEnumCase(JSONFields.pair, associatedValueCount: 2)
                            try valueSerializer.serialize(field: JSONFields.PairFields._0, value: _0)
                            try valueSerializer.serialize(field: JSONFields.PairFields._1, value: _1)
                            try valueSerializer.finish()
                        }
                    }
                    try __macro_local_13serializeEnumfMu_(self, to: serializer)
                }
            }
            """,
            macros: testMacros
        )
    }

    @Test func enumWithCustomSerializedName() {
        AssertMacroExpansion(
            """
            @JSONSerializable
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
                enum JSONFields: JSONOptimizedSerializationField {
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

            extension Status: JSONSerializable {
                func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                    @_transparent
                    func __macro_local_13serializeEnumfMu_<_EnumType: RawRepresentable>(_ value: borrowing _EnumType, to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) where _EnumType.RawValue: JSONSerializable {
                        try serializer.serialize(value.rawValue)
                    }
                    @_transparent
                    func __macro_local_13serializeEnumfMu_<_EnumType: ~Copyable>(_ value: borrowing _EnumType, to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                        switch self {
                        case .inProgress:
                            try serializer.serializeEnumCase(JSONFields.inProgress)
                        case .done:
                            try serializer.serializeEnumCase(JSONFields.done)
                        }
                    }
                    try __macro_local_13serializeEnumfMu_(self, to: serializer)
                }
            }
            """,
            macros: testMacros
        )
    }
}
