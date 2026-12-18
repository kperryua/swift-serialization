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

@Suite("@CommonDeserializable Macro")
struct CommonDeserializableMacroTests {

    @Test func basicStruct() {
        AssertMacroExpansion(
            """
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
                enum CommonFields: StaticStringDeserializationField {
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
            macros: deserializableTestMacros
        )
    }

    @Test func optionalProperty() {
        AssertMacroExpansion(
            """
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
                enum CommonFields: StaticStringDeserializationField {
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
            macros: deserializableTestMacros
        )
    }

    @Test func allOptionalProperties() {
        AssertMacroExpansion(
            """
            @CommonDeserializable
            struct Preferences {
                let theme: String?
                let fontSize: Int?
            }
            """,
            expandedSource: """
            struct Preferences {
                let theme: String?
                let fontSize: Int?
            }

            extension Preferences {
                enum CommonFields: StaticStringDeserializationField {
                    case theme
                    case fontSize
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .theme:
                            "theme"
                        case .fontSize:
                            "fontSize"
                        case .unknown:
                            fatalError()
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
                        switch UTF8SpanComparator(key) {
                        case "theme":
                            .theme
                        case "fontSize":
                            .fontSize
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension Preferences: CommonDeserializable {
                static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Preferences {
                    var structDeserializer = try deserializer.beginStruct()
                    var theme: String?
                    var fontSize: Int?
                    while let _field = try structDeserializer.nextField(CommonFields.self) {
                        switch _field {
                        case .theme:
                            theme = try structDeserializer.nextValue().deserialize(String?.self)
                        case .fontSize:
                            fontSize = try structDeserializer.nextValue().deserialize(Int?.self)
                        case .unknown:
                            try structDeserializer.nextValue().skip()
                        }
                    }
                    try structDeserializer.finish()
                    return Preferences(theme: theme, fontSize: fontSize)
                }
            }
            """,
            macros: deserializableTestMacros
        )
    }

    @Test func customSerializedName() {
        AssertMacroExpansion(
            """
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
                enum CommonFields: StaticStringDeserializationField {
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
            macros: deserializableTestMacros
        )
    }

    @Test func computedPropertySkipped() {
        AssertMacroExpansion(
            """
            @CommonDeserializable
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
                enum CommonFields: StaticStringDeserializationField {
                    case name
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .name:
                            "name"
                        case .unknown:
                            fatalError()
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
                        switch UTF8SpanComparator(key) {
                        case "name":
                            .name
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension Thing: CommonDeserializable {
                static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Thing {
                    var structDeserializer = try deserializer.beginStruct()
                    var name: String?
                    while let _field = try structDeserializer.nextField(CommonFields.self) {
                        switch _field {
                        case .name:
                            name = try structDeserializer.nextValue().deserialize(String.self)
                        case .unknown:
                            try structDeserializer.nextValue().skip()
                        }
                    }
                    try structDeserializer.finish()
                    guard let name else {
                        throw .dataCorrupted(message: "Missing required field 'name'")
                    }
                    return Thing(name: name)
                }
            }
            """,
            macros: deserializableTestMacros
        )
    }

    @Test func staticPropertySkipped() {
        AssertMacroExpansion(
            """
            @CommonDeserializable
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
                enum CommonFields: StaticStringDeserializationField {
                    case name
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .name:
                            "name"
                        case .unknown:
                            fatalError()
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
                        switch UTF8SpanComparator(key) {
                        case "name":
                            .name
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension Config: CommonDeserializable {
                static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Config {
                    var structDeserializer = try deserializer.beginStruct()
                    var name: String?
                    while let _field = try structDeserializer.nextField(CommonFields.self) {
                        switch _field {
                        case .name:
                            name = try structDeserializer.nextValue().deserialize(String.self)
                        case .unknown:
                            try structDeserializer.nextValue().skip()
                        }
                    }
                    try structDeserializer.finish()
                    guard let name else {
                        throw .dataCorrupted(message: "Missing required field 'name'")
                    }
                    return Config(name: name)
                }
            }
            """,
            macros: deserializableTestMacros
        )
    }

    @Test func lazyVarSkipped() {
        AssertMacroExpansion(
            """
            @CommonDeserializable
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
                enum CommonFields: StaticStringDeserializationField {
                    case name
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .name:
                            "name"
                        case .unknown:
                            fatalError()
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
                        switch UTF8SpanComparator(key) {
                        case "name":
                            .name
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension Cached: CommonDeserializable {
                static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Cached {
                    var structDeserializer = try deserializer.beginStruct()
                    var name: String?
                    while let _field = try structDeserializer.nextField(CommonFields.self) {
                        switch _field {
                        case .name:
                            name = try structDeserializer.nextValue().deserialize(String.self)
                        case .unknown:
                            try structDeserializer.nextValue().skip()
                        }
                    }
                    try structDeserializer.finish()
                    guard let name else {
                        throw .dataCorrupted(message: "Missing required field 'name'")
                    }
                    return Cached(name: name)
                }
            }
            """,
            macros: deserializableTestMacros
        )
    }

    @Test func emptyStruct() {
        AssertMacroExpansion(
            """
            @CommonDeserializable
            struct Empty {
            }
            """,
            expandedSource: """
            struct Empty {
            }

            extension Empty: CommonDeserializable {
                static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Empty {
                    let structDeserializer = try deserializer.beginStruct()
                    try structDeserializer.finish()
                    return Empty()
                }
            }
            """,
            macros: deserializableTestMacros
        )
    }

    @Test func errorOnNonStruct() {
        AssertMacroExpansion(
            """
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
                DiagnosticSpec(message: "@CommonDeserializable can only be applied to structs or enums", line: 1, column: 1)
            ],
            macros: deserializableTestMacros
        )
    }

    @Test func propertyWithoutTypeAnnotation() {
        AssertMacroExpansion(
            """
            @CommonDeserializable
            struct Bad {
                let name = "default"
            }
            """,
            expandedSource: """
            struct Bad {
                let name = "default"
            }
            """,
            diagnostics: [
                DiagnosticSpec(message: "@CommonDeserializable requires all stored properties to have explicit type annotations", line: 3, column: 9)
            ],
            macros: deserializableTestMacros
        )
    }

    @Test func defaultValue() {
        AssertMacroExpansion(
            """
            @CommonDeserializable
            struct Config {
                let name: String
                @DeserializationDefault("en") let locale: String
                @DeserializationDefault(0) let retryCount: Int
            }
            """,
            expandedSource: """
            struct Config {
                let name: String
                let locale: String
                let retryCount: Int
            }

            extension Config {
                enum CommonFields: StaticStringDeserializationField {
                    case name
                    case locale
                    case retryCount
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .name:
                            "name"
                        case .locale:
                            "locale"
                        case .retryCount:
                            "retryCount"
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
                        case "retryCount":
                            .retryCount
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension Config: CommonDeserializable {
                static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Config {
                    var structDeserializer = try deserializer.beginStruct()
                    var name: String?
                    var locale: String?
                    var retryCount: Int?
                    while let _field = try structDeserializer.nextField(CommonFields.self) {
                        switch _field {
                        case .name:
                            name = try structDeserializer.nextValue().deserialize(String.self)
                        case .locale:
                            locale = try structDeserializer.nextValue().deserialize(String.self)
                        case .retryCount:
                            retryCount = try structDeserializer.nextValue().deserialize(Int.self)
                        case .unknown:
                            try structDeserializer.nextValue().skip()
                        }
                    }
                    try structDeserializer.finish()
                    guard let name else {
                        throw .dataCorrupted(message: "Missing required field 'name'")
                    }
                    return Config(name: name, locale: locale ?? "en", retryCount: retryCount ?? 0)
                }
            }
            """,
            macros: deserializableTestMacros
        )
    }

    @Test func allDefaultValues() {
        AssertMacroExpansion(
            """
            @CommonDeserializable
            struct Defaults {
                @DeserializationDefault("hello") let greeting: String
                @DeserializationDefault(false) let verbose: Bool
            }
            """,
            expandedSource: """
            struct Defaults {
                let greeting: String
                let verbose: Bool
            }

            extension Defaults {
                enum CommonFields: StaticStringDeserializationField {
                    case greeting
                    case verbose
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .greeting:
                            "greeting"
                        case .verbose:
                            "verbose"
                        case .unknown:
                            fatalError()
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
                        switch UTF8SpanComparator(key) {
                        case "greeting":
                            .greeting
                        case "verbose":
                            .verbose
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension Defaults: CommonDeserializable {
                static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Defaults {
                    var structDeserializer = try deserializer.beginStruct()
                    var greeting: String?
                    var verbose: Bool?
                    while let _field = try structDeserializer.nextField(CommonFields.self) {
                        switch _field {
                        case .greeting:
                            greeting = try structDeserializer.nextValue().deserialize(String.self)
                        case .verbose:
                            verbose = try structDeserializer.nextValue().deserialize(Bool.self)
                        case .unknown:
                            try structDeserializer.nextValue().skip()
                        }
                    }
                    try structDeserializer.finish()
                    return Defaults(greeting: greeting ?? "hello", verbose: verbose ?? false)
                }
            }
            """,
            macros: deserializableTestMacros
        )
    }

    @Test func defaultWithSerializedName() {
        AssertMacroExpansion(
            """
            @CommonDeserializable
            struct Setting {
                @SerializedName("max_retries") @DeserializationDefault(3) let maxRetries: Int
            }
            """,
            expandedSource: """
            struct Setting {
                let maxRetries: Int
            }

            extension Setting {
                enum CommonFields: StaticStringDeserializationField {
                    case maxRetries
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .maxRetries:
                            "max_retries"
                        case .unknown:
                            fatalError()
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
                        switch UTF8SpanComparator(key) {
                        case "max_retries":
                            .maxRetries
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension Setting: CommonDeserializable {
                static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Setting {
                    var structDeserializer = try deserializer.beginStruct()
                    var maxRetries: Int?
                    while let _field = try structDeserializer.nextField(CommonFields.self) {
                        switch _field {
                        case .maxRetries:
                            maxRetries = try structDeserializer.nextValue().deserialize(Int.self)
                        case .unknown:
                            try structDeserializer.nextValue().skip()
                        }
                    }
                    try structDeserializer.finish()
                    return Setting(maxRetries: maxRetries ?? 3)
                }
            }
            """,
            macros: deserializableTestMacros
        )
    }

    @Test func defaultOnOptionalProperty() {
        AssertMacroExpansion(
            """
            @CommonDeserializable
            struct Prefs {
                @DeserializationDefault("en") let locale: String?
            }
            """,
            expandedSource: """
            struct Prefs {
                let locale: String?
            }

            extension Prefs {
                enum CommonFields: StaticStringDeserializationField {
                    case locale
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .locale:
                            "locale"
                        case .unknown:
                            fatalError()
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
                        switch UTF8SpanComparator(key) {
                        case "locale":
                            .locale
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension Prefs: CommonDeserializable {
                static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Prefs {
                    var structDeserializer = try deserializer.beginStruct()
                    var locale: String?
                    while let _field = try structDeserializer.nextField(CommonFields.self) {
                        switch _field {
                        case .locale:
                            locale = try structDeserializer.nextValue().deserialize(String?.self)
                        case .unknown:
                            try structDeserializer.nextValue().skip()
                        }
                    }
                    try structDeserializer.finish()
                    return Prefs(locale: locale ?? "en")
                }
            }
            """,
            macros: deserializableTestMacros
        )
    }

    @Test func defaultWithArbitraryExpression() {
        AssertMacroExpansion(
            """
            @CommonDeserializable
            struct WithExpr {
                @DeserializationDefault([]) let tags: [String]
            }
            """,
            expandedSource: """
            struct WithExpr {
                let tags: [String]
            }

            extension WithExpr {
                enum CommonFields: StaticStringDeserializationField {
                    case tags
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .tags:
                            "tags"
                        case .unknown:
                            fatalError()
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
                        switch UTF8SpanComparator(key) {
                        case "tags":
                            .tags
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension WithExpr: CommonDeserializable {
                static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> WithExpr {
                    var structDeserializer = try deserializer.beginStruct()
                    var tags: [String]?
                    while let _field = try structDeserializer.nextField(CommonFields.self) {
                        switch _field {
                        case .tags:
                            tags = try structDeserializer.nextValue().deserialize([String].self)
                        case .unknown:
                            try structDeserializer.nextValue().skip()
                        }
                    }
                    try structDeserializer.finish()
                    return WithExpr(tags: tags ?? [])
                }
            }
            """,
            macros: deserializableTestMacros
        )
    }

    @Test func aliasBasic() {
        AssertMacroExpansion(
            """
            @CommonDeserializable
            struct User {
                @DeserializationAlias("user_name") let userName: String
                let age: Int
            }
            """,
            expandedSource: """
            struct User {
                let userName: String
                let age: Int
            }

            extension User {
                enum CommonFields: StaticStringDeserializationField {
                    case userName
                    case age
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .userName:
                            "userName"
                        case .age:
                            "age"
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
                        case "age":
                            .age
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension User: CommonDeserializable {
                static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> User {
                    var structDeserializer = try deserializer.beginStruct()
                    var userName: String?
                    var age: Int?
                    while let _field = try structDeserializer.nextField(CommonFields.self) {
                        switch _field {
                        case .userName:
                            userName = try structDeserializer.nextValue().deserialize(String.self)
                        case .age:
                            age = try structDeserializer.nextValue().deserialize(Int.self)
                        case .unknown:
                            try structDeserializer.nextValue().skip()
                        }
                    }
                    try structDeserializer.finish()
                    guard let userName else {
                        throw .dataCorrupted(message: "Missing required field 'userName'")
                    }
                    guard let age else {
                        throw .dataCorrupted(message: "Missing required field 'age'")
                    }
                    return User(userName: userName, age: age)
                }
            }
            """,
            macros: deserializableTestMacros
        )
    }

    @Test func aliasCombinedWithSerializedName() {
        AssertMacroExpansion(
            """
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
                enum CommonFields: StaticStringDeserializationField {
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
            macros: deserializableTestMacros
        )
    }

    @Test func aliasMultiple() {
        AssertMacroExpansion(
            """
            @CommonDeserializable
            struct User {
                @DeserializationAlias("a", "b", "c") let name: String
            }
            """,
            expandedSource: """
            struct User {
                let name: String
            }

            extension User {
                enum CommonFields: StaticStringDeserializationField {
                    case name
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .name:
                            "name"
                        case .unknown:
                            fatalError()
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
                        switch UTF8SpanComparator(key) {
                        case "name":
                            .name
                        case "a":
                            .name
                        case "b":
                            .name
                        case "c":
                            .name
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension User: CommonDeserializable {
                static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> User {
                    var structDeserializer = try deserializer.beginStruct()
                    var name: String?
                    while let _field = try structDeserializer.nextField(CommonFields.self) {
                        switch _field {
                        case .name:
                            name = try structDeserializer.nextValue().deserialize(String.self)
                        case .unknown:
                            try structDeserializer.nextValue().skip()
                        }
                    }
                    try structDeserializer.finish()
                    guard let name else {
                        throw .dataCorrupted(message: "Missing required field 'name'")
                    }
                    return User(name: name)
                }
            }
            """,
            macros: deserializableTestMacros
        )
    }

    @Test func publicStructEmitsPublicMembers() {
        AssertMacroExpansion(
            """
            @CommonDeserializable
            public struct Person {
                public let name: String
            }
            """,
            expandedSource: """
            public struct Person {
                public let name: String
            }

            extension Person {
                enum CommonFields: StaticStringDeserializationField {
                    case name
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .name:
                            "name"
                        case .unknown:
                            fatalError()
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
                        switch UTF8SpanComparator(key) {
                        case "name":
                            .name
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension Person: CommonDeserializable {
                public static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Person {
                    var structDeserializer = try deserializer.beginStruct()
                    var name: String?
                    while let _field = try structDeserializer.nextField(CommonFields.self) {
                        switch _field {
                        case .name:
                            name = try structDeserializer.nextValue().deserialize(String.self)
                        case .unknown:
                            try structDeserializer.nextValue().skip()
                        }
                    }
                    try structDeserializer.finish()
                    guard let name else {
                        throw .dataCorrupted(message: "Missing required field 'name'")
                    }
                    return Person(name: name)
                }
            }
            """,
            macros: deserializableTestMacros
        )
    }

    // MARK: - Enum Tests

    @Test func enumNoAssociatedValues() {
        AssertMacroExpansion(
            """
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
                enum CommonFields: StaticStringDeserializationField {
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
            macros: deserializableTestMacros
        )
    }

    @Test func enumWithAssociatedValues() {
        AssertMacroExpansion(
            """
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
                enum CommonFields: StaticStringDeserializationField {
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

                    enum CircleFields: StaticStringDeserializationField {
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
            macros: deserializableTestMacros
        )
    }

    @Test func enumWithUnlabeledAssociatedValues() {
        AssertMacroExpansion(
            """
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
                enum CommonFields: StaticStringDeserializationField {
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

                    enum SingleFields: StaticStringDeserializationField {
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

                    enum PairFields: StaticStringDeserializationField {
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
            macros: deserializableTestMacros
        )
    }

    @Test func enumWithCustomSerializedName() {
        AssertMacroExpansion(
            """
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
                enum CommonFields: StaticStringDeserializationField {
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
            macros: deserializableTestMacros
        )
    }

    @Test func enumWithDeserializableAlias() {
        AssertMacroExpansion(
            """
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
                enum CommonFields: StaticStringDeserializationField {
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
            macros: deserializableTestMacros
        )
    }
}

private let deserializableTestMacros: [String: Macro.Type] = [
    "CommonDeserializable": CommonDeserializableMacro.self,
    "SerializedName": SerializedNameMacro.self,
    "DeserializationDefault": DeserializationDefaultMacro.self,
    "DeserializationAlias": DeserializationAliasMacro.self,
]
