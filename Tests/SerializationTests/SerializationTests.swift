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

protocol CommonTopLevelSerializer: ~Copyable {
    func serialize(_ value: borrowing some CommonSerializable & ~Copyable) throws(SerializationError) -> Data
}

protocol JSONTopLevelSerializer: ~Copyable {
    func serialize(_ value: borrowing some JSONSerializable & ~Copyable) throws(SerializationError) -> Data
}

protocol CommonTopLevelDeserializer: ~Copyable {
    func deserialize<T: CommonDeserializable>(_ type: T.Type, from data: Data) throws(DeserializationError) -> T
}

protocol JSONTopLevelDeserializer: ~Copyable {
    func deserialize<T: JSONDeserializable>(_ type: T.Type, from data: Data) throws(DeserializationError) -> T
}

extension JSONSerializer: CommonTopLevelSerializer { }
extension JSONSerializer: JSONTopLevelSerializer { }
extension JSONDeserializer: CommonTopLevelDeserializer { }
extension JSONDeserializer: JSONTopLevelDeserializer { }


struct SerializationTests {
    @Test func arbitraryPrecisionNumbers() throws {
        let data = Data("1234567890.000000000000000001e9999999999999999".utf8)
        struct Test: JSONDeserializable {
            let numberStr: String

            static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Test {
                let number = try deserializer.deserializeNumber()
                return .init(numberStr: number.extendedPrecisionRepresentation)
            }
        }
        
        let deserializer = JSONDeserializer()
        let result = try deserializer.deserialize(Test.self, from: data)
        #expect(result.numberStr == "1234567890.000000000000000001e9999999999999999")
    }
    
    @Test func dataDeserialization() throws {
        let json = Data("[0, 1, 2, 3]".utf8)
        let deserializer = JSONDeserializer()
        let data = try deserializer.deserialize(Data.self, from: json)
        #expect(data == Data([0, 1, 2, 3]))
    }
     
    @Test func embeddedRoundTrip() throws {
        let json = Data("""
            {
                "name": "John",
                "address": { "city": "Cupertino", "state": "CA" }
            }
            """.utf8)
        
        struct Person: JSONDeserializable, Equatable {
            let name: String
            let address: Address
            
            enum Fields: Int, JSONOptimizedDeserializationField, SerializationField {
                case name
                case address
                
                static func field(for key: UTF8Span) throws(DeserializationError) -> Self {
                    switch UTF8SpanComparator(key) {
                    case "name": .name
                    case "address": .address
                    default: throw .unknownKey(key)
                    }
                }
                
                @inline(__always)
                var staticString: StaticString {
                    switch self {
                    case .name: "name"
                    case .address: "address"
                    }
                }
            }
            
            struct Address: Decodable, Equatable {
                let city: String
                let state: String
            }
            
            static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Person {
                try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var name: String?
                    var address: Address?
                    
                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "name": 
                            name = try valueDeserializer.deserialize(String.self)
                        case "address": 
                            address = try valueDeserializer.deserialize(Address.self)
                        default: 
                            break // Skip unknown keys
                        }
                        return false
                    }
                    
                    guard let name, let address else {
                        throw .dataCorrupted(message: "Missing required fields")
                    }
                    return Person(name: name, address: address)
                }
            }
        }
        
        let deserializer = JSONDeserializer()
        let person = try deserializer.deserialize(Person.self, from: json)
        
        let expected = Person(
            name: "John", 
            address: .init(city: "Cupertino", state: "CA")
        )
        #expect(person == expected)
    }
    
    @Test func standardDeserializableInteroperability() throws {
        let json = Data("""
            {
                "title": "My Blog Post",
                "author": { "name": "Alice", "email": "alice@example.com" },
                "metadata": { "wordCount": 1500, "readTime": 5 },
                "comments": [
                    { "author": "Bob", "text": "Great post!" },
                    { "author": "Charlie", "text": "Very helpful, thanks!" }
                ]
            }
            """.utf8)
        
        // Standard Decodable types that don't conform to CommonDeserializable
        struct Author: Decodable, Equatable {
            let name: String
            let email: String
        }
        
        struct Metadata: Decodable, Equatable {
            let wordCount: Int
            let readTime: Int
        }
        
        struct Comment: Decodable, Equatable {
            let author: String
            let text: String
        }
        
        // A CommonDeserializable type that contains standard Decodable types
        struct BlogPost: CommonDeserializable, Equatable {
            let title: String
            let author: Author
            let metadata: Metadata
            let comments: [Comment]
            
            static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> BlogPost {
                try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var title: String?
                    var author: Author?
                    var metadata: Metadata?
                    var comments: [Comment]?
                    
                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "title":
                            title = try valueDeserializer.deserialize(String.self)
                        case "author":
                            // This should use our new deserialize<D: Decodable> method!
                            author = try valueDeserializer.deserialize(Author.self)
                        case "metadata":
                            // This should use our new deserialize<D: Decodable> method!
                            metadata = try valueDeserializer.deserialize(Metadata.self)
                        case "comments":
                            // This should use our new deserialize<D: Decodable> method for the array elements!
                            comments = try valueDeserializer.deserialize([Comment].self)
                        default:
                            break // Skip unknown keys
                        }
                        return false
                    }
                    
                    guard let title, let author, let metadata, let comments else {
                        throw .dataCorrupted(message: "Missing required fields")
                    }
                    return BlogPost(title: title, author: author, metadata: metadata, comments: comments)
                }
            }
        }
        
        let deserializer = JSONDeserializer()
        let blogPost = try deserializer.deserialize(BlogPost.self, from: json)
        
        let expectedPost = BlogPost(
            title: "My Blog Post",
            author: Author(name: "Alice", email: "alice@example.com"),
            metadata: Metadata(wordCount: 1500, readTime: 5),
            comments: [
                Comment(author: "Bob", text: "Great post!"),
                Comment(author: "Charlie", text: "Very helpful, thanks!")
            ]
        )
        
        #expect(blogPost == expectedPost)
    }
    
    @Test func standardDeserializableWithPrimitives() throws {
        let json = Data("""
            {
                "user": { "id": 42, "active": true },
                "scores": [98.5, 87.2, 92.1],
                "settings": { "notifications": true, "theme": "dark" }
            }
            """.utf8)
        
        // Standard Decodable types with various primitive types
        struct User: Decodable, Equatable {
            let id: Int
            let active: Bool
        }
        
        struct Settings: Decodable, Equatable {
            let notifications: Bool
            let theme: String
        }
        
        struct Report: CommonDeserializable, Equatable {
            let user: User
            let scores: [Double]
            let settings: Settings
            
            static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Report {
                try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var user: User?
                    var scores: [Double]?
                    var settings: Settings?
                    
                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "user":
                            user = try valueDeserializer.deserialize(User.self)
                        case "scores":
                            scores = try valueDeserializer.deserialize([Double].self)
                        case "settings":
                            settings = try valueDeserializer.deserialize(Settings.self)
                        default:
                            break
                        }
                        return false
                    }
                    
                    guard let user, let scores, let settings else {
                        throw .dataCorrupted(message: "Missing required fields")
                    }
                    return Report(user: user, scores: scores, settings: settings)
                }
            }
        }
        
        let deserializer = JSONDeserializer()
        let report = try deserializer.deserialize(Report.self, from: json)
        
        let expectedReport = Report(
            user: User(id: 42, active: true),
            scores: [98.5, 87.2, 92.1],
            settings: Settings(notifications: true, theme: "dark")
        )
        
        #expect(report == expectedReport)
    }
    
    @Test func testFlatten() throws {
        /*
         @Codable
         struct Person {
             let name: String
             
             @SerializationDirective(.flatten)
             let address: Address
             
             @Codable
             struct Address {
                 let city: String
                 let state: String
             }
         }
         => { "name" : "Joe", "city" : "Cupertino", "state": "CA" }
         */
        struct Person: JSONDeserializable, Equatable {
            let name: String
            let address: Address
            
            struct Address: JSONDeserializable, Equatable {
                let city: String
                let state: String
                
                static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Address {
                    try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                        var city: String?
                        var state: String?
                        
                        try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                            switch key {
                            case "city": city = try valueDeserializer.deserialize(String.self)
                            case "state": state = try valueDeserializer.deserialize(String.self)
                            default: return // SKip unknown.
                            }
                        }
                        guard let city, let state else { throw .dataCorrupted(message: "Missing required fields") }
                        return Person.Address(city: city, state: state)
                    }
                }
            }
                        
            static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Person {
                try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    let requiredFields = 1
                    var requiredFieldsSeen = 0
                    
                    var name: String?
                    var intermediateStorage = structDeserializer.prepareIntermediateValueStorage()

                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "name":
                            name = try valueDeserializer.deserialize(String.self)
                            requiredFieldsSeen += 1
                        default:
                            intermediateStorage.append((key: key, value: try valueDeserializer.deserializeJSONPrimitive()))
                        }
                        // Stop if we've parsed only the fields needed for this type.
                        return requiredFieldsSeen == requiredFields && intermediateStorage.isEmpty
                    }
                    guard let name else { throw .dataCorrupted(message: "Missing 'name' field") }
                    
                    let address: Address
                    if requiredFields == requiredFieldsSeen, intermediateStorage.isEmpty {
                        address = try structDeserializer.remainingFieldsDeserializer().deserialize(Address.self)
                    } else {
                        var deserializer = JSONPrimitiveDeserializer(keysAndValues: intermediateStorage, structurePath: structDeserializer.structurePath)
                        address = try deserializer.deserialize(Address.self)
                    }
                    
                    return Person(name: name, address: address)
                }
            }
        }
        
        let json = Data("""
            { "name" : "Joe", "city" : "Cupertino", "state": "CA" }
            """.utf8)
        let deserializer = JSONDeserializer()
        let result = try deserializer.deserialize(Person.self, from: json)
        
        let expectation = Person(name: "Joe", address: .init(city: "Cupertino", state: "CA"))
        #expect(result == expectation)
                
        let json_outOfOrder = Data("""
            { "city" : "Cupertino", "state": "CA", "name" : "Joe" }
            """.utf8)
        let result_outOfOrder = try deserializer.deserialize(Person.self, from: json_outOfOrder)
        #expect(result_outOfOrder == expectation)
    }
    
    // TODO: Update with New CommonDeserializable conformance.
    @Test func testEnums() throws {
        enum Tests: Codable, JSONDeserializable/*, CommonDeserializable*/, Equatable {
            case allUntagged(Int, Int, Int)
            case someTagged(first: Int, Int, Int)
            case allTagged(first: Int, second: Int, third: Int)
            case singleUntagged(Int)
            
            enum AllUntaggedFields: Int, JSONOptimizedDeserializationField {
                case _0 = 0
                case _1
                case _2
                
                static func field(for key: UTF8Span) throws(DeserializationError) -> Self {
                    switch UTF8SpanComparator(key) {
                    case "_0": ._0
                    case "_1": ._1
                    case "_2": ._2
                    default: throw .unknownKey(key)
                    }
                }
                
                @inline(__always)
                var staticString: StaticString {
                    switch self {
                    case ._0: "_0"
                    case ._1: "_1"
                    case ._2: "_2"
                    }
                }
            }
            
            enum SomeTaggedFields: Int, JSONOptimizedDeserializationField {
                case first = 0
                case _1
                case _2
                
                static func field(for key: UTF8Span) throws(DeserializationError) -> Self {
                    switch UTF8SpanComparator(key) {
                    case "first": .first
                    case "_1": ._1
                    case "_2": ._2
                    default: throw .unknownKey(key)
                    }
                }
                
                @inline(__always)
                var staticString: StaticString {
                    switch self {
                    case .first: "first"
                    case ._1: "_1"
                    case ._2: "_2"
                    }
                }
            }
            
            enum AllTaggedFields: Int, JSONOptimizedDeserializationField {
                case first = 0
                case second
                case third
                
                static func field(for key: UTF8Span) throws(DeserializationError) -> Self {
                    switch UTF8SpanComparator(key) {
                    case "first": .first
                    case "second": .second
                    case "third": .third
                    default: throw .unknownKey(key)
                    }
                }
                
                @inline(__always)
                var staticString: StaticString {
                    switch self {
                    case .first: "first"
                    case .second: "second"
                    case .third: "third"
                    }
                }
            }
            
            enum SingleUntaggedFields: Int, JSONOptimizedDeserializationField {
                case _0 = 0
                
                static func field(for key: UTF8Span) throws(DeserializationError) -> Self {
                    switch UTF8SpanComparator(key) {
                    case "_0": ._0
                    default: throw .unknownKey(key)
                    }
                }
                
                @inline(__always)
                var staticString: StaticString {
                    switch self {
                    case ._0: "_0"
                    }
                }
            }
            
            enum Fields: Int, JSONOptimizedDeserializationField, SerializationField {
                case allUntagged
                case someTagged
                case allTagged
                case singleUntagged
                
                static func field(for key: UTF8Span) throws(DeserializationError) -> Self {
                    switch UTF8SpanComparator(key) {
                    case "allUntagged": .allUntagged
                    case "someTagged": .someTagged
                    case "allTagged": .allTagged
                    case "singleUntagged": .singleUntagged
                    default: throw .unknownKey(key)
                    }
                }
                
                @inline(__always)
                var staticString: StaticString {
                    switch self {
                    case .allUntagged: "allUntagged"
                    case .someTagged: "someTagged"
                    case .allTagged: "allTagged"
                    case .singleUntagged: "singleUntagged"
                    }
                }
            }
            
            static func deserializeAllUntagged(from deserializer: inout some JSONDictionaryDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Tests {
                var _0: Int?
                var _1: Int?
                var _2: Int?
                var key: AllUntaggedFields?
                try deserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                    key = try fieldDeserializer.deserialize(AllUntaggedFields.self)
                } andValue: { valueDeserializer throws(DeserializationError) in
                    switch key! {
                    case ._0: _0 = try valueDeserializer.deserialize(Int.self)
                    case ._1: _1 = try valueDeserializer.deserialize(Int.self)
                    case ._2: _2 = try valueDeserializer.deserialize(Int.self)
                    }
                }
                guard let _0, let _1, let _2 else {
                    throw .dataCorrupted(message: "Missing required fields")
                }
                return .allUntagged(_0, _1, _2)
            }
            
            static func deserializeSomeTagged(from deserializer: inout some JSONDictionaryDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Tests {
                var first: Int?
                var _1: Int?
                var _2: Int?
                var key: SomeTaggedFields?
                try deserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                    key = try fieldDeserializer.deserialize(SomeTaggedFields.self)
                } andValue: { valueDeserializer throws(DeserializationError) in
                    switch key! {
                    case .first: first = try valueDeserializer.deserialize(Int.self)
                    case ._1: _1 = try valueDeserializer.deserialize(Int.self)
                    case ._2: _2 = try valueDeserializer.deserialize(Int.self)
                    }
                }
                guard let first, let _1, let _2 else {
                    throw .dataCorrupted(message: "Missing required fields")
                }
                return .someTagged(first: first, _1, _2)
            }
            
            static func deserializeAllTagged(from deserializer: inout some JSONDictionaryDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Tests {
                var first: Int?
                var second: Int?
                var third: Int?
                var key: AllTaggedFields?
                try deserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                    key = try fieldDeserializer.deserialize(AllTaggedFields.self)
                } andValue: { valueDeserializer throws(DeserializationError) in
                    switch key! {
                    case .first: first = try valueDeserializer.deserialize(Int.self)
                    case .second: second = try valueDeserializer.deserialize(Int.self)
                    case .third: third = try valueDeserializer.deserialize(Int.self)
                    }
                }
                guard let first, let second, let third else {
                    throw .dataCorrupted(message: "Missing required fields")
                }
                return .allTagged(first: first, second: second, third: third)
            }
            
            static func deserializeSingleUntagged(from deserializer: inout some JSONDictionaryDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> Tests {
                var _0: Int?
                var key: SingleUntaggedFields?
                try deserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                    key = try fieldDeserializer.deserialize(SingleUntaggedFields.self)
                } andValue: { valueDeserializer throws(DeserializationError) in
                    switch key! {
                    case ._0: _0 = try valueDeserializer.deserialize(Int.self)
                    }
                }
                guard let _0 else {
                    throw .dataCorrupted(message: "Missing required fields")
                }
                return .singleUntagged(_0)
            }
            
            static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Tests {
                var _serializationField: Fields?
                return try deserializer.deserializeEnumCase { fieldDeserializer throws(DeserializationError) in
                    _serializationField = try fieldDeserializer.deserialize(Fields.self)
                } associatedValues: { valuesDeserializer throws(DeserializationError) in
                    return switch _serializationField! {
                    case .allUntagged: try deserializeAllUntagged(from: &valuesDeserializer)
                    case .someTagged: try deserializeSomeTagged(from: &valuesDeserializer)
                    case .allTagged: try deserializeAllTagged(from: &valuesDeserializer)
                    case .singleUntagged: try deserializeSingleUntagged(from: &valuesDeserializer)
                    }
                }
            }
        }
        
        let tests = [
            Tests.allUntagged(1, 2, 3),
            Tests.someTagged(first: 1, 2, 3),
            Tests.allTagged(first: 1, second: 2, third: 3),
            Tests.singleUntagged(42),
        ]
        
        let enc = JSONEncoder()
        let result = try enc.encode(tests)
        
        let deserializer = JSONDeserializer()
        let deserialized = try deserializer.deserialize([Tests].self, from: result)
        #expect(deserialized == tests)
        
        // TODO: Exercise the CommonDeserializable implementation.
        let commonDeserialized = try deserializer.deserialize([Tests].self, from: result)
        #expect(commonDeserialized == tests)
        
        enum NoAssociatedType: Codable, JSONDeserializable, Equatable {
            case one
            case two
            case three
            
            enum Fields: Int, JSONOptimizedDeserializationField {
                case one
                case two
                case three
                
                static func field(for key: UTF8Span) throws(DeserializationError) -> Self {
                    switch UTF8SpanComparator(key) {
                    case "one": .one
                    case "two": .two
                    case "three": .three
                    default: throw .unknownKey(key)
                    }
                }
                
                @inline(__always)
                var staticString: StaticString {
                    switch self {
                    case .one: "one"
                    case .two: "two"
                    case .three: "three"
                    }
                }
            }
            
            static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> NoAssociatedType {
                var _serializationField: Fields?
                return try deserializer.deserializeEnumCase { fieldDeserializer throws(DeserializationError) in
                    _serializationField = try fieldDeserializer.deserialize(Fields.self)
                } associatedValues: { valuesDeserializer throws(DeserializationError) in
                    return switch _serializationField! {
                    case .one: .one
                    case .two: .two
                    case .three: .three
                    }
                }
            }
        }
        let tests2 = [NoAssociatedType.one, NoAssociatedType.two, NoAssociatedType.three]
        let result2 = try enc.encode(tests2)
        #expect(String(data: result2, encoding: .utf8)! == #"[{"one":{}},{"two":{}},{"three":{}}]"#)
        
        enum NoAssociatedType_String: String, Codable, JSONSerializable, JSONDeserializable {
            case one
            case two
            case three
        }
        let result3 = try enc.encode([NoAssociatedType_String.one])
        #expect(String(data: result3, encoding: .utf8)! == #"["one"]"#)
        
        enum NoAssociatedType_Int: Int, Codable, JSONSerializable, JSONDeserializable {
            case one = 1
            case two
            case three
        }
        let result4 = try enc.encode([NoAssociatedType_Int.one])
        #expect(String(data: result4, encoding: .utf8)! == #"[1]"#)
    }
    
    @Test func testInternallyTaggedEnum() throws {
        /*
         @Codable
         @SerializationDirective(.internallyTagged(key: "case"))
         enum InternallyTagged {
         case foo(label: String)
         }
         */
        
        enum InternallyTagged: JSONDeserializable, Equatable {
            case foo(label: String)
            case bar(other: String)
            
            static func deserializeFoo(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> InternallyTagged {
                try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var label: String?
                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        guard key == "label" else { throw .unknownKey(key.utf8Span) }
                        label = try valueDeserializer.deserialize(String.self)
                        return ()
                    }
                    guard let label else { throw .dataCorrupted(message: "Missing enum associated values") }
                    return .foo(label: label)
                }
            }
            
            static func deserializeBar(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> InternallyTagged {
                try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var other: String?
                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        guard key == "other" else { throw .unknownKey(key.utf8Span) }
                        other = try valueDeserializer.deserialize(String.self)
                        return ()
                    }
                    guard let other else { throw .dataCorrupted(message: "Missing enum associated values") }
                    return .bar(other: other)
                }
            }
            
            static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> InternallyTagged {
                try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var deserializedCase: String?
                    var contents = structDeserializer.prepareIntermediateValueStorage()
                    
                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "case":
                            deserializedCase = try valueDeserializer.deserialize(String.self)
                            return contents.isEmpty // If it's empty, then we can reuse the deserializer.
                        default:
                            contents.append((key: key, value: try valueDeserializer.deserializeJSONPrimitive()))
                            return false // Keep going.
                        }
                    }
                    guard let deserializedCase else {
                        throw .dataCorrupted(message: "Missing enum case")
                    }
                    let unknownError = DeserializationError.unknownKey(deserializedCase.utf8Span)
                    // TODO: It'd be nice to figure out how to encapsulate this.
                    if contents.isEmpty {
                        let wrappingDeserializer = try structDeserializer.remainingFieldsDeserializer()
                        switch deserializedCase {
                        case "foo":
                            return try deserializeFoo(from: wrappingDeserializer)
                        case "bar":
                            return try deserializeBar(from: wrappingDeserializer)
                        default:
                            throw unknownError
                        }
                    } else {
                        var valueDeserializer = JSONPrimitiveDeserializer(keysAndValues: contents, structurePath: structDeserializer.structurePath)
                        switch deserializedCase {
                        case "foo":
                            return try deserializeFoo(from: valueDeserializer)
                        case "bar":
                            return try deserializeBar(from: valueDeserializer)
                        default:
                            throw unknownError
                        }
                    }
                }
            }
        }
        let expected = [InternallyTagged.foo(label: "hello"), .bar(other: "42")]
        
        let json_inOrder = Data("""
[ { "case" : "foo", "label" : "hello" }, { "case" : "bar", "other" : "42" } ]
""".utf8)
        let deserializer = JSONDeserializer()
        let inOrder = try deserializer.deserialize([InternallyTagged].self, from: json_inOrder)
        #expect(inOrder == expected)
        
        let json_outOfOrder = Data("""
[ { "label" : "hello", "case" : "foo" }, { "other" : "42", "case" : "bar" } ]
""".utf8)
        let outOfOrder = try deserializer.deserialize([InternallyTagged].self, from: json_outOfOrder)
        #expect(outOfOrder == expected)
    }
    
    struct Person: JSONSerializable, JSONDeserializable, Equatable {
        let name: String
        let address: Address
        
        struct Address: Codable, Equatable {
            let city: String
            let state: String
            let zip: Int
        }
        
        func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
            try serializer.serializeStruct(fieldCount: 2) { structSerializer throws(SerializationError) in
                try structSerializer.serialize(key: "name", value: name)
                try structSerializer.serialize(key: "address", value: address)
            }
        }
        
        static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Person {
            try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                var name: String?
                var address: Address?
                
                try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                    switch key {
                    case "name":
                        name = try valueDeserializer.deserialize(String.self)
                    case "address":
                        address = try valueDeserializer.deserialize(Address.self)
                    default:
                        throw .unknownKey(key.utf8Span)
                    }
                }
                
                guard let name, let address else {
                    throw .dataCorrupted(message: "Missing required fields")
                }
                return Person(name: name, address: address)
            }
        }
    }
        
    @Test func testEmbeddedSerializableForJSON() throws {
        let testValue = Person(
            name: "John",
            address: .init(city: "Cupertino", state: "CA", zip: 95014)
        )
        
        let data = try JSONSerializer().serialize(testValue)
        let redeserialized = try JSONDeserializer().deserialize(Person.self, from: data)
        #expect(testValue == redeserialized)
    }
    
    @Test func testEmbeddedSerializableForCommon() throws {
        struct PersonCommon: CommonSerializable, CommonDeserializable, Equatable {
            let name: String
            let address: Address
            
            struct Address: Codable, Equatable {
                let city: String
                let state: String
                let zip: Int
            }
            
            func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeDictionary(pairCount: 2) { dictSerializer throws(SerializationError) in
                    try dictSerializer.serialize(key: "name", value: name)
                    try dictSerializer.serialize(key: "address", value: address)
                }
            }
            
            static func deserialize(from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> PersonCommon {
                try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var name: String?
                    var address: Address?
                    
                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "name":
                            name = try valueDeserializer.deserialize(String.self)
                        case "address":
                            address = try valueDeserializer.deserialize(Address.self)
                        default:
                            break // Skip unknown keys
                        }
                        return false
                    }
                    
                    guard let name, let address else {
                        throw .dataCorrupted(message: "Missing required fields")
                    }
                    return PersonCommon(name: name, address: address)
                }
            }
        }
        
        let testValue = PersonCommon(
            name: "John",
            address: .init(city: "Cupertino", state: "CA", zip: 95014)
        )
        
        let data = try JSONSerializer().serialize(testValue)
        let redeserialized = try JSONDeserializer().deserialize(PersonCommon.self, from: data)
        #expect(testValue == redeserialized)
    }
    
    @Test func testSerializeEnums() throws {
        enum Tests: JSONSerializable, Decodable, Equatable {
            enum CaseDeserializationFields: Int, JSONOptimizedSerializationField {
                case allUntagged
                case someTagged
                case allTagged
                case singleUntagged
                
                var staticString: StaticString {
                    switch self {
                    case .allUntagged: "allUntagged"
                    case .someTagged: "someTagged"
                    case .allTagged: "allTagged"
                    case .singleUntagged: "singleUntagged"
                    }
                }
            }
            enum DeserializationFields_allUntagged: Int, JSONOptimizedSerializationField {
                case _0
                case _1
                case _2

                var staticString: StaticString {
                    switch self {
                    case ._0: "_0"
                    case ._1: "_1"
                    case ._2: "_2"
                    }
                }
            }
            enum DeserializationFields_someTagged: Int, JSONOptimizedSerializationField {
                case first
                case _1
                case _2

                var staticString: StaticString {
                    switch self {
                    case .first: "first"
                    case ._1: "_1"
                    case ._2: "_2"
                    }
                }
            }
            enum DeserializationFields_allTagged: Int, JSONOptimizedSerializationField {
                case first
                case second
                case third

                var staticString: StaticString {
                    switch self {
                    case .first: "first"
                    case .second: "second"
                    case .third: "third"
                    }
                }
            }
            enum DeserializationFields_singleUntagged: Int, JSONOptimizedSerializationField {
                case _0
                var staticString: StaticString { "_0" }
            }
            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                switch self {
                case .allUntagged(let _0, let _1, let _2):
                    // TODO: Bring back the ability to serialize the field directly?
                    try serializer.serializeEnumCase(CaseDeserializationFields.allUntagged, associatedValueCount: 3) { valueSerializer throws(SerializationError) in
                        try valueSerializer.serialize(field: DeserializationFields_allUntagged._0, value: _0)
                        try valueSerializer.serialize(field: DeserializationFields_allUntagged._1, value: _1)
                        try valueSerializer.serialize(field: DeserializationFields_allUntagged._2, value: _2)
                    }
                case .someTagged(let first, let _1, let _2):
                    try serializer.serializeEnumCase(CaseDeserializationFields.someTagged, associatedValueCount: 3) { valueSerializer throws(SerializationError) in
                        try valueSerializer.serialize(field: DeserializationFields_someTagged.first, value: first)
                        try valueSerializer.serialize(field: DeserializationFields_someTagged._1, value: _1)
                        try valueSerializer.serialize(field: DeserializationFields_someTagged._2, value: _2)
                    }
                case .allTagged(let first, let second, let third):
                    try serializer.serializeEnumCase(CaseDeserializationFields.allTagged, associatedValueCount: 3) { valueSerializer throws(SerializationError) in
                        try valueSerializer.serialize(field: DeserializationFields_allTagged.first, value: first)
                        try valueSerializer.serialize(field: DeserializationFields_allTagged.second, value: second)
                        try valueSerializer.serialize(field: DeserializationFields_allTagged.third, value: third)
                    }
                case .singleUntagged(let _0):
                    try serializer.serializeEnumCase(CaseDeserializationFields.singleUntagged, associatedValueCount: 1) { valueSerializer throws(SerializationError) in
                        try valueSerializer.serialize(field: DeserializationFields_singleUntagged._0, value: _0)
                    }
                }
            }
            
            case allUntagged(Int, Int, Int)
            case someTagged(first: Int, Int, Int)
            case allTagged(first: Int, second: Int, third: Int)
            case singleUntagged(Int)
        }
        
        let tests = [
            Tests.allUntagged(1, 2, 3),
            Tests.someTagged(first: 1, 2, 3),
            Tests.allTagged(first: 1, second: 2, third: 3),
            Tests.singleUntagged(42),
        ]
        
        let serializer = JSONSerializer()
        let data = try serializer.serialize(tests)
        
        let deserialized = try JSONDecoder().decode([Tests].self, from: data)
        #expect(deserialized == tests)
    }
    
    @Test func testIntegerKeyDictionary() throws {
        let dict = [42:42]
        let expected = """
        {"42":42}
        """
        
        let serialized = try JSONSerializer().serialize(dict)
        #expect(expected == String(data: serialized, encoding: .utf8)!)
        
        let deserialized = try JSONDeserializer().deserialize([Int:Int].self, from: serialized)
        #expect(dict == deserialized)
    }
    
    @Test func testSerializationStringKeyRepresentableDictionary() throws {
        enum Foo: SerializationStringKeyRepresentable, Equatable {
            case foo
            
            struct KeyDeserializationVisitor: DeserializationStringVisitor {
                typealias DeserializedValue = Foo
                func visitUTF8Bytes(_ span: UTF8Span) throws(DeserializationError) -> Foo {
                    #expect(String(copying: span) == "foo")
                    return .foo
                }
            }
            
            static var serializationStringKeyVisitor: KeyDeserializationVisitor { .init() }
            
            func withSerializationStringUTF8Span<R, E>(_ body: (UTF8Span) throws(E) -> R) throws(E) -> R where E : Error {
                try body("foo".utf8Span)
            }
        }
        
        let dict = [Foo.foo:42]
        let expected = """
        {"foo":42}
        """
        
        let serialized = try JSONSerializer().serialize(dict)
        #expect(expected == String(data: serialized, encoding: .utf8)!)
        
        let deserialized = try JSONDeserializer().deserialize([Foo:Int].self, from: serialized)
        #expect(dict == deserialized)
    }
    
    @Test func testJSONPrimitiveNumber() throws {
        let deserializer = JSONDeserializer()
        
        // Test positive integer
        let positiveInt = Data("42".utf8)
        let positiveValue = try deserializer.deserialize(JSONPrimitive.self, from: positiveInt)
        guard case .number(let positiveNumber) = positiveValue else {
            Issue.record("Expected number")
            return
        }
        #expect(try positiveNumber[Int64.self] == 42)
        #expect(try positiveNumber[UInt64.self] == 42)
        #expect(try positiveNumber[Int.self] == 42)
        #expect(try positiveNumber[Double.self] == 42.0)
        #expect(positiveNumber.extendedPrecisionRepresentation == "42")
        
        // Test negative integer
        let negativeInt = Data("-42".utf8)
        let negativeValue = try deserializer.deserialize(JSONPrimitive.self, from: negativeInt)
        guard case .number(let negativeNumber) = negativeValue else {
            Issue.record("Expected number")
            return
        }
        #expect(try negativeNumber[Int64.self] == -42)
        #expect(try negativeNumber[Int.self] == -42)
        #expect(try negativeNumber[Double.self] == -42.0)
        #expect(negativeNumber.extendedPrecisionRepresentation == "-42")
        
        // Test Int64.max
        let int64Max = Data("9223372036854775807".utf8)
        let int64MaxValue = try deserializer.deserialize(JSONPrimitive.self, from: int64Max)
        guard case .number(let int64MaxNumber) = int64MaxValue else {
            Issue.record("Expected number")
            return
        }
        #expect(try int64MaxNumber[Int64.self] == Int64.max)
        #expect(try int64MaxNumber[UInt64.self] == UInt64(Int64.max))
        #expect(int64MaxNumber.extendedPrecisionRepresentation == "9223372036854775807")
        
        // Test Int64.min
        let int64Min = Data("-9223372036854775808".utf8)
        let int64MinValue = try deserializer.deserialize(JSONPrimitive.self, from: int64Min)
        guard case .number(let int64MinNumber) = int64MinValue else {
            Issue.record("Expected number")
            return
        }
        #expect(try int64MinNumber[Int64.self] == Int64.min)
        #expect(int64MinNumber.extendedPrecisionRepresentation == "-9223372036854775808")
        
        // Test UInt64.max
        let uint64Max = Data("18446744073709551615".utf8)
        let uint64MaxValue = try deserializer.deserialize(JSONPrimitive.self, from: uint64Max)
        guard case .number(let uint64MaxNumber) = uint64MaxValue else {
            Issue.record("Expected number")
            return
        }
        #expect(try uint64MaxNumber[UInt64.self] == UInt64.max)
        #expect(uint64MaxNumber.extendedPrecisionRepresentation == "18446744073709551615")
        
        // Test floating point (with space workaround for EOF issue)
        let floatingPoint = Data("3.14159 ".utf8)
        let floatingValue = try deserializer.deserialize(JSONPrimitive.self, from: floatingPoint)
        guard case .number(let floatingNumber) = floatingValue else {
            Issue.record("Expected number")
            return
        }
        let floatValue = try floatingNumber[Double.self]
        #expect(abs(floatValue - 3.14159) < 0.00001)
        #expect(floatingNumber.extendedPrecisionRepresentation == "3.14159")
        
        // Test zero
        let zero = Data("0".utf8)
        let zeroValue = try deserializer.deserialize(JSONPrimitive.self, from: zero)
        guard case .number(let zeroNumber) = zeroValue else {
            Issue.record("Expected number")
            return
        }
        #expect(try zeroNumber[Int64.self] == 0)
        #expect(try zeroNumber[UInt64.self] == 0)
        #expect(try zeroNumber[Double.self] == 0.0)
        #expect(zeroNumber.extendedPrecisionRepresentation == "0")
        
        // Test scientific notation
        let scientific = Data("1.5e2 ".utf8)
        let scientificValue = try deserializer.deserialize(JSONPrimitive.self, from: scientific)
        guard case .number(let scientificNumber) = scientificValue else {
            Issue.record("Expected number")
            return
        }
        let sciValue = try scientificNumber[Double.self]
        #expect(abs(sciValue - 150.0) < 0.00001)
        #expect(scientificNumber.extendedPrecisionRepresentation == "1.5e2")
        
        // Test negative scientific notation
        let negativeScientific = Data("-2.5e-3 ".utf8)
        let negativeScientificValue = try deserializer.deserialize(JSONPrimitive.self, from: negativeScientific)
        guard case .number(let negativeScientificNumber) = negativeScientificValue else {
            Issue.record("Expected number")
            return
        }
        let negSciValue = try negativeScientificNumber[Double.self]
        #expect(abs(negSciValue - (-0.0025)) < 0.000001)
        #expect(negativeScientificNumber.extendedPrecisionRepresentation == "-2.5e-3")
        
        // Test arbitrary precision (very large exponent)
        let arbitraryPrecision = Data("1234567890.000000000000000001e9999999999999999".utf8)
        let arbitraryValue = try deserializer.deserialize(JSONPrimitive.self, from: arbitraryPrecision)
        guard case .number(let arbitraryNumber) = arbitraryValue else {
            Issue.record("Expected number")
            return
        }
        #expect(arbitraryNumber.extendedPrecisionRepresentation == "1234567890.000000000000000001e9999999999999999")
        
        // Test negative zero
        let negativeZero = Data("-0".utf8)
        let negativeZeroValue = try deserializer.deserialize(JSONPrimitive.self, from: negativeZero)
        guard case .number(let negativeZeroNumber) = negativeZeroValue else {
            Issue.record("Expected number")
            return
        }
        #expect(try negativeZeroNumber[Int64.self] == 0)
        #expect(negativeZeroNumber.extendedPrecisionRepresentation == "-0")
        
        // Test very small decimal
        let verySmall = Data("0.0000000001 ".utf8)
        let verySmallValue = try deserializer.deserialize(JSONPrimitive.self, from: verySmall)
        guard case .number(let verySmallNumber) = verySmallValue else {
            Issue.record("Expected number")
            return
        }
        let smallValue = try verySmallNumber[Double.self]
        #expect(abs(smallValue - 0.0000000001) < 0.00000000001)
        #expect(verySmallNumber.extendedPrecisionRepresentation == "0.0000000001")
        
        // Test large scientific notation positive exponent
        let largeScientific = Data("1.23e10 ".utf8)
        let largeScientificValue = try deserializer.deserialize(JSONPrimitive.self, from: largeScientific)
        guard case .number(let largeScientificNumber) = largeScientificValue else {
            Issue.record("Expected number")
            return
        }
        let largeSciValue = try largeScientificNumber[Double.self]
        #expect(abs(largeSciValue - 12300000000.0) < 1.0)
        #expect(largeScientificNumber.extendedPrecisionRepresentation == "1.23e10")
    }
    
    @Test func testNumberVisitor() throws {
        // Test visitor that tracks which number type was visited
        struct NumberTypeVisitor: JSONDeserializationVisitor {
            enum NumberType: Equatable {
                case int64(Int64)
                case uint64(UInt64)
                case double(Double)
            }
            
            typealias DeserializedValue = NumberType
            
            var prefersArbitraryPrecisionNumbers: Bool { false }
            
            // DeserializationNumberVisitor requirements
            func visit(_ integer: Int64) throws(DeserializationError) -> NumberType {
                .int64(integer)
            }
            
            func visit(_ integer: UInt64) throws(DeserializationError) -> NumberType {
                .uint64(integer)
            }
            
            func visit(_ double: Double) throws(DeserializationError) -> NumberType {
                .double(double)
            }
            
            // DeserializationBoolVisitor requirement
            func visit(_ bool: Bool) throws(DeserializationError) -> NumberType {
                fatalError("Not testing booleans")
            }
            
            // DeserializationStringVisitor requirement
            func visitUTF8Bytes(_ span: UTF8Span) throws(DeserializationError) -> NumberType {
                fatalError("Not testing strings")
            }
            
            // JSONDeserializationVisitor requirements
            func visit(deserializer: inout some JSONDictionaryDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> NumberType {
                fatalError("Not testing dictionaries")
            }
            
            func visit(deserializer: inout some JSONArrayDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> NumberType {
                fatalError("Not testing sequences")
            }
            
            func visitArbitraryPrecisionNumber(_ span: UTF8Span) throws(DeserializationError) -> NumberType {
                fatalError("Not testing arbitrary precision")
            }
            
            func visitArbitraryPrecisionNumber(_ string: String) throws(DeserializationError) -> NumberType {
                fatalError("Not testing arbitrary precision")
            }
            
            func visitNone() throws(DeserializationError) -> NumberType {
                fatalError("Not testing null")
            }
        }
        
        // Wrapper type to deserialize using the visitor
        struct VisitorWrapper: JSONDeserializable {
            let result: NumberTypeVisitor.NumberType
            
            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> VisitorWrapper {
                let result = try deserializer.deserializeAny(NumberTypeVisitor())
                return VisitorWrapper(result: result)
            }
        }
        
        let deserializer = JSONDeserializer()
        
        // Test positive integer
        let positiveInt = Data("42".utf8)
        let positiveResult = try deserializer.deserialize(VisitorWrapper.self, from: positiveInt)
        #expect(positiveResult.result == .uint64(42))
        
        // Test negative integer
        let negativeInt = Data("-42".utf8)
        let negativeResult = try deserializer.deserialize(VisitorWrapper.self, from: negativeInt)
        #expect(negativeResult.result == .int64(-42))
        
        // Test large positive integer
        let largePositive = Data("9223372036854775807".utf8) // Int64.max
        let largePositiveResult = try deserializer.deserialize(VisitorWrapper.self, from: largePositive)
        #expect(largePositiveResult.result == .uint64(UInt64(Int64.max)))
        
        // Test large negative integer
        let largeNegative = Data("-9223372036854775808".utf8) // Int64.min
        let largeNegativeResult = try deserializer.deserialize(VisitorWrapper.self, from: largeNegative)
        #expect(largeNegativeResult.result == .int64(Int64.min))

        // Test very large unsigned integer (UInt64)
        let veryLargeUnsigned = Data("18446744073709551615".utf8) // UInt64.max
        let veryLargeResult = try deserializer.deserialize(VisitorWrapper.self, from: veryLargeUnsigned)
        #expect(veryLargeResult.result == .uint64(UInt64.max))

        
        // TODO: Deal with EOF problem with floating parsing. Ideally need alternative not based on strtod, but may need to explicitly copy and pad when the top deserialized value is a number, like classic JSONDecoder.
        // Test floating point
        let floatingPoint = Data("3.14159 ".utf8)
        let floatingPointResult = try deserializer.deserialize(VisitorWrapper.self, from: floatingPoint)
        if case .double(let value) = floatingPointResult.result {
            #expect(abs(value - 3.14159) < 0.00001)
        } else {
            Issue.record("Expected double")
        }
        
        // Test zero
        let zero = Data("0".utf8)
        let zeroResult = try deserializer.deserialize(VisitorWrapper.self, from: zero)
        #expect(zeroResult.result == .uint64(0))
        
        // Test scientific notation
        let scientific = Data("1.5e2 ".utf8)
        let scientificResult = try deserializer.deserialize(VisitorWrapper.self, from: scientific)
        if case .double(let value) = scientificResult.result {
            #expect(abs(value - 1.5e2) < 0.00001)
        } else {
            Issue.record("Expected double")
        }
        
        // Test negative scientific notation
        let negativeScientific = Data("-2.5e-3 ".utf8)
        let negativeScientificResult = try deserializer.deserialize(VisitorWrapper.self, from: negativeScientific)
        if case .double(let value) = negativeScientificResult.result {
            #expect(abs(value - (-2.5e-3)) < 0.000001)
        } else {
            Issue.record("Expected double")
        }
        
        // Test arbitrary precision number that exceeds all primitive types
        // This number is beyond UInt64.max and beyond Double's precision
        struct ArbitraryPrecisionVisitor: JSONDeserializationVisitor {
            typealias DeserializedValue = String
            
            var prefersArbitraryPrecisionNumbers: Bool { true }
            
            func visitArbitraryPrecisionNumber(_ span: UTF8Span) throws(DeserializationError) -> String {
                String(copying: span)
            }
            
            func visitArbitraryPrecisionNumber(_ string: String) throws(DeserializationError) -> String {
                string
            }
            
            func visit(_ integer: Int64) throws(DeserializationError) -> String {
                fatalError("Should prefer arbitrary precision")
            }
            
            func visit(_ integer: UInt64) throws(DeserializationError) -> String {
                fatalError("Should prefer arbitrary precision")
            }
            
            func visit(_ double: Double) throws(DeserializationError) -> String {
                fatalError("Should prefer arbitrary precision")
            }
            
            func visit(_ bool: Bool) throws(DeserializationError) -> String {
                fatalError("Not testing booleans")
            }
            
            func visitUTF8Bytes(_ span: UTF8Span) throws(DeserializationError) -> String {
                fatalError("Not testing strings")
            }
            
            func visit(deserializer: inout some JSONDictionaryDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> String {
                fatalError("Not testing dictionaries")
            }
            
            func visit(deserializer: inout some JSONArrayDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> String {
                fatalError("Not testing sequences")
            }
            
            func visitNone() throws(DeserializationError) -> String {
                fatalError("Not testing null")
            }
        }
        
        struct ArbitraryWrapper: JSONDeserializable {
            let representation: String
            
            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> ArbitraryWrapper {
                let representation = try deserializer.deserializeAny(ArbitraryPrecisionVisitor())
                return ArbitraryWrapper(representation: representation)
            }
        }
        
        // Number far beyond UInt64.max with high precision
        let hugeNumber = Data("99999999999999999999999999999999999999999999999999.123456789123456789".utf8)
        let hugeResult = try deserializer.deserialize(ArbitraryWrapper.self, from: hugeNumber)
        #expect(hugeResult.representation == "99999999999999999999999999999999999999999999999999.123456789123456789")
        
        // Number with massive exponent
        let massiveExponent = Data("1.23456789e308".utf8)
        let massiveResult = try deserializer.deserialize(ArbitraryWrapper.self, from: massiveExponent)
        #expect(massiveResult.representation == "1.23456789e308")
    }
    
    @Test func testContext() throws {
        struct Aggregate: JSONDeserializable, Equatable {
            let count: Int
            let suffixedStrings: [String]
            
            static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Aggregate {
                try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var count: Int?
                    var suffixedStrings: [String]?
                    
                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "integers":
                            var counter = CounterContext()
                            _ = try valueDeserializer.deserialize(IntArraySum.self, context: &counter)
                            count = counter.count
                        case "strings":
                            var suffixer = StringSuffixerContext(suffix: "-foo")
                            let result = try valueDeserializer.deserialize(SuffixedStringArray.self, context: &suffixer)
                            suffixedStrings = result.strings
                        default:
                            return false // Keep going.
                        }
                        return false
                    }
                    
                    guard let count, let suffixedStrings else { throw .dataCorrupted(message: "Missing required fields") }
                    return .init(count: count, suffixedStrings: suffixedStrings)
                }
            }
        }
            
        struct CounterContext {
            var count: Int = 0
        }
        
        struct IntArraySum: JSONDeserializableWithContext {
            typealias JSONDeserializationContext = CounterContext
            
            static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable, context: inout CounterContext) throws(DeserializationError) -> IntArraySum {
                try deserializer.deserializeArray { arrayDeserializer throws(DeserializationError) in
                    try arrayDeserializer.deserializeEachElement { elementDeserializer throws(DeserializationError) in
                        let next = try elementDeserializer.deserialize(Int.self)
                        context.count += next
                    }
                }
                return IntArraySum()
            }
        }
        
        struct StringSuffixerContext {
            let suffix: String
        }
        
        struct SuffixedStringArray: JSONDeserializableWithContext {
            typealias JSONDeserializationContext = StringSuffixerContext
            
            let strings: [String]
            
            static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable, context: inout StringSuffixerContext) throws(DeserializationError) -> SuffixedStringArray {
                var strings: [String] = []
                try deserializer.deserializeArray { arrayDeserializer throws(DeserializationError) in
                    try arrayDeserializer.deserializeEachElement { elementDeserializer throws(DeserializationError) in
                        let next = try elementDeserializer.deserialize(String.self)
                        strings.append(next + context.suffix)
                    }
                }
                return SuffixedStringArray(strings: strings)
            }
        }
        
        let data = """
{
    "integers":  [1, 2, 3, 4, 5],
    "strings": ["a", "b", "c", "d" ]
}
""".data(using: .utf8)!
        
        let deserialized = try JSONDeserializer().deserialize(Aggregate.self, from: data)
        let expected = Aggregate(count: 15, suffixedStrings: ["a-foo", "b-foo", "c-foo", "d-foo"])
        #expect(deserialized == expected)
    }
    
    @Test func jsonNonConformingFloat() throws {
        // TODO: Restore CommonE/D implementations.
        struct Test: JSONSerializable, JSONDeserializable, Equatable {
            struct OldCodable: Codable, Equatable {
                let doubles: [Double]

                static func == (lhs: Self, rhs: Self) -> Bool {
                    return [Double].nanAllowableEqual(lhs: lhs.doubles, rhs: rhs.doubles)
                }
            }
            let array: [Double]
            let old: OldCodable
            
            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeStruct(fieldCount: 2) { structSerializer throws(SerializationError) in
                    try structSerializer.serialize(key: "array", value: array)
                    try structSerializer.serialize(key: "old", value: old)
                }
            }
            
            static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Test {
                try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var array: [Double]?
                    var old: OldCodable?
                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "array": array = try valueDeserializer.deserialize([Double].self)
                        case "old": old = try valueDeserializer.deserialize(OldCodable.self)
                        default: throw .unknownKey(key.utf8Span)
                        }
                    }
                    return .init(array: array!, old: old!)
                }
            }
            
            static func == (lhs: Self, rhs: Self) -> Bool {
                [Double].nanAllowableEqual(lhs: lhs.array, rhs: rhs.array) /*&& lhs.old == rhs.old*/
            }
        }
        
        let test = Test(array: [.infinity, -.infinity, .nan, 100], old: .init(doubles: [.infinity, -.infinity, .nan, 100]))
        
        let serializer = JSONSerializer(options: .init(nonConformingFloatSerializationStrategy: .convertToString(positiveInfinity: "POSINF", negativeInfinity: "NEGINF", nan: "NANEINF")))
        let data = try serializer.serialize(test)

        let expectedData = """
            {"array":["POSINF","NEGINF","NANEINF",100],"old":{"doubles":["POSINF","NEGINF","NANEINF",100]}}
            """.data(using: .utf8)

        #expect(data == expectedData)
        
        let deserializer = JSONDeserializer(options: .init(nonConformingFloatDeserializationStrategy: .convertFromString(positiveInfinity: "POSINF", negativeInfinity: "NEGINF", nan: "NANEINF")))
        let deserialized = try deserializer.deserialize(Test.self, from: data)
        
        #expect(deserialized == test)
        
        #expect(throws: SerializationError.self) {
            try JSONSerializer().serialize(test)
        }
        
        #expect(throws: DeserializationError.self) {
            try JSONDeserializer().deserialize(Test.self, from: data)
        }
    }
    
    @Test func testPrettySerialization() throws {
        // TODO: More extensive testing.
        struct Test: JSONSerializable {
            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeStruct(fieldCount: 2) { structSerializer throws(SerializationError) in
                    try structSerializer.serialize(key: "foo", value: "bar")
                    try structSerializer.serialize(key: "num", value: 42)
                    try structSerializer.serialize(key: "dict", value: ["A":"B"])
                }
            }
        }
        let expected = #"""
            {
              "foo" : "bar",
              "num" : 42,
              "dict" : {
                "A" : "B"
              }
            }
            """#
        let serializer = JSONSerializer(options: .init(pretty: true))
        let data = try serializer.serialize(Test())
        #expect(String(data: data, encoding: .utf8)! == expected)
    }
    
    // TODO: Increased coverage of serialization paths over all the variations of methods.
    
    @Test func testSerializationStructurePaths() throws {
        final class Recorder: @unchecked Sendable { var paths: [String] = [] }
        struct Probe: JSONSerializable {
            let recorder: Recorder
            
            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                recorder.paths.append("root: \(serializer.structurePath)")
                var root = try serializer.beginDictionary()
                recorder.paths.append("dict: \(root.structurePath)")
                let a = try root.valueSerializer(forKey: "a".utf8Span)
                recorder.paths.append("a: \(a.structurePath)")
                var array = try a.beginArray()
                for i in 0..<2 {
                    let element = try array.elementSerializer()
                    recorder.paths.append("a[\(i)]: \(element.structurePath)")
                    var inner = try element.beginDictionary()
                    let b = try inner.valueSerializer(forKey: "b".utf8Span)
                    recorder.paths.append("a[\(i)].b: \(b.structurePath)")
                    try b.serialize(i)
                    let c = try inner.valueSerializer(forKey: "c".utf8Span)
                    recorder.paths.append("a[\(i)].c: \(c.structurePath)")
                    try c.serialize("x")
                    try inner.finish()
                }
                recorder.paths.append("array: \(array.structurePath)")
                try array.finish()
                let d = try root.valueSerializer(forKey: "d".utf8Span)
                recorder.paths.append("d: \(d.structurePath)")
                try d.serialize(true)
                try root.finish()
            }
        }
        
        let recorder = Recorder()
        _ = try JSONSerializer().serialize(Probe(recorder: recorder)) as GrowableSerializationBytes
        #expect(recorder.paths == [
            "root: ",
            "dict: ",
            "a: a",
            "a[0]: a[0]",
            "a[0].b: a[0].b",
            "a[0].c: a[0].c",
            "a[1]: a[1]",
            "a[1].b: a[1].b",
            "a[1].c: a[1].c",
            "array: a[1]",
            "d: d",
        ])
    }
    
    @Test func testSerializationStructurePathsOfKeysNeedingEscapes() throws {
        final class Recorder: @unchecked Sendable { var keys: [String] = [] }
        struct Probe: JSONSerializable {
            let keys: [String]
            let recorder: Recorder
            
            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                var dictionary = try serializer.beginDictionary()
                for key in keys {
                    let value = try dictionary.valueSerializer(forKey: key.utf8Span)
                    if case .stringKey(let recorded)? = value.structurePath.components.last { recorder.keys.append(recorded) }
                    try value.serialize(1)
                }
                // And through the key serializer / value serializer pair.
                for key in keys {
                    try dictionary.keySerializer().serialize(key)
                    let value = try dictionary.valueSerializer()
                    if case .stringKey(let recorded)? = value.structurePath.components.last { recorder.keys.append(recorded) }
                    try value.serialize(2)
                }
                try dictionary.finish()
            }
        }
        
        let keys = ["plain", "quote\"inside", "back\\slash", "new\nline", "tab\there", "control\u{01}char", "slash/", "emoji😀", "é", "", "\u{1F600}\"\\"]
        let recorder = Recorder()
        _ = try JSONSerializer().serialize(Probe(keys: keys, recorder: recorder)) as GrowableSerializationBytes
        #expect(recorder.keys == keys + keys)
    }
    
    @Test func testBasicStructurePaths() throws {
        struct StructurePathCapture: JSONDeserializable {
            let capturedPaths: [String]
            
            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(
                from deserializer: consuming D
            ) throws(DeserializationError) -> StructurePathCapture {
                var paths: [String] = []
                paths.append(deserializer.structurePath.description)
                
                try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    paths.append(structDeserializer.structurePath.description)
                    
                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        paths.append("key(\(key)): \(valueDeserializer.structurePath.description)")
                        return false
                    }
                }
                
                return StructurePathCapture(capturedPaths: paths)
            }
        }
        
        let json = """
            {
                "name": "Alice",
                "age": 30
            }
            """
        
        let expectedPaths = [
            "",  // root path
            "",  // struct deserializer path  
            "key(name): name",
            "key(age): age"
        ]
        
        // Test JSONParserDeserializer
        let jsonData = Data(json.utf8)
        let parserDeserializer = JSONDeserializer()
        let parserResult = try parserDeserializer.deserialize(StructurePathCapture.self, from: jsonData)
        
        #expect(parserResult.capturedPaths == expectedPaths)
        
        // Test JSONPrimitiveDeserializer
        let jsonValue = try parserDeserializer.deserialize(JSONPrimitive.self, from: jsonData)
        var valueDeserializer = JSONPrimitiveDeserializer(value: jsonValue)
        let valueResult = try valueDeserializer.deserialize(StructurePathCapture.self)
        
        #expect(valueResult.capturedPaths == expectedPaths)
    }
    
    @Test func testNestedStructStructurePaths() throws {
        struct StructurePathCapture: JSONDeserializable {
            let capturedPaths: [String]
            
            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(
                from deserializer: consuming D
            ) throws(DeserializationError) -> StructurePathCapture {
                var paths: [String] = []
                paths.append("root: \(deserializer.structurePath.description)")
                
                try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    paths.append("struct: \(structDeserializer.structurePath.description)")
                    
                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        paths.append("key(\(key)): \(valueDeserializer.structurePath.description)")
                        
                        switch key {
                        case "person":
                            try valueDeserializer.deserializeStruct { personDeserializer throws(DeserializationError) in
                                paths.append("person struct: \(personDeserializer.structurePath.description)")
                                
                                try personDeserializer.deserializeEachKeyAndValue { personKey, personValueDeserializer throws(DeserializationError) in
                                    paths.append("person key(\(personKey)): \(personValueDeserializer.structurePath.description)")
                                    
                                    switch personKey {
                                    case "name": 
                                        _ = try personValueDeserializer.deserialize(String.self)
                                    case "address":
                                        try personValueDeserializer.deserializeStruct { addressDeserializer throws(DeserializationError) in
                                            paths.append("address struct: \(addressDeserializer.structurePath.description)")
                                            
                                            try addressDeserializer.deserializeEachKeyAndValue { addressKey, addressValueDeserializer throws(DeserializationError) in
                                                paths.append("address key(\(addressKey)): \(addressValueDeserializer.structurePath.description)")
                                                _ = try addressValueDeserializer.deserialize(String.self)
                                                return false
                                            }
                                        }
                                    default:
                                        break
                                    }
                                    return false
                                }
                            }
                        default:
                            break
                        }
                        return false
                    }
                }
                
                return StructurePathCapture(capturedPaths: paths)
            }
        }
        
        let json = """
            {
                "person": {
                    "name": "Bob",
                    "address": {
                        "street": "123 Main St",
                        "city": "Springfield"
                    }
                }
            }
            """
        
        let expectedPaths = [
            "root: ",
            "struct: ",
            "key(person): person",
            "person struct: person",
            "person key(name): person.name",
            "person key(address): person.address",
            "address struct: person.address",
            "address key(street): person.address.street",
            "address key(city): person.address.city"
        ]
        
        // Test JSONParserDeserializer
        let jsonData = Data(json.utf8)
        let parserDeserializer = JSONDeserializer()
        let parserResult = try parserDeserializer.deserialize(StructurePathCapture.self, from: jsonData)
        
        #expect(parserResult.capturedPaths == expectedPaths)
        
        // Test JSONPrimitiveDeserializer
        let jsonValue = try parserDeserializer.deserialize(JSONPrimitive.self, from: jsonData)
        var valueDeserializer = JSONPrimitiveDeserializer(value: jsonValue)
        let valueResult = try valueDeserializer.deserialize(StructurePathCapture.self)
        
        #expect(valueResult.capturedPaths == expectedPaths)
    }
    
    @Test func testArrayStructurePaths() throws {
        struct StructurePathCapture: JSONDeserializable {
            let capturedPaths: [String]
            
            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(
                from deserializer: consuming D
            ) throws(DeserializationError) -> StructurePathCapture {
                var paths: [String] = []
                paths.append("root: \(deserializer.structurePath.description)")
                
                try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    paths.append("struct: \(structDeserializer.structurePath.description)")
                    
                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        paths.append("key(\(key)): \(valueDeserializer.structurePath.description)")
                        
                        switch key {
                        case "items":
                            try valueDeserializer.deserializeArray { arrayDeserializer throws(DeserializationError) in
                                paths.append("array: \(arrayDeserializer.structurePath.description)")
                                
                                try arrayDeserializer.deserializeEachElement { elementDeserializer throws(DeserializationError) in
                                    paths.append("array element: \(elementDeserializer.structurePath.description)")
                                    
                                    try elementDeserializer.deserializeStruct { itemStructDeserializer throws(DeserializationError) in
                                        paths.append("item struct: \(itemStructDeserializer.structurePath.description)")
                                        
                                        try itemStructDeserializer.deserializeEachKeyAndValue { itemKey, itemValueDeserializer throws(DeserializationError) in
                                            paths.append("item key(\(itemKey)): \(itemValueDeserializer.structurePath.description)")
                                            _ = try itemValueDeserializer.deserialize(String.self)
                                            return false
                                        }
                                    }
                                }
                            }
                        default:
                            break
                        }
                        return false
                    }
                }
                
                return StructurePathCapture(capturedPaths: paths)
            }
        }
        
        let json = """
            {
                "items": [
                    {"id": "item1", "name": "First"},
                    {"id": "item2", "name": "Second"}
                ]
            }
            """
        
        let expectedPaths = [
            "root: ",
            "struct: ",
            "key(items): items",
            "array: items",
            "array element: items[0]",
            "item struct: items[0]",
            "item key(id): items[0].id",
            "item key(name): items[0].name",
            "array element: items[1]",
            "item struct: items[1]",
            "item key(id): items[1].id",
            "item key(name): items[1].name"
        ]
        
        // Test JSONParserDeserializer
        let jsonData = Data(json.utf8)
        let parserDeserializer = JSONDeserializer()
        let parserResult = try parserDeserializer.deserialize(StructurePathCapture.self, from: jsonData)
        
        #expect(parserResult.capturedPaths == expectedPaths)
        
        // Test JSONPrimitiveDeserializer
        let jsonValue = try parserDeserializer.deserialize(JSONPrimitive.self, from: jsonData)
        var valueDeserializer = JSONPrimitiveDeserializer(value: jsonValue)
        let valueResult = try valueDeserializer.deserialize(StructurePathCapture.self)
        
        #expect(valueResult.capturedPaths == expectedPaths)
    }
    
    @Test func testMixedNestedStructurePaths() throws {
        struct StructurePathCapture: JSONDeserializable {
            let capturedPaths: [String]
            
            static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(
                from deserializer: consuming D
            ) throws(DeserializationError) -> StructurePathCapture {
                var paths: [String] = []
                paths.append("root: \(deserializer.structurePath.description)")
                
                try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        paths.append("key(\(key)): \(valueDeserializer.structurePath.description)")
                        
                        switch key {
                        case "company":
                            try valueDeserializer.deserializeStruct { companyDeserializer throws(DeserializationError) in
                                try companyDeserializer.deserializeEachKeyAndValue { companyKey, companyValueDeserializer throws(DeserializationError) in
                                    paths.append("company key(\(companyKey)): \(companyValueDeserializer.structurePath.description)")
                                    
                                    switch companyKey {
                                    case "name":
                                        _ = try companyValueDeserializer.deserialize(String.self)
                                    case "employees":
                                        try companyValueDeserializer.deserializeArray { employeesDeserializer throws(DeserializationError) in
                                            try employeesDeserializer.deserializeEachElement { employeeDeserializer throws(DeserializationError) in
                                                paths.append("employee: \(employeeDeserializer.structurePath.description)")
                                                
                                                try employeeDeserializer.deserializeStruct { employeeStructDeserializer throws(DeserializationError) in
                                                    try employeeStructDeserializer.deserializeEachKeyAndValue { empKey, empValueDeserializer throws(DeserializationError) in
                                                        paths.append("emp key(\(empKey)): \(empValueDeserializer.structurePath.description)")
                                                        
                                                        switch empKey {
                                                        case "name":
                                                            _ = try empValueDeserializer.deserialize(String.self)
                                                        case "projects":
                                                            try empValueDeserializer.deserializeArray { projectsDeserializer throws(DeserializationError) in
                                                                try projectsDeserializer.deserializeEachElement { projectDeserializer throws(DeserializationError) in
                                                                    paths.append("project: \(projectDeserializer.structurePath.description)")
                                                                    _ = try projectDeserializer.deserialize(String.self)
                                                                }
                                                            }
                                                        default:
                                                            break
                                                        }
                                                        return false
                                                    }
                                                }
                                            }
                                        }
                                    default:
                                        break
                                    }
                                    return false
                                }
                            }
                        default:
                            break
                        }
                        return false
                    }
                }
                
                return StructurePathCapture(capturedPaths: paths)
            }
        }
        
        let json = """
            {
                "company": {
                    "name": "Tech Corp",
                    "employees": [
                        {
                            "name": "Alice",
                            "projects": ["ProjectA", "ProjectB"]
                        },
                        {
                            "name": "Bob", 
                            "projects": ["ProjectC"]
                        }
                    ]
                }
            }
            """
        
        let expectedPaths = [
            "root: ",
            "key(company): company",
            "company key(name): company.name",
            "company key(employees): company.employees",
            "employee: company.employees[0]",
            "emp key(name): company.employees[0].name",
            "emp key(projects): company.employees[0].projects",
            "project: company.employees[0].projects[0]",
            "project: company.employees[0].projects[1]",
            "employee: company.employees[1]",
            "emp key(name): company.employees[1].name",
            "emp key(projects): company.employees[1].projects",
            "project: company.employees[1].projects[0]"
        ]
        
        // Test JSONParserDeserializer
        let jsonData = Data(json.utf8)
        let parserDeserializer = JSONDeserializer()
        let parserResult = try parserDeserializer.deserialize(StructurePathCapture.self, from: jsonData)
        
        #expect(parserResult.capturedPaths == expectedPaths)
        
        // Test JSONPrimitiveDeserializer
        let jsonValue = try parserDeserializer.deserialize(JSONPrimitive.self, from: jsonData)
        var valueDeserializer = JSONPrimitiveDeserializer(value: jsonValue)
        let valueResult = try valueDeserializer.deserialize(StructurePathCapture.self)
        
        #expect(valueResult.capturedPaths == expectedPaths)
    }
    
    @Test func testStructurePathOfEmbeddedDeserializable() throws {
        struct ArrayContainer: CommonDeserializable {
            let items: [DeserializableItem]
            
            static func deserialize(from deserializer: consuming some (CommonDeserializer & ~Copyable & ~Escapable)) throws(DeserializationError) -> Self {
                return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var deserializableItems: [DeserializableItem] = []
                    
                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        if key == "items" {
                            deserializableItems = try valueDeserializer.deserialize([DeserializableItem].self)
                        }
                        return false
                    }
                    
                    return ArrayContainer(items: deserializableItems)
                }
            }
        }
        
        struct DeserializableItem: Decodable {
            let id: Int
            let capturedCodingPath: [any CodingKey]
            
            init(from decoder: Decoder) throws {
                let container = try decoder.container(keyedBy: CodingKeys.self)
                self.capturedCodingPath = decoder.codingPath
                self.id = try container.decode(Int.self, forKey: .id)
            }
            
            enum CodingKeys: String, CodingKey {
                case id
            }
        }
        
        let jsonString = """
        {
            "items": [
                { "id": 100 },
                { "id": 200 },
                { "id": 300 }
            ]
        }
        """
        
        let jsonData = jsonString.data(using: .utf8)!
        let deserializer = JSONDeserializer()
        let result = try deserializer.deserialize(ArrayContainer.self, from: jsonData)
        
        #expect(result.items.count == 3)
        
        // Verify each item has the correct serialization path with array indices
        #expect(result.items[0].capturedCodingPath.count == 2)
        #expect(result.items[0].capturedCodingPath[0].stringValue == "items")
        #expect(result.items[0].capturedCodingPath[1].intValue == 0)
        #expect(result.items[0].id == 100)
        
        #expect(result.items[1].capturedCodingPath.count == 2)
        #expect(result.items[1].capturedCodingPath[0].stringValue == "items")
        #expect(result.items[1].capturedCodingPath[1].intValue == 1)
        #expect(result.items[1].id == 200)
        
        #expect(result.items[2].capturedCodingPath.count == 2)
        #expect(result.items[2].capturedCodingPath[0].stringValue == "items")
        #expect(result.items[2].capturedCodingPath[1].intValue == 2)
        #expect(result.items[2].id == 300)
    }

    @Test func testDeserializeEachElementEmptyArray() throws {
        struct DoubleList: JSONDeserializable, Equatable {
            var values: [Double]

            static func deserialize(from deserializer: consuming some (JSONDeserializerProtocol & ~Copyable & ~Escapable)) throws(DeserializationError) -> DoubleList {
                try deserializer.deserializeArray { arrayDeserializer throws(DeserializationError) in
                    var values: [Double] = []
                    try arrayDeserializer.deserializeEachElement { elementDeserializer throws(DeserializationError) in
                        values.append(try elementDeserializer.deserialize(Double.self))
                    }
                    return DoubleList(values: values)
                }
            }
        }

        let deserializer = JSONDeserializer()

        // Empty arrays must not dispatch the element closure.
        let empty = try deserializer.deserialize(DoubleList.self, from: Data("[]".utf8))
        #expect(empty.values.isEmpty)

        let nonEmpty = try deserializer.deserialize(DoubleList.self, from: Data("[1.5, 2.5]".utf8))
        #expect(nonEmpty.values == [1.5, 2.5])
    }

    /// A dictionary with a single non-string key (`1`) and value (`true`), as a self-describing format such as CBOR could produce.
    struct NonStringKeyMap: CommonDictionaryDeserializer {
        var pending = true
        var structurePath: StructurePath { .init([]) }
        mutating func nextKeyDeserializer() throws(DeserializationError) -> JSONPrimitiveDeserializer? {
            guard pending else { return nil }
            pending = false
            return .init(value: .number(.init(extendedPrecisionRepresentation: "1")))
        }
        mutating func nextValue() throws(DeserializationError) -> JSONPrimitiveDeserializer {
            .init(value: .bool(true))
        }
        consuming func finish() throws(DeserializationError) {}
    }

    /// A deserializer whose `deserializeAny` presents `NonStringKeyMap`, so `skip()` uses the default implementation.
    struct NonStringKeyInput: CommonDeserializer {
        typealias StructDeserializer = JSONPrimitiveDeserializer.StructDeserializer
        typealias DictionaryDeserializer = NonStringKeyMap
        typealias ArrayDeserializer = JSONPrimitiveDeserializer.ArrayDeserializer
        typealias FieldDeserializer = JSONPrimitiveDeserializer.FieldDeserializer
        var structurePath: StructurePath { .init([]) }
        var supportsDeserializeAny: Bool { true }

        @_lifetime(immortal)
        consuming func deserializeAny<V: CommonDeserializationVisitor>(_ visitor: V)
            throws(DeserializationError) -> V.DeserializedValue {
            var map = NonStringKeyMap()
            let result = try visitor.visit(deserializer: &map)
            try map.finish()
            return result
        }
    }

    // Skipping must consume the entries without asking for the keys as strings.
    @Test func skipHandlesDictionariesWithNonStringKeys() throws {
        try NonStringKeyInput().skip()
    }

    // The UTF-8 and String entry points of the Int key visitor must agree, including at the limits of the range.
    @Test func intKeyVisitorAcceptsExtremesFromUTF8() throws {
        let visitor = Int.serializationStringKeyVisitor
        for value in [Int.min, Int.min + 1, -1, 0, 1, Int.max - 1, Int.max] {
            let key = String(value)
            #expect(try visitor.visitString(key) == value)
            #expect(try visitor.visitUTF8Bytes(key.utf8Span) == value)
        }
        // One past each limit overflows.
        #expect(throws: DeserializationError.self) { try visitor.visitUTF8Bytes("-9223372036854775809".utf8Span) }
        #expect(throws: DeserializationError.self) { try visitor.visitUTF8Bytes("9223372036854775808".utf8Span) }

        let decoded = try JSONDeserializer().deserialize([Int: Bool].self, from: "{\"\(Int.min)\":true}".utf8Span)
        #expect(decoded == [Int.min: true])
    }
}

extension Array where Element: BinaryFloatingPoint {
    static func nanAllowableEqual(lhs: Element, rhs: Element) -> Bool {
        if lhs.isNaN && rhs.isNaN { return true }
        return lhs == rhs
    }
    
    static func nanAllowableEqual(lhs: Self, rhs: Self) -> Bool {
        guard lhs.count == rhs.count else { return false }
        var i1 = lhs.makeIterator()
        var i2 = rhs.makeIterator()
        while let e1 = i1.next(), let e2 = i2.next() {
            if !nanAllowableEqual(lhs: e1, rhs: e2) { return false }
        }
        return true
    }
}
