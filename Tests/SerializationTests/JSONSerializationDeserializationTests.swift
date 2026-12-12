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

#if canImport(Darwin)
import Darwin
#elseif canImport(Bionic)
import Bionic
#elseif canImport(Glibc)
import Glibc
#elseif canImport(Musl)
import Musl
#elseif canImport(CRT)
import CRT
#elseif os(WASI)
import WASILibc
#endif

import Serialization
import SerializationJSON

// Temporarily .serailized to try working around a test issue.
@Suite("JSON Serialization/Deserialization", .serialized)
struct JSONSerializationDeserializationTests {
    
    // MARK: - Test Infrastructure
    
    /// Test round-trip serialization and deserialization
    func _testRoundTrip<T>(
        of value: T,
        expectedJSON: Data? = nil,
        serializerOptions: JSONSerializer.Options = .init(),
        deserializerOptions: JSONDeserializer.Options = .init(),
        sourceLocation: SourceLocation = #_sourceLocation
    ) where T: JSONSerializable & JSONDeserializable & Equatable {
        let data: Data
        do {
            let serializer = JSONSerializer(options: serializerOptions)
            data = try serializer.serialize(value)
        } catch {
            Issue.record("Failed to serialize \(T.self) to JSON: \(error)", sourceLocation: sourceLocation)
            return
        }
        
        if let expectedJSON {
            #expect(data == expectedJSON, sourceLocation: sourceLocation)
        }
        
        let deserialized: T
        do {
            let deserializer = JSONDeserializer(options: deserializerOptions)
            deserialized = try deserializer.deserialize(T.self, from: data)
        } catch {
            Issue.record("Failed to deserialize \(T.self) from JSON: \(error)", sourceLocation: sourceLocation)
            return
        }
        
        #expect(deserialized == value, sourceLocation: sourceLocation)
    }
    
    /// Test serialization only
    func _testSerialization<T>(
        _ value: T,
        expectedJSON: Data,
        serializerOptions: JSONSerializer.Options = .init(),
        sourceLocation: SourceLocation = #_sourceLocation
    ) throws where T: JSONSerializable {
        let serializer = JSONSerializer(options: serializerOptions)
        let data = try serializer.serialize(value)
        #expect(data == expectedJSON, sourceLocation: sourceLocation)
    }
    
    /// Test deserialization only
    func _testDeserialization<T>(
        _ type: T.Type,
        from json: Data,
        expectedValue: T,
        deserializerOptions: JSONDeserializer.Options = .init(),
        sourceLocation: SourceLocation = #_sourceLocation
    ) throws where T: JSONDeserializable & Equatable {
        let deserializer = JSONDeserializer(options: deserializerOptions)
        let deserialized = try deserializer.deserialize(type, from: json)
        #expect(deserialized == expectedValue, sourceLocation: sourceLocation)
    }
    
    /// Test that serialization/deserialization throws expected errors
    func _testSerializeFailure<T>(
        of value: T,
        serializerOptions: JSONSerializer.Options = .init(),
        sourceLocation: SourceLocation = #_sourceLocation
    ) where T: JSONSerializable {
        let serializer = JSONSerializer(options: serializerOptions)
        #expect(throws: SerializationError.self) {
            try serializer.serialize(value)
        }
    }
    
    func _testDeserializationFailure<T>(
        _ type: T.Type,
        from json: Data,
        deserializerOptions: JSONDeserializer.Options = .init(),
        sourceLocation: SourceLocation = #_sourceLocation
    ) throws where T: JSONDeserializable {
        let deserializer = JSONDeserializer(options: deserializerOptions)
        #expect(throws: DeserializationError.self) {
            try deserializer.deserialize(type, from: json)
        }
    }
    
    func _testRoundTripTypeCoercionFailure<T,U>(of value: T, as type: U.Type, sourceLocation: SourceLocation = #_sourceLocation) where T : JSONSerializable & JSONDeserializable, U : JSONSerializable & JSONDeserializable {
        let error = #expect(throws: DeserializationError.self, "Coercion from \(T.self) to \(U.self) was expected to fail.", sourceLocation: sourceLocation) {
            let data = try JSONSerializer().serialize(value)
            let _ = try JSONDeserializer().deserialize(U.self, from: data)
        }
        if let error {
            // TODO: Fix error type for integers.
            let isTypeMismatch = switch error.kind { case .typeMismatch: true; default: false }
            #expect(isTypeMismatch == true, "error is: \(error)")
        }
    }
    
    // MARK: - Test Structures
    
    struct SimpleStruct: JSONSerializable, JSONDeserializable, Equatable {
        let name: String
        let age: Int
        
        func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
            try serializer.serializeDictionary(pairCount: 2) { dictSerializer throws(SerializationError) in
                try dictSerializer.serialize(key: "name", value: name)
                try dictSerializer.serialize(key: "age", value: age)
            }
        }
        
        static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> SimpleStruct {
            try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                var name: String?
                var age: Int?
                
                try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                    switch key {
                    case "name": name = try valueDeserializer.deserialize(String.self)
                    case "age": age = try valueDeserializer.deserialize(Int.self)
                    default: break // Skip unknown keys
                    }
                    return false
                }
                
                guard let name, let age else {
                    throw .dataCorrupted()
                }
                return SimpleStruct(name: name, age: age)
            }
        }
    }
    
    struct NestedStruct: JSONSerializable, JSONDeserializable, Equatable {
        let person: SimpleStruct
        let metadata: [String: String]
        
        func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
            try serializer.serializeDictionary(pairCount: 2) { dictSerializer throws(SerializationError) in
                try dictSerializer.serialize(key: "person", value: person)
                try dictSerializer.serialize(key: "metadata", value: metadata)
            }
        }
        
        static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> NestedStruct {
            try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                var person: SimpleStruct?
                var metadata: [String: String]?
                
                try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                    switch key {
                    case "person": person = try valueDeserializer.deserialize(SimpleStruct.self)
                    case "metadata": metadata = try valueDeserializer.deserialize([String: String].self)
                    default: break
                    }
                    return false
                }
                
                guard let person, let metadata else {
                    throw .dataCorrupted()
                }
                return NestedStruct(person: person, metadata: metadata)
            }
        }
    }
    
    struct EmptyStruct: JSONSerializable, JSONDeserializable, Equatable {
        func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
            try serializer.serializeDictionary(pairCount: 0) { _ in
                // Empty dictionary
            }
        }
        
        static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> EmptyStruct {
            try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                // Consume any fields but ignore them
                try structDeserializer.deserializeEachKeyAndValue { _, _ in
                    return false // Keep going to consume all fields
                }
                return EmptyStruct()
            }
        }
        
        static func == (lhs: EmptyStruct, rhs: EmptyStruct) -> Bool {
            return true
        }
    }
    
    final class EmptyClass: JSONSerializable, JSONDeserializable, Equatable {
        func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
            try serializer.serializeDictionary(pairCount: 0) { _ in
                // Empty dictionary
            }
        }
        
        static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> EmptyClass {
            try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                // Consume any fields but ignore them
                try structDeserializer.deserializeEachKeyAndValue { _, _ in
                    return false // Keep going to consume all fields
                }
                return EmptyClass()
            }
        }
        
        static func == (lhs: EmptyClass, rhs: EmptyClass) -> Bool {
            return true
        }
    }
    
    /// A simple on-off switch type that serializes as a single Bool value.
    enum Switch: JSONSerializable, JSONDeserializable, Equatable {
        case off
        case on
        
        func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
            switch self {
            case .off: try serializer.serialize(false)
            case .on: try serializer.serialize(true)
            }
        }
        
        static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Switch {
            let value = try deserializer.deserialize(Bool.self)
            return value ? .on : .off
        }
    }
    
    /// A simple timestamp type that serializes as a single Double value.
    struct Timestamp: JSONSerializable, JSONDeserializable, Equatable {
        let value: Double
        
        init(_ value: Double) {
            self.value = value
        }
        
        func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
            try serializer.serialize(value)
        }
        
        static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Timestamp {
            let value = try deserializer.deserialize(Double.self)
            return Timestamp(value)
        }
        
        static func == (lhs: Timestamp, rhs: Timestamp) -> Bool {
            return lhs.value == rhs.value
        }
    }
    
    /// A simple referential counter type that serializes as a single Int value.
    final class Counter: JSONSerializable, JSONDeserializable, Equatable {
        var count: Int = 0
        
        init() {}
        
        init(count: Int) {
            self.count = count
        }
        
        func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
            try serializer.serialize(count)
        }
        
        static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Counter {
            let count = try deserializer.deserialize(Int.self)
            return Counter(count: count)
        }
        
        static func == (lhs: Counter, rhs: Counter) -> Bool {
            return lhs === rhs || lhs.count == rhs.count
        }
    }
    
    /// A simple address type that serializes as a dictionary of values.
    struct Address: JSONSerializable, JSONDeserializable, Equatable {
        let street: String
        let city: String
        let state: String
        let zipCode: Int
        let country: String
        
        init(street: String, city: String, state: String, zipCode: Int, country: String) {
            self.street = street
            self.city = city
            self.state = state
            self.zipCode = zipCode
            self.country = country
        }
        
        func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
            try serializer.serializeDictionary(pairCount: 5) { dictSerializer throws(SerializationError) in
                try dictSerializer.serialize(key: "street", value: street)
                try dictSerializer.serialize(key: "city", value: city)
                try dictSerializer.serialize(key: "state", value: state)
                try dictSerializer.serialize(key: "zipCode", value: zipCode)
                try dictSerializer.serialize(key: "country", value: country)
            }
        }
        
        static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Address {
            try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                var street: String?
                var city: String?
                var state: String?
                var zipCode: Int?
                var country: String?
                
                try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                    switch key {
                    case "street": street = try valueDeserializer.deserialize(String.self)
                    case "city": city = try valueDeserializer.deserialize(String.self)
                    case "state": state = try valueDeserializer.deserialize(String.self)
                    case "zipCode": zipCode = try valueDeserializer.deserialize(Int.self)
                    case "country": country = try valueDeserializer.deserialize(String.self)
                    default: break // Skip unknown keys
                    }
                    return false
                }
                
                guard let street, let city, let state, let zipCode, let country else {
                    throw .dataCorrupted()
                }
                return Address(street: street, city: city, state: state, zipCode: zipCode, country: country)
            }
        }
        
        static func == (lhs: Address, rhs: Address) -> Bool {
            return lhs.street == rhs.street &&
            lhs.city == rhs.city &&
            lhs.state == rhs.state &&
            lhs.zipCode == rhs.zipCode &&
            lhs.country == rhs.country
        }
        
        static var testValue: Address {
            return Address(street: "1 Infinite Loop",
                           city: "Cupertino",
                           state: "CA",
                           zipCode: 95014,
                           country: "United States")
        }
    }
    
    /// A simple person class that serializes as a dictionary of values.
    final class Person: JSONSerializable, JSONDeserializable, Equatable {
        let name: String
        let email: String
        let website: String?
        
        init(name: String, email: String, website: String? = nil) {
            self.name = name
            self.email = email
            self.website = website
        }
        
        func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
            try serializer.serializeDictionary(pairCount: 3) { dictSerializer throws(SerializationError) in
                try dictSerializer.serialize(key: "name", value: name)
                try dictSerializer.serialize(key: "email", value: email)
                try dictSerializer.serialize(key: "website", value: website)
            }
        }
        
        static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Person {
            try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                var name: String?
                var email: String?
                var website: String? = nil
                
                try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                    switch key {
                    case "name": name = try valueDeserializer.deserialize(String.self)
                    case "email": email = try valueDeserializer.deserialize(String.self)
                    case "website": website = try valueDeserializer.deserialize(String?.self)
                    default: break
                    }
                    return false
                }
                
                guard let name, let email else {
                    throw .dataCorrupted()
                }
                return Person(name: name, email: email, website: website)
            }
        }
        
        func isEqual(_ other: Person) -> Bool {
            return self.name == other.name &&
            self.email == other.email &&
            self.website == other.website
        }
        
        static func == (lhs: Person, rhs: Person) -> Bool {
            return lhs.isEqual(rhs)
        }
        
        class var testValue: Person {
            return Person(name: "Johnny Appleseed", email: "appleseed@apple.com")
        }
    }
    
    /// A standalone employee type (flattened from inheritance).
    // Note: This was originally a subclass of Person.
    final class Employee: JSONSerializable, JSONDeserializable, Equatable {
        let name: String
        let email: String
        let website: URL?
        let id: Int
        
        init(name: String, email: String, website: URL? = nil, id: Int) {
            self.name = name
            self.email = email
            self.website = website
            self.id = id
        }
        
        func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
            try serializer.serializeDictionary(pairCount: 4) { dictSerializer throws(SerializationError) in
                try dictSerializer.serialize(key: "name", value: name)
                try dictSerializer.serialize(key: "email", value: email)
                try dictSerializer.serialize(key: "website", value: website)
                try dictSerializer.serialize(key: "id", value: id)
            }
        }
        
        static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Employee {
            try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                var name: String?
                var email: String?
                var website: URL? = nil
                var id: Int?
                
                try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                    switch key {
                    case "name": name = try valueDeserializer.deserialize(String.self)
                    case "email": email = try valueDeserializer.deserialize(String.self)
                    case "website": website = try valueDeserializer.deserialize(URL?.self)
                    case "id": id = try valueDeserializer.deserialize(Int.self)
                    default: break
                    }
                    return false
                }
                
                guard let name, let email, let id else {
                    throw .dataCorrupted()
                }
                return Employee(name: name, email: email, website: website, id: id)
            }
        }
        
        func isEqual(_ other: Employee) -> Bool {
            return self.name == other.name &&
            self.email == other.email &&
            self.website == other.website &&
            self.id == other.id
        }
        
        static func == (lhs: Employee, rhs: Employee) -> Bool {
            return lhs.isEqual(rhs)
        }
        
        class var testValue: Employee {
            return Employee(name: "Johnny Appleseed", email: "appleseed@apple.com", id: 42)
        }
    }
    
    /// A simple company struct which serializes as a dictionary of nested values.
    struct Company: JSONSerializable, JSONDeserializable, Equatable {
        let address: Address
        var employees: [Employee]
        
        init(address: Address, employees: [Employee]) {
            self.address = address
            self.employees = employees
        }
        
        func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
            try serializer.serializeDictionary(pairCount: 2) { dictSerializer throws(SerializationError) in
                try dictSerializer.serialize(key: "address", value: address)
                try dictSerializer.serialize(key: "employees", value: employees)
            }
        }
        
        static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Company {
            try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                var address: Address?
                var employees: [Employee]?
                
                try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                    switch key {
                    case "address": address = try valueDeserializer.deserialize(Address.self)
                    case "employees": employees = try valueDeserializer.deserialize([Employee].self)
                    default: break
                    }
                    return false
                }
                
                guard let address, let employees else {
                    throw .dataCorrupted()
                }
                return Company(address: address, employees: employees)
            }
        }
        
        static func == (lhs: Company, rhs: Company) -> Bool {
            return lhs.address == rhs.address && lhs.employees == rhs.employees
        }
        
        static var testValue: Company {
            return Company(address: Address.testValue, employees: [Employee.testValue])
        }
    }
    
    /// An enum type which deserializes from Bool?.
    enum EnhancedBool: JSONSerializable, JSONDeserializable, Equatable {
        case `true`
        case `false`
        case fileNotFound
        
        func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
            switch self {
            case .true: try serializer.serialize(true)
            case .false: try serializer.serialize(false)
            case .fileNotFound: try serializer.serializeNil()
            }
        }
        
        static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> EnhancedBool {
            var result: EnhancedBool = .fileNotFound
            try deserializer.deserializeOptional { valueDeserializer throws(DeserializationError) in
                let value = try valueDeserializer.deserialize(Bool.self)
                result = value ? .true : .false
            }
            return result
        }
    }
    
    /// A type which serializes as an array directly through a single value.
    struct Numbers: JSONSerializable, JSONDeserializable, Equatable {
        let values = [4, 8, 15, 16, 23, 42]
        
        init() {}
        
        func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
            try serializer.serialize(values)
        }
        
        static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Numbers {
            let deserializedValues = try deserializer.deserialize([Int].self)
            let expectedValues = [4, 8, 15, 16, 23, 42]
            guard deserializedValues == expectedValues else {
                throw .dataCorrupted()
            }
            return Numbers()
        }
        
        static func == (lhs: Numbers, rhs: Numbers) -> Bool {
            return lhs.values == rhs.values
        }
        
        static var testValue: Numbers {
            return Numbers()
        }
    }
    
    /// A type which serializes as a dictionary directly through a single value.
    final class Mapping: JSONSerializable, JSONDeserializable, Equatable {
        let values: [String: Int]
        
        init(values: [String: Int]) {
            self.values = values
        }
        
        func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
            try serializer.serialize(values)
        }
        
        static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Mapping {
            let values = try deserializer.deserialize([String: Int].self)
            return Mapping(values: values)
        }
        
        static func == (lhs: Mapping, rhs: Mapping) -> Bool {
            return lhs === rhs || lhs.values == rhs.values
        }
        
        static var testValue: Mapping {
            return Mapping(values: ["Apple": 42,
                                    "localhost": 127])
        }
    }
    
    // MARK: - Helper Functions
    private var _jsonEmptyDictionary: Data {
        return "{}".data(using: .utf8)!
    }
    
    fileprivate struct FloatNaNPlaceholder : JSONSerializable, JSONDeserializable, Equatable {
        init() {}
        
        func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
            try serializer.serialize(Float.nan)
        }
        
        static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> FloatNaNPlaceholder {
            let float = try deserializer.deserialize(Float.self)
            if !float.isNaN {
                throw .dataCorrupted()
            }
            return FloatNaNPlaceholder()
        }
        
        static func ==(_ lhs: FloatNaNPlaceholder, _ rhs: FloatNaNPlaceholder) -> Bool {
            return true
        }
    }
    
    fileprivate struct DoubleNaNPlaceholder : JSONSerializable, JSONDeserializable, Equatable {
        init() {}
        
        func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
            try serializer.serialize(Double.nan)
        }
        
        static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> DoubleNaNPlaceholder {
            let double = try deserializer.deserialize(Double.self)
            if !double.isNaN {
                throw .dataCorrupted()
            }
            return DoubleNaNPlaceholder()
        }
        
        static func ==(_ lhs: DoubleNaNPlaceholder, _ rhs: DoubleNaNPlaceholder) -> Bool {
            return true
        }
    }
    
    // MARK: - Serializing Top-Level Empty Types
    @Test func serializationTopLevelEmptyStruct() {
        let empty = EmptyStruct()
        _testRoundTrip(of: empty, expectedJSON: _jsonEmptyDictionary)
    }
    
    @Test func serializationTopLevelEmptyClass() {
        let empty = EmptyClass()
        _testRoundTrip(of: empty, expectedJSON: _jsonEmptyDictionary)
    }
    
    // MARK: - Serializing Top-Level Single-Value Types
    @Test func serializationTopLevelSingleValueEnum() {
        _testRoundTrip(of: Switch.off)
        _testRoundTrip(of: Switch.on)
    }
    
    @Test func serializationTopLevelSingleValueStruct() {
        _testRoundTrip(of: Timestamp(3141592653))
    }
    
    @Test func serializationTopLevelSingleValueClass() {
        _testRoundTrip(of: Counter())
    }
    
    // MARK: - Serializing Top-Level Structured Types
    @Test func serializationTopLevelStructuredStruct() {
        // Address is a struct type with multiple fields.
        let address = Address.testValue
        _testRoundTrip(of: address)
    }
    
    @Test func serializationTopLevelStructuredSingleStruct() {
        // Numbers is a struct which serializes as an array through a single value container.
        let numbers = Numbers.testValue
        _testRoundTrip(of: numbers)
    }
    
    @Test func serializationTopLevelStructuredSingleClass() {
        // Mapping is a class which serializes as a dictionary through a single value container.
        let mapping = Mapping.testValue
        _testRoundTrip(of: mapping)
    }
    
    @Test func serializationTopLevelDeepStructuredType() {
        // Company is a type with fields which are Codable themselves.
        let company = Company.testValue
        _testRoundTrip(of: company)
    }
    
    @Test func serializationClassWhichSharesSerializerWithSuper() {
        // Employee is a type which shares its serializer & deserializer with its superclass, Person.
        let employee = Employee.testValue
        _testRoundTrip(of: employee)
    }
    
    @Test func serializationTopLevelNullableType() {
        // EnhancedBool is a type which serializes either as a Bool or as nil.
        _testRoundTrip(of: EnhancedBool.true, expectedJSON: "true".data(using: .utf8)!)
        _testRoundTrip(of: EnhancedBool.false, expectedJSON: "false".data(using: .utf8)!)
        _testRoundTrip(of: EnhancedBool.fileNotFound, expectedJSON: "null".data(using: .utf8)!)
    }
    
    @Test func serializationTopLevelArrayOfInt() throws {
        let a = [1,2,3]
        let result1 = String(data: try JSONSerializer().serialize(a), encoding: .utf8)
        #expect(result1 == "[1,2,3]")
        
        let b : [Int] = []
        let result2 = String(data: try JSONSerializer().serialize(b), encoding: .utf8)
        #expect(result2 == "[]")
    }
    
    @Test func prettyPrintedEmptyContainers() throws {
        let pretty = JSONSerializer(options: .init(pretty: true))
        func string(_ value: some JSONSerializable) throws -> String {
            String(decoding: try pretty.serialize(value), as: UTF8.self)
        }
        #expect(try string([Int]()) == "[]")
        #expect(try string([[Int]]()) == "[]")
        #expect(try string([[Int](), [1]]) == "[\n  [],\n  [\n    1\n  ]\n]")
        #expect(try string(["a": [Int]()]) == "{\n  \"a\" : []\n}")
        #expect(try string([String: Int]()) == "{}")
        #expect(try string(["a": [String: Int](), "b": [String: Int]()].count) == "2")
    }
    
    // TODO: Test Configurations
    //    @Test func serializationTopLevelWithConfiguration() throws {
    //        // RoundTripTypeWithConfiguration is a struct that conforms to RoundTripWithConfiguration
    //        let value = RoundTripTypeWithConfiguration.testValue
    //        let serializer = JSONEncoder()
    //        let deserializer = JSONDecoder()
    //
    //        var deserialized = try deserializer.decode(RoundTripTypeWithConfiguration.self, from: try serializer.encode(value, configuration: .init(1)), configuration: .init(1))
    //        #expect(deserialized == value)
    //        deserialized = try deserializer.decode(RoundTripTypeWithConfiguration.self, from: try serializer.encode(value, configuration: RoundTripTypeWithConfiguration.ConfigProviding.self), configuration: RoundTripTypeWithConfiguration.ConfigProviding.self)
    //        #expect(deserialized == value)
    //    }
        
    // MARK: - Non-Conforming Floating Point Strategy Tests
    @Test func serializationNonConformingFloats() {
        _testSerializeFailure(of: Float.infinity)
        _testSerializeFailure(of: Float.infinity)
        _testSerializeFailure(of: -Float.infinity)
        _testSerializeFailure(of: Float.nan)
        
        _testSerializeFailure(of: Double.infinity)
        _testSerializeFailure(of: -Double.infinity)
        _testSerializeFailure(of: Double.nan)
        
        // Optional Floats/Doubles should serialize the same way.
        _testSerializeFailure(of: Optional(Float.infinity))
        _testSerializeFailure(of: Optional(-Float.infinity))
        _testSerializeFailure(of: Optional(Float.nan))
        
        _testSerializeFailure(of: Optional(Double.infinity))
        _testSerializeFailure(of: Optional(-Double.infinity))
        _testSerializeFailure(of: Optional(Double.nan))
    }
    
    @Test func serializationNonConformingFloatStrings() {
        let serializationStrategy: JSONSerializer.Options.NonConformingFloatSerializationStrategy = .convertToString(positiveInfinity: "INF", negativeInfinity: "-INF", nan: "NaN")
        let deserializationStrategy: JSONDeserializer.Options.NonConformingFloatDeserializationStrategy = .convertFromString(positiveInfinity: "INF", negativeInfinity: "-INF", nan: "NaN")
        
        _testRoundTrip(of: Float.infinity,
                       expectedJSON: "\"INF\"".data(using: .utf8)!,
                       serializerOptions: .init(nonConformingFloatSerializationStrategy: serializationStrategy),
                       deserializerOptions: .init(nonConformingFloatDeserializationStrategy: deserializationStrategy))
        _testRoundTrip(of: -Float.infinity,
                       expectedJSON: "\"-INF\"".data(using: .utf8)!,
                       serializerOptions: .init(nonConformingFloatSerializationStrategy: serializationStrategy),
                       deserializerOptions: .init(nonConformingFloatDeserializationStrategy: deserializationStrategy))
        
        // Since Float.nan != Float.nan, we have to use a placeholder that'll serialize NaN but actually round-trip.
        _testRoundTrip(of: FloatNaNPlaceholder(),
                       expectedJSON: "\"NaN\"".data(using: .utf8)!,
                       serializerOptions: .init(nonConformingFloatSerializationStrategy: serializationStrategy),
                       deserializerOptions: .init(nonConformingFloatDeserializationStrategy: deserializationStrategy))
        
        _testRoundTrip(of: Double.infinity,
                       expectedJSON: "\"INF\"".data(using: .utf8)!,
                       serializerOptions: .init(nonConformingFloatSerializationStrategy: serializationStrategy),
                       deserializerOptions: .init(nonConformingFloatDeserializationStrategy: deserializationStrategy))
        _testRoundTrip(of: -Double.infinity,
                       expectedJSON: "\"-INF\"".data(using: .utf8)!,
                       serializerOptions: .init(nonConformingFloatSerializationStrategy: serializationStrategy),
                       deserializerOptions: .init(nonConformingFloatDeserializationStrategy: deserializationStrategy))
        
        // Since Double.nan != Double.nan, we have to use a placeholder that'll serialize NaN but actually round-trip.
        _testRoundTrip(of: DoubleNaNPlaceholder(),
                       expectedJSON: "\"NaN\"".data(using: .utf8)!,
                       serializerOptions: .init(nonConformingFloatSerializationStrategy: serializationStrategy),
                       deserializerOptions: .init(nonConformingFloatDeserializationStrategy: deserializationStrategy))
        
        // Optional Floats and Doubles should serialize the same way.
        _testRoundTrip(of: Optional(Float.infinity),
                       expectedJSON: "\"INF\"".data(using: .utf8)!,
                       serializerOptions: .init(nonConformingFloatSerializationStrategy: serializationStrategy),
                       deserializerOptions: .init(nonConformingFloatDeserializationStrategy: deserializationStrategy))
        _testRoundTrip(of: Optional(-Float.infinity),
                       expectedJSON: "\"-INF\"".data(using: .utf8)!,
                       serializerOptions: .init(nonConformingFloatSerializationStrategy: serializationStrategy),
                       deserializerOptions: .init(nonConformingFloatDeserializationStrategy: deserializationStrategy))
        _testRoundTrip(of: Optional(Double.infinity),
                       expectedJSON: "\"INF\"".data(using: .utf8)!,
                       serializerOptions: .init(nonConformingFloatSerializationStrategy: serializationStrategy),
                       deserializerOptions: .init(nonConformingFloatDeserializationStrategy: deserializationStrategy))
        _testRoundTrip(of: Optional(-Double.infinity),
                       expectedJSON: "\"-INF\"".data(using: .utf8)!,
                       serializerOptions: .init(nonConformingFloatSerializationStrategy: serializationStrategy),
                       deserializerOptions: .init(nonConformingFloatDeserializationStrategy: deserializationStrategy))
    }
    
    // MARK: - Directly Serialized Array Tests
    
    @Test func directlySerializedArrays() {
        let serializationStrategy: JSONSerializer.Options.NonConformingFloatSerializationStrategy = .convertToString(positiveInfinity: "INF", negativeInfinity: "-INF", nan: "NaN")
        let deserializationStrategy: JSONDeserializer.Options.NonConformingFloatDeserializationStrategy = .convertFromString(positiveInfinity: "INF", negativeInfinity: "-INF", nan: "NaN")
        
        struct Arrays: JSONSerializable, JSONDeserializable, Equatable {
            let integers: [Int]
            let doubles: [Double]
            let strings: [String]
            
            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeDictionary(pairCount: 3) { dictSerializer throws(SerializationError) in
                    try dictSerializer.serialize(key: "integers", value: integers)
                    try dictSerializer.serialize(key: "doubles", value: doubles)
                    try dictSerializer.serialize(key: "strings", value: strings)
                }
            }
            
            static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Arrays {
                try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var integers: [Int]?
                    var doubles: [Double]?
                    var strings: [String]?
                    
                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "integers": integers = try valueDeserializer.deserialize([Int].self)
                        case "doubles": doubles = try valueDeserializer.deserialize([Double].self)
                        case "strings": strings = try valueDeserializer.deserialize([String].self)
                        default: break // Skip unknown keys
                        }
                        return false
                    }
                    
                    guard let integers, let doubles, let strings else {
                        throw .dataCorrupted()
                    }
                    return Arrays(integers: integers, doubles: doubles, strings: strings)
                }
            }
        }
        
        let value = Arrays(
            integers: [.min, 0, 42, .max],
            doubles: [42.0, 3.14, .infinity, -.infinity],
            strings: ["Hello", "World", "true", "0\n1", "\u{0008}"]
        )
        _testRoundTrip(of: value,
                       serializerOptions: .init(nonConformingFloatSerializationStrategy: serializationStrategy),
                       deserializerOptions: .init(nonConformingFloatDeserializationStrategy: deserializationStrategy))
        // TODO: Pretty-printing
        //        _testRoundTrip(of: value,
        //                       outputFormatting: .prettyPrinted,
        //                       serializerOptions: .init(nonConformingFloatSerializationStrategy: serializationStrategy),
        //                       deserializerOptions: .init(nonConformingFloatDeserializationStrategy: deserializationStrategy))
    }
    
    // MARK: - Type coercion
    @Test func typeCoercion() {
        _testRoundTripTypeCoercionFailure(of: [false, true], as: [Int].self)
        _testRoundTripTypeCoercionFailure(of: [false, true], as: [Int8].self)
        _testRoundTripTypeCoercionFailure(of: [false, true], as: [Int16].self)
        _testRoundTripTypeCoercionFailure(of: [false, true], as: [Int32].self)
        _testRoundTripTypeCoercionFailure(of: [false, true], as: [Int64].self)
        _testRoundTripTypeCoercionFailure(of: [false, true], as: [Int128].self)
        _testRoundTripTypeCoercionFailure(of: [false, true], as: [UInt].self)
        _testRoundTripTypeCoercionFailure(of: [false, true], as: [UInt8].self)
        _testRoundTripTypeCoercionFailure(of: [false, true], as: [UInt16].self)
        _testRoundTripTypeCoercionFailure(of: [false, true], as: [UInt32].self)
        _testRoundTripTypeCoercionFailure(of: [false, true], as: [UInt64].self)
        _testRoundTripTypeCoercionFailure(of: [false, true], as: [UInt128].self)
        _testRoundTripTypeCoercionFailure(of: [false, true], as: [Float].self)
        _testRoundTripTypeCoercionFailure(of: [false, true], as: [Double].self)
        _testRoundTripTypeCoercionFailure(of: [0, 1] as [Int], as: [Bool].self)
        _testRoundTripTypeCoercionFailure(of: [0, 1] as [Int8], as: [Bool].self)
        _testRoundTripTypeCoercionFailure(of: [0, 1] as [Int16], as: [Bool].self)
        _testRoundTripTypeCoercionFailure(of: [0, 1] as [Int32], as: [Bool].self)
        _testRoundTripTypeCoercionFailure(of: [0, 1] as [Int64], as: [Bool].self)
        _testRoundTripTypeCoercionFailure(of: [0, 1] as [Int128], as: [Bool].self)
        _testRoundTripTypeCoercionFailure(of: [0, 1] as [UInt], as: [Bool].self)
        _testRoundTripTypeCoercionFailure(of: [0, 1] as [UInt8], as: [Bool].self)
        _testRoundTripTypeCoercionFailure(of: [0, 1] as [UInt16], as: [Bool].self)
        _testRoundTripTypeCoercionFailure(of: [0, 1] as [UInt32], as: [Bool].self)
        _testRoundTripTypeCoercionFailure(of: [0, 1] as [UInt64], as: [Bool].self)
        _testRoundTripTypeCoercionFailure(of: [0, 1] as [UInt128], as: [Bool].self)
        _testRoundTripTypeCoercionFailure(of: [0.0, 1.0] as [Float], as: [Bool].self)
        _testRoundTripTypeCoercionFailure(of: [0.0, 1.0] as [Double], as: [Bool].self)
    }
    
    private func _test<T : Equatable & JSONDeserializable>(JSONString: String, to object: T, sourceLocation: SourceLocation = #_sourceLocation) {
        // TODO: Support all serializations.
        //        let encs : [String.Encoding] = [.utf8, .utf16BigEndian, .utf16LittleEndian, .utf32BigEndian, .utf32LittleEndian]
        let enc = String.Encoding.utf8
        let deserializer = JSONDeserializer()
        //        for enc in encs {
        let data = JSONString.data(using: enc)!
        let parsed : T
        do {
            parsed = try deserializer.deserialize(T.self, from: data)
        } catch {
            Issue.record("Failed to deserialize \(JSONString) with serialization \(enc): Error: \(error)", sourceLocation: sourceLocation)
            //                continue
            return
        }
        #expect(object == parsed, sourceLocation: sourceLocation)
        //        }
    }
    
    @Test func jsonEscapedSlashes() {
        _test(JSONString: "\"\\/test\\/path\"", to: "/test/path")
        _test(JSONString: "\"\\\\/test\\\\/path\"", to: "\\/test\\/path")
    }
    
    @Test func jsonEscapedForwardSlashes() {
        _testRoundTrip(of: ["/":1], expectedJSON:
"""
{"\\/":1}
""".data(using: .utf8)!)
    }
    
    @Test func jsonNonEscapedForwardSlashes() {
        _testRoundTrip(of: ["/":1], expectedJSON:
"""
{"/":1}
""".data(using: .utf8)!, serializerOptions: .init(withoutEscapingSlashes: true))
    }
    
    @Test func jsonUnicodeCharacters() {
        // UTF8:
        // E9 96 86 E5 B4 AC EB B0 BA EB 80 AB E9 A2 92
        // 閆崬밺뀫颒
        _test(JSONString: "[\"閆崬밺뀫颒\"]", to: ["閆崬밺뀫颒"])
        _test(JSONString: "[\"本日\"]", to: ["本日"])
    }
    
    @Test func jsonUnicodeEscapes() throws {
        let testCases = [
            // e-acute and greater-than-or-equal-to
            "\"\\u00e9\\u2265\"" : "é≥",
            
            // e-acute and greater-than-or-equal-to, surrounded by 42
            "\"42\\u00e942\\u226542\"" : "42é42≥42",
            
            // e-acute with upper-case hex
            "\"\\u00E9\"" : "é",
            
            // G-clef (UTF16 surrogate pair) 0x1D11E
            "\"\\uD834\\uDD1E\"" : "𝄞",
        ]
        for (input, expectedOutput) in testCases {
            _test(JSONString: input, to: expectedOutput)
        }
    }
    
    @Test func serializationJSONHexUnicodeEscapes() throws {
        let testCases = [
            "\u{0001}\u{0002}\u{0003}": "\"\\u0001\\u0002\\u0003\"",
            "\u{0010}\u{0018}\u{001f}": "\"\\u0010\\u0018\\u001f\"",
        ]
        for (string, json) in testCases {
            _testRoundTrip(of: string, expectedJSON: Data(json.utf8))
        }
    }
    
    @Test(arguments: [
        "\\uD834", "\\uD834hello", "hello\\uD834", "\\uD834\\u1221", "\\uD8", "\\uD834x\\uDD1E"
    ])
    func jsonBadUnicodeEscapes(str: String) {
        let data = str.data(using: .utf8)!
        #expect(throws: (any Error).self) {
            try JSONDeserializer().deserialize(String.self, from: data)
        }
    }
    
    @Test func nullByte() throws {
        let string = "abc\u{0000}def"
        let serializer = JSONSerializer()
        let deserializer = JSONDeserializer()
        
        let data = try serializer.serialize([string])
        let deserialized = try deserializer.deserialize([String].self, from: data)
        #expect([string] == deserialized)
        
        let data2 = try serializer.serialize([string:string])
        let deserialized2 = try deserializer.deserialize([String:String].self, from: data2)
        #expect([string:string] == deserialized2)
        
        struct Container: JSONSerializable, JSONDeserializable {
            let s: String
            
            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeDictionary(pairCount: 1) { dictSerializer throws(SerializationError) in
                    try dictSerializer.serialize(key: "s", value: s)
                }
            }
            
            static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Container {
                try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var s: String?
                    
                    if let key = try structDeserializer.nextKey() {
                        #expect(key == "s")
                        s = try structDeserializer.nextValue().deserialize(String.self)
                    }
                    
                    #expect(s != nil)
                    return Container(s: s!)
                }
            }
        }
        
        let data3 = try serializer.serialize(Container(s: string))
        let deserialized3 = try deserializer.deserialize(Container.self, from: data3)
        #expect(deserialized3.s == string)
    }
    
    @Test func superfluouslyEscapedCharacters() {
        let json = "[\"\\h\\e\\l\\l\\o\"]"
        #expect(throws: (any Error).self) {
            try JSONDeserializer().deserialize([String].self, from: json.data(using: .utf8)!)
        }
    }
    
    @Test func equivalentUTF8Sequences() throws {
        let json =
"""
{
  "caf\\u00e9" : true,
  "cafe\\u0301" : false
}
""".data(using: .utf8)!
        
        let dict = try JSONDeserializer().deserialize([String:Bool].self, from: json)
        #expect(dict.count == 1)
    }
    
    @Test func jsonControlCharacters() {
        let array = [
            "\\u0000", "\\u0001", "\\u0002", "\\u0003", "\\u0004",
            "\\u0005", "\\u0006", "\\u0007", "\\b",     "\\t",
            "\\n",     "\\u000b", "\\f",     "\\r",     "\\u000e",
            "\\u000f", "\\u0010", "\\u0011", "\\u0012", "\\u0013",
            "\\u0014", "\\u0015", "\\u0016", "\\u0017", "\\u0018",
            "\\u0019", "\\u001a", "\\u001b", "\\u001c", "\\u001d",
            "\\u001e", "\\u001f", " "
        ]
        for (ascii, json) in zip(0...0x20, array) {
            let quotedJSON = "\"\(json)\""
            let expectedResult = String(Character(UnicodeScalar(ascii)!))
            _test(JSONString: quotedJSON, to: expectedResult)
        }
    }
    
    @Test func jsonNumberFragments() {
        let array = ["0 ", "1.0 ", "0.1 ", "1e3 ", "-2.01e-3 ", "0", "1.0", "1e3", "-2.01e-3", "0e-10"]
        let expected = [0, 1.0, 0.1, 1000, -0.00201, 0, 1.0, 1000, -0.00201, 0]
        for (json, expected) in zip(array, expected) {
            _test(JSONString: json, to: expected)
        }
    }
    
    @Test func integerZeroAtEndOfArray() {
        _testRoundTrip(of: [0] as [Int])
        _testRoundTrip(of: [1, 0] as [UInt8])
    }
    
    // TODO: The "2s" example is concerning.
    @Test(arguments: ["0.", "1e ", "-2.01e- ", "+", "2.01e-1234", "+2.0q", "2s", "NaN", "nan", "Infinity", "inf", "-", "0x42", "1.e2"])
    func invalidJSONNumbersFailAsExpected(json: String) {
        let data = json.data(using: .utf8)!
        #expect(throws: (any Error).self, "Expected error for input \"\(json)\"") {
            _ = try JSONDeserializer().deserialize(Float.self, from: data)
        }
    }
    
    func _checkExpectedThrownDataCorruptionDebugDescription(contains substring: String, sourceLocation: SourceLocation = #_sourceLocation, closure: () throws -> Void) {
        do {
            try closure()
            Issue.record("Expected failure containing string: \"\(substring)\"", sourceLocation: sourceLocation)
        } catch let error as DeserializationError {
            guard case .dataCorrupted = error.kind else {
                Issue.record("Unexpected DeserializationError type: \(error)", sourceLocation: sourceLocation)
                return
            }
            #expect(error.debugDescription.contains(substring))
        } catch {
            Issue.record("Unexpected error type: \(error)", sourceLocation: sourceLocation)
        }
    }
    
    @Test func topLevelFragmentsWithGarbage() {
        _checkExpectedThrownDataCorruptionDebugDescription(contains: "Unexpected character") {
            let _ = try JSONDeserializer().deserialize(Bool.self, from: "tru_".data(using: .utf8)!)
            //            let _ = try json5Deserializer.deserialize(Bool.self, from: "tru_".data(using: .utf8)!)
        }
        _checkExpectedThrownDataCorruptionDebugDescription(contains: "Unexpected character") {
            let _ = try JSONDeserializer().deserialize(Bool.self, from: "fals_".data(using: .utf8)!)
            //            let _ = try json5Deserializer.deserialize(Bool.self, from: "fals_".data(using: .utf8)!)
        }
        _checkExpectedThrownDataCorruptionDebugDescription(contains: "Unexpected character") {
            let _ = try JSONDeserializer().deserialize(Bool?.self, from: "nul_".data(using: .utf8)!)
            //            let _ = try json5Deserializer.deserialize(Bool?.self, from: "nul_".data(using: .utf8)!)
        }
    }
    
    @Test func topLevelNumberFragmentsWithJunkDigitCharacters() throws {
        let fullData = "3.141596".data(using: .utf8)!
        let partialData = fullData[0..<4]
        
        #expect(try 3.14 == JSONDeserializer().deserialize(Double.self, from: partialData))
    }
    
#if !os(Windows)
    @Test(.disabled("Overflows the stack on FreeBSD and Android; needs a thread with a larger stack"))
    @MainActor // Deeply recursive tests which requires running on the main thread which has a higher stack size limit
    func depthTraversal() {
        struct SuperNestedArray : JSONDeserializable {
            static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> SuperNestedArray {
                try deserializer.deserializeArray { arrayDeserializer throws(DeserializationError) in
                    _ = try arrayDeserializer.deserializeNext(SuperNestedArray.self)
                }
                return .init()
            }
        }
        
        let MAX_DEPTH = 512
        let jsonGood = String(repeating: "[", count: MAX_DEPTH / 2) + String(repeating: "]", count: MAX_DEPTH / 2)
        let jsonBad = String(repeating: "[", count: MAX_DEPTH + 1) + String(repeating: "]", count: MAX_DEPTH + 1)
        
        #expect(throws: Never.self) {
            try JSONDeserializer().deserialize(SuperNestedArray.self, from: jsonGood.data(using: .utf8)!)
        }
        #expect(throws: (any Error).self) {
            try JSONDeserializer().deserialize(SuperNestedArray.self, from: jsonBad.data(using: .utf8)!)
        }
        
    }
#endif
    
    // MARK: - Trailing Comma Tests
    // Trailing commas aren't valid JSON and should never be emitted, but are syntactically unambiguous and are allowed by
    // most parsers for ease of use. Each test below exercises a distinct code path in JSONParserDeserializer.

    // Tests prepareForArrayElement (JSONDeserializable path) and prepareForDictKey (CommonDeserializable [String:V] path)
    @Test func trailingComma_dictionaryOfArrays() throws {
        let json = "{\"key\" : [ true, ],}"
        let data = Data(json.utf8)

        let result = try JSONDeserializer().deserialize([String:[Bool]].self, from: data)
        #expect(result == ["key" : [true]])
    }

    // Tests prepareForArrayElement via deserialize([Element].Type) with JSONDeserializable elements
    @Test func trailingComma_topLevelArray() throws {
        let json = "[1, 2, 3,]"
        let data = Data(json.utf8)

        let result = try JSONDeserializer().deserialize([Int].self, from: data)
        #expect(result == [1, 2, 3])
    }

    // Tests prepareForArrayElement via ArrayDeserializer.deserializeEachElement
    @Test func trailingComma_arrayDeserializer() throws {
        struct Counter: JSONDeserializable, Equatable {
            let count: Int

            static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Counter {
                var count = 0
                try deserializer.deserializeArray { arrayDeserializer throws(DeserializationError) in
                    try arrayDeserializer.deserializeEachElement { elementDeserializer throws(DeserializationError) in
                        _ = try elementDeserializer.deserialize(Int.self)
                        count += 1
                    }
                }
                return Counter(count: count)
            }
        }
        let json = "[10, 20,]"
        let data = Data(json.utf8)

        let result = try JSONDeserializer().deserialize(Counter.self, from: data)
        #expect(result == Counter(count: 2))
    }

    // Tests StructDeserializer.deserializeEachKeyAndValue (the most common struct deserialization path)
    @Test func trailingComma_structDeserializeEachKeyAndValue() throws {
        let json = "{\"name\" : \"Alice\", \"age\" : 30,}"
        let data = Data(json.utf8)

        let result = try JSONDeserializer().deserialize(SimpleStruct.self, from: data)
        #expect(result == SimpleStruct(name: "Alice", age: 30))
    }

    // Tests StructDeserializer.expectField comma handling
    @Test func trailingComma_structDeserializeExpectedOrderField() throws {
        struct Ordered: JSONDeserializable, Equatable {
            let x: Int
            let y: Int
            
            enum Field: JSONOptimizedDeserializationField {
                case x
                case y
                
                var staticString: StaticString {
                    switch self {
                    case .x: "x"
                    case .y: "y"
                    }
                }
                
                static func field(for key: UTF8Span) throws(Serialization.DeserializationError) -> Ordered.Field {
                    switch UTF8SpanComparator(key) {
                    case "x": .x
                    case "y": .y
                    default: throw .unknownKey(key)
                    }
                }
            }

            static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Ordered {
                try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var x: Int?
                    var y: Int?

                    var unused = true
                    if let valueDeserializer = try structDeserializer.expectField(Field.x, inOrder: &unused) {
                        x = try valueDeserializer.deserialize(Int.self)
                    }
                    if let valueDeserializer = try structDeserializer.expectField(Field.y, inOrder: &unused) {
                        y = try valueDeserializer.deserialize(Int.self)
                    }

                    guard let x, let y else {
                        throw .dataCorrupted()
                    }
                    return Ordered(x: x, y: y)
                }
            }
        }
        let json = "{\"x\": 1, \"y\": 2,}"
        let data = Data(json.utf8)

        let result = try JSONDeserializer().deserialize(Ordered.self, from: data)
        #expect(result == Ordered(x: 1, y: 2))
    }

    // Tests StructDeserializer.deserializeEachField (FieldDeserializer path, used by macro-generated code)
    @Test func trailingComma_structDeserializeEachField() throws {
        struct FieldBased: JSONDeserializable, Equatable {
            let a: Int
            let b: String

            enum Fields: JSONOptimizedDeserializationField {
                case a
                case b

                static func field(for key: UTF8Span) throws(DeserializationError) -> Self {
                    switch UTF8SpanComparator(key) {
                    case "a": .a
                    case "b": .b
                    default: throw .unknownKey(key)
                    }
                }

                @inline(__always)
                var staticString: StaticString {
                    switch self {
                    case .a: "a"
                    case .b: "b"
                    }
                }
            }

            static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> FieldBased {
                try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var a: Int?
                    var b: String?
                    var key: Fields?

                    try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                        key = try fieldDeserializer.deserialize(Fields.self)
                    } andValue: { valueDeserializer throws(DeserializationError) in
                        switch key! {
                        case .a: a = try valueDeserializer.deserialize(Int.self)
                        case .b: b = try valueDeserializer.deserialize(String.self)
                        }
                    }

                    guard let a, let b else {
                        throw .dataCorrupted()
                    }
                    return FieldBased(a: a, b: b)
                }
            }
        }
        let json = "{\"a\": 42, \"b\": \"hello\",}"
        let data = Data(json.utf8)

        let result = try JSONDeserializer().deserialize(FieldBased.self, from: data)
        #expect(result == FieldBased(a: 42, b: "hello"))
    }

    // Tests Data deserialized via deferredToData (which uses deserialize([UInt8].self) -> prepareForArrayElement)
    @Test func trailingComma_dataByteArray() throws {
        let json = "[72, 101, 108, 108, 111,]"
        let data = Data(json.utf8)
        let deserializer = JSONDeserializer()

        let result = try deserializer.deserialize(Data.self, from: data)
        #expect(result == Data([72, 101, 108, 108, 111]))
    }

    // Tests prepareForDictKey (used by [Key:Value] dictionary deserialization for CommonDeserializable values)
    @Test func trailingComma_topLevelDictionary() throws {
        let json = "{\"a\": 1, \"b\": 2,}"
        let data = Data(json.utf8)

        let result = try JSONDeserializer().deserialize([String: Int].self, from: data)
        #expect(result == ["a": 1, "b": 2])
    }

    // Tests nested trailing commas at multiple levels simultaneously
    @Test func trailingComma_nestedContainers() throws {
        let json = "{\"person\": {\"name\": \"Bob\", \"age\": 25,}, \"metadata\": {\"role\": \"dev\",},}"
        let data = Data(json.utf8)

        let result = try JSONDeserializer().deserialize(NestedStruct.self, from: data)
        #expect(result == NestedStruct(
            person: SimpleStruct(name: "Bob", age: 25),
            metadata: ["role": "dev"]
        ))
    }

    // Tests that a trailing comma in an empty container is rejected (not a trailing comma — it's a leading comma)
    @Test func trailingComma_emptyArrayRejects() throws {
        let json = "[,]"
        let data = Data(json.utf8)

        #expect(throws: (any Error).self) {
            try JSONDeserializer().deserialize([Int].self, from: data)
        }
    }

    // Tests that a trailing comma in an empty object is rejected
    @Test func trailingComma_emptyObjectRejects() throws {
        let json = "{,}"
        let data = Data(json.utf8)

        #expect(throws: (any Error).self) {
            try JSONDeserializer().deserialize([String: Int].self, from: data)
        }
    }
    
    @Test func whitespaceOnlyData() {
        let data = " ".data(using: .utf8)!
        #expect(throws: (any Error).self) {
            try JSONDeserializer().deserialize(Int.self, from: data)
        }
    }
    
    @Test func smallFloatNumber() {
        _testRoundTrip(of: [["magic_number" : 7.45673334164903e-115]])
    }
    
    @Test func largeIntegerNumber() throws {
        let num : UInt64 = 6032314514195021674
        let json = "{\"a\":\(num)}"
        let data = json.data(using: .utf8)!
        
        let result = try JSONDeserializer().deserialize([String:UInt64].self, from: data)
        let number = try #require(result["a"])
        #expect(number == num)
    }
    
    @Test func largeIntegerNumberIsNotRoundedToNearestDoubleWhenDeserializationAsAnInteger() {
        #expect(Double(sign: .plus, exponent: 63, significand: 1).ulp == 2048)
        #expect(Double(sign: .plus, exponent: 64, significand: 1).ulp == 4096)
        
        let int64s: [(String, Int64?)] = [
            ("-9223372036854776833", nil),            // -2^63 - 1025 (Double: -2^63 - 2048)
            ("-9223372036854776832", nil),            // -2^63 - 1024 (Double: -2^63)
            ("-9223372036854775809", nil),            // -2^63 - 1    (Double: -2^63)
            ("-9223372036854775808", Int64.min),      // -2^63        (Double: -2^63)
            
            ( "9223372036854775807", Int64.max),      //  2^63 - 1    (Double:  2^63)
            ( "9223372036854775808", nil),            //  2^63        (Double:  2^63)
            ( "9223372036854776832", nil),            //  2^63 + 1024 (Double:  2^63)
            ( "9223372036854776833", nil),            //  2^63 + 1025 (Double:  2^63 + 2048)
        ]
        
        let uint64s: [(String, UInt64?)] = [
            ( "9223372036854775807", 1 << 63 - 0001), //  2^63 - 1    (Double:  2^63)
            ( "9223372036854775808", 1 << 63 + 0000), //  2^63        (Double:  2^63)
            ( "9223372036854776832", 1 << 63 + 1024), //  2^63 + 1024 (Double:  2^63)
            ( "9223372036854776833", 1 << 63 + 1025), //  2^63 + 1025 (Double:  2^63 + 2048)
            
            ("18446744073709551615", UInt64.max),     //  2^64 - 1    (Double:  2^64)
            ("18446744073709551616", nil),            //  2^64        (Double:  2^64)
            ("18446744073709553664", nil),            //  2^64 + 2048 (Double:  2^64)
            ("18446744073709553665", nil),            //  2^64 + 2049 (Double:  2^64 + 4096)
        ]
        
        // TODO: Enable after json5 support.
        //        for json5 in [true, false] {
        let deserializer = JSONDeserializer()
        //            deserializer.allowsJSON5 = json5
        
        for (json, value) in int64s {
            let result = try? deserializer.deserialize(Int64.self, from: json.data(using: .utf8)!)
            #expect(result == value, "Unexpected \(deserializer) result for input \"\(json)\"")
        }
        
        for (json, value) in uint64s {
            let result = try? deserializer.deserialize(UInt64.self, from: json.data(using: .utf8)!)
            #expect(result == value, "Unexpected \(deserializer) result for input \"\(json)\"")
        }
        //        }
    }
    
    @Test func roundTrippingExtremeValues() {
        struct Numbers : JSONSerializable, JSONDeserializable, Equatable {
            let floats : [Float]
            let doubles : [Double]
            
            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeDictionary(pairCount: 2) { dictSerializer throws(SerializationError) in
                    try dictSerializer.serialize(key: "floats", value: floats)
                    try dictSerializer.serialize(key: "doubles", value: doubles)
                }
            }
            
            static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Numbers {
                try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var floats: [Float]?
                    var doubles: [Double]?
                    
                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "floats": floats = try valueDeserializer.deserialize([Float].self)
                        case "doubles": doubles = try valueDeserializer.deserialize([Double].self)
                        default: break // Skip unknown keys
                        }
                        return false
                    }
                    
                    guard let floats, let doubles else {
                        throw .dataCorrupted()
                    }
                    return Numbers(floats: floats, doubles: doubles)
                }
            }
        }
        
        let testValue = Numbers(floats: [.greatestFiniteMagnitude, .leastNormalMagnitude], doubles: [.greatestFiniteMagnitude, .leastNormalMagnitude])
        _testRoundTrip(of: testValue)
    }
    
    @Test func roundTrippingInt128() {
        for i128 in [Int128.min,
                        Int128.min + 1,
                        -0x1_0000_0000_0000_0000,
                        0x0_8000_0000_0000_0000,
                        -1,
                        0,
                        0x7fff_ffff_ffff_ffff,
                        0x8000_0000_0000_0000,
                        0xffff_ffff_ffff_ffff,
                        0x1_0000_0000_0000_0000,
                     .max] {
            _testRoundTrip(of: i128)
        }
    }

    @Test func int128SlowPath() throws {
        let deserializer = JSONDeserializer()
        let work: [Int128] = [0, 1, -1, 256, -256, 65536, -65536]
        for value in work {
            // force the slow-path by appending ".0"
            let json = "\(value).0".data(using: .utf8)!
            #expect(try value == deserializer.deserialize(Int128.self, from: json))
        }
        // These should work, but making them do so probably requires
        // rewriting the slow path to use a dedicated parser. For now,
        // we ensure that they throw instead of returning some bogus
        // result.
        let shouldWorkButDontYet: [Int128] = [
            18446744073709551615, -18446744073709551615, // These values work in JSONDecoder because of its Decimal fallback.
            .min, -18446744073709551616, 18446744073709551616, .max
        ]
        for value in shouldWorkButDontYet {
            let json = "\(value).0".data(using: .utf8)!
            #expect(throws: (any Error).self) {
                try deserializer.deserialize(Int128.self, from: json)
            }
        }
    }

    @Test func roundTrippingUInt128() {
        for u128 in [UInt128.zero,
                     1,
                     0x0000_0000_0000_0000_7fff_ffff_ffff_ffff,
                     0x0000_0000_0000_0000_8000_0000_0000_0000,
                     0x0000_0000_0000_0000_ffff_ffff_ffff_ffff,
                     0x0000_0000_0000_0001_0000_0000_0000_0000,
                     0x7fff_ffff_ffff_ffff_ffff_ffff_ffff_ffff,
                     0x8000_0000_0000_0000_0000_0000_0000_0000,
                     .max] {
            _testRoundTrip(of: u128)
        }
    }

    @Test func uint128SlowPath() throws {
        let deserializer = JSONDeserializer()
        let work: [UInt128] = [0, 1, 256, 65536]
        for value in work {
            // force the slow-path by appending ".0"
            let json = "\(value).0".data(using: .utf8)!
            #expect(try value == deserializer.deserialize(UInt128.self, from: json))
        }
        // These should work, but making them do so probably requires
        // rewriting the slow path to use a dedicated parser. For now,
        // we ensure that they throw instead of returning some bogus
        // result.
        let shouldWorkButDontYet: [UInt128] = [
            18446744073709551615, // This value works in JSONDecoder because of its Decimal fallback.
            18446744073709551616, .max
        ]
        for value in shouldWorkButDontYet {
            let json = "\(value).0".data(using: .utf8)!
            #expect(throws: (any Error).self) {
                try deserializer.deserialize(UInt128.self, from: json)
            }
        }
    }
    
    @Test func roundTrippingDoubleValues() {
        struct Numbers : JSONSerializable, JSONDeserializable, Equatable {
            let doubles : [String:Double]
            let fullNumbers : [String:JSONPrimitive] // TODO: This was Decimal, but we don't currently have Decimal support built in to JSONDeserializer.
            
            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeDictionary(pairCount: 2) { dictSerializer throws(SerializationError) in
                    try dictSerializer.serialize(key: "doubles", value: doubles)
                    try dictSerializer.serialize(key: "fullNumbers", value: fullNumbers)
                }
            }
            
            static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Numbers {
                try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var doubles: [String:Double]?
                    var fullNumbers: [String:JSONPrimitive]?
                    
                    try structDeserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                        switch key {
                        case "doubles": doubles = try valueDeserializer.deserialize([String:Double].self)
                        case "fullNumbers": fullNumbers = try valueDeserializer.deserialize([String:JSONPrimitive].self)
                        default: break // Skip unknown keys
                        }
                        return false
                    }
                    
                    guard let doubles, let fullNumbers else {
                        throw .dataCorrupted()
                    }
                    return Numbers(doubles: doubles, fullNumbers: fullNumbers)
                }
            }
        }
        let testValue = Numbers(
            doubles: [
                "-55.66" : -55.66,
                "-9.81" : -9.81,
                "-0.284" : -0.284,
                "-3.4028234663852886e+38" : Double(-Float.greatestFiniteMagnitude),
                "-1.1754943508222875e-38" : Double(-Float.leastNormalMagnitude),
                "-1.7976931348623157e+308" : -.greatestFiniteMagnitude,
                "-2.2250738585072014e-308" : -.leastNormalMagnitude,
                "0.000001" : 0.000001,
            ],
            fullNumbers: [
                "1.234567891011121314" : JSONPrimitive.number(.init(extendedPrecisionRepresentation: "1.234567891011121314")),
                "-1.234567891011121314" : JSONPrimitive.number(.init(extendedPrecisionRepresentation: "-1.234567891011121314")),
                "0.1234567891011121314" : JSONPrimitive.number(.init(extendedPrecisionRepresentation: "0.1234567891011121314")),
                "-0.1234567891011121314" : JSONPrimitive.number(.init(extendedPrecisionRepresentation: "-0.1234567891011121314")),
                "123.4567891011121314e-100" : JSONPrimitive.number(.init(extendedPrecisionRepresentation: "123.4567891011121314e-100")),
                "-123.4567891011121314e-100" : JSONPrimitive.number(.init(extendedPrecisionRepresentation: "-123.4567891011121314e-100")),
                "11234567891011121314e-100" : JSONPrimitive.number(.init(extendedPrecisionRepresentation: "1234567891011121314e-100")),
                "-1234567891011121314e-100" : JSONPrimitive.number(.init(extendedPrecisionRepresentation: "-1234567891011121314e-100")),
                "0.1234567891011121314e-100" : JSONPrimitive.number(.init(extendedPrecisionRepresentation: "0.1234567891011121314e-100")),
                "-0.1234567891011121314e-100" : JSONPrimitive.number(.init(extendedPrecisionRepresentation: "-0.1234567891011121314e-100")),
                "3.14159265358979323846264338327950288419" : JSONPrimitive.number(.init(extendedPrecisionRepresentation: "3.14159265358979323846264338327950288419")),
                "2.71828182845904523536028747135266249775" : JSONPrimitive.number(.init(extendedPrecisionRepresentation: "2.71828182845904523536028747135266249775")),
                "440474310512876335.18692524723746578303827301433673643795" : JSONPrimitive.number(.init(extendedPrecisionRepresentation: "440474310512876335.18692524723746578303827301433673643795"))
            ]
        )
        _testRoundTrip(of: testValue)
    }
    
    @Test func deserializeLargeDoubleAsInteger() throws {
        let data = try JSONSerializer().serialize(Double.greatestFiniteMagnitude)
        #expect(throws: (any Error).self) {
            try JSONDeserializer().deserialize(UInt64.self, from: data)
        }
    }
    
    @Test func hexadecimalNumberInFloatingPointFieldThrows() {
        #expect(throws: (any Error).self) {
            try JSONDeserializer().deserialize([Double].self, from: Data("[0x1]".utf8))
        }
        #expect(throws: (any Error).self) {
            try JSONDeserializer().deserialize([Float].self, from: Data("[-0X1]".utf8))
        }
    }
    
    @Test func negativeNumberInUnsignedFieldThrows() throws {
        #expect(throws: (any Error).self) { try JSONDeserializer().deserialize(UInt.self, from: Data("-5".utf8)) }
        #expect(throws: (any Error).self) { try JSONDeserializer().deserialize(UInt8.self, from: Data("-5".utf8)) }
        #expect(throws: (any Error).self) { try JSONDeserializer().deserialize(UInt64.self, from: Data("-5".utf8)) }
        #expect(throws: (any Error).self) { try JSONDeserializer().deserialize([UInt].self, from: Data("[-7]".utf8)) }
        #expect(throws: (any Error).self) { try JSONDeserializer().deserialize([UInt].self, from: Data("[-12]".utf8)) }
        // Like Foundation's JSONDecoder, negative zero is zero.
        #expect(try JSONDeserializer().deserialize(UInt.self, from: Data("-0".utf8)) == 0)
        #expect(try JSONDeserializer().deserialize([UInt8].self, from: Data("[-0]".utf8)) == [0])
    }
    
    @Test func notRepresentableNumberErrorIncludesSign() {
        do {
            _ = try JSONDeserializer().deserialize(UInt.self, from: Data("-12".utf8))
            Issue.record("Expected an error")
        } catch {
            #expect("\(error)".contains("-12"))
        }
    }
    
    struct NumberProbe: JSONDeserializable {
        static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> NumberProbe {
            _ = try deserializer.deserializeNumber()
            return NumberProbe()
        }
    }
    
    @Test func deserializeNumberOnNonNumberThrows() {
        for json in [#""abc""#, "true", "null", "[1]"] {
            #expect(throws: (any Error).self) {
                try JSONDeserializer().deserialize(NumberProbe.self, from: Data(json.utf8))
            }
        }
        #expect(throws: Never.self) {
            try JSONDeserializer().deserialize(NumberProbe.self, from: Data("-1.5e3".utf8))
        }
    }
    
    // Windows doesn't have thread-specific newlocale/uselocale which are important for running these tests in parallel.
#if !os(Windows)
    
    static func hasLocales() -> Bool {
        // The system must have a non-English, non-POSIX locale to test this behavior.
        guard let frLocale = newlocale(LC_ALL, "fr_FR", nil) else { return false }
        defer { freelocale(frLocale) }
#if os(Windows)
        let enLocale = newlocale(LC_ALL, "en_US", nil)
#else
        let enLocale = newlocale(LC_ALL, "en_US_POSIX", nil)
#endif
        guard let enLocale else { return false }
        defer { freelocale(enLocale) }
        return true
    }
    
    @Test(.enabled(if: hasLocales()))
    func localeDecimalPolicyIndependence() throws {
        guard let frLocale = newlocale(LC_ALL, "fr_FR", nil) else {
            return
        }
        defer { freelocale(frLocale) }
        
#if os(Windows)
        let enLocale = newlocale(LC_ALL, "en_US", nil)
#else
        let enLocale = newlocale(LC_ALL, "en_US_POSIX", nil)
#endif
        guard let enLocale else {
            return
        }
        defer { freelocale(enLocale) }
        
        let orig = ["decimalValue": 1.1]
        
        let prevLocale = uselocale(frLocale)
        defer { uselocale(prevLocale) }
        
        let data = try JSONSerializer().serialize(orig)
        
        uselocale(enLocale)
        let deserialized = try JSONDeserializer().deserialize(type(of: orig).self, from: data)
        
        #expect(orig == deserialized)
    }

#if canImport(Darwin) || os(Linux) || os(FreeBSD)
    /// Runs `body` with this thread's C locale set to a decimal-comma locale, or returns false if none is installed.
    /// `uselocale` only affects the calling thread, so this is safe while other tests run in parallel.
    static func withDecimalCommaLocale(_ body: () throws -> Void) rethrows -> Bool {
        let mask = LC_NUMERIC_MASK
        for name in ["de_DE.UTF-8", "fr_FR.UTF-8", "de_DE", "fr_FR"] {
            guard let locale = newlocale(mask, name, nil) else { continue }
            defer { freelocale(locale) }
            let previous = uselocale(locale)
            defer { uselocale(previous) }
            // Make sure the locale really uses a decimal comma.
            var end: UnsafeMutablePointer<CChar>? = nil
            let value = "1,5".withCString { strtod($0, &end) }
            guard value == 1.5 else { continue }
            try body()
            return true
        }
        return false
    }

    // strtod follows the C locale's decimal separator (#37).
    @Test func decimalCommaLocaleDoesNotAffectParsing() throws {
        let ran = try Self.withDecimalCommaLocale { () throws in
            #expect(try JSONDeserializer().deserialize(Double.self, from: Array("1.5".utf8).span.bytes) == 1.5)
            #expect(try JSONDeserializer().deserialize(Float.self, from: Array("1.5".utf8).span.bytes) == 1.5)
            #expect(try JSONDeserializer().deserialize([String: Double].self, from: Array(#"{"value":0.25}"#.utf8).span.bytes) == ["value": 0.25])
            #expect(try JSONDeserializer().deserialize([Float].self, from: Array("[1.5,-2.25e1]".utf8).span.bytes) == [1.5, -22.5])
            // Under a decimal-comma locale, strtod would read "1,5" as one number, past the end of "1".
            #expect(try JSONDeserializer().deserialize([Double].self, from: Array("[1,5]".utf8).span.bytes) == [1, 5])
            #expect(try JSONDeserializer().deserialize([Float].self, from: Array("[1,5]".utf8).span.bytes) == [1, 5])
            #expect(throws: DeserializationError.self) {
                try JSONDeserializer().deserialize(Double.self, from: Array("1,5".utf8).span.bytes)
            }
        }
        if !ran {
            print("Skipping \(#function): no decimal-comma locale is installed")
        }
    }
#endif
#endif
    
    @Test func whitespace() {
        let tests : [(json: String, expected: [String:Bool])] = [
            ("{\"v\"\n : true}",   ["v":true]),
            ("{\"v\"\r\n : true}", ["v":true]),
            ("{\"v\"\r : true}",   ["v":true])
        ]
        for test in tests {
            let data = test.json.data(using: .utf8)!
            let deserialized = try! JSONDeserializer().deserialize([String:Bool].self, from: data)
            #expect(test.expected == deserialized)
        }
    }
    
    // TODO: Support assumesTopLevelDictionary?
    //    @Test func assumesTopLevelDictionary() throws {
    //        let deserializer = JSONDecoder()
    //        deserializer.assumesTopLevelDictionary = true
    //
    //        let json = "\"x\" : 42"
    //        var result = try deserializer.decode([String:Int].self, from: json.data(using: .utf8)!)
    //        #expect(result == ["x" : 42])
    //
    //        let jsonWithBraces = "{\"x\" : 42}"
    //        result = try deserializer.decode([String:Int].self, from: jsonWithBraces.data(using: .utf8)!)
    //        #expect(result == ["x" : 42])
    //
    //        result = try deserializer.decode([String:Int].self, from: Data())
    //        #expect(result == [:])
    //
    //        let jsonWithEndBraceOnly = "\"x\" : 42}"
    //        #expect(throws: (any Error).self) {
    //            try deserializer.deserialize([String:Int].self, from: jsonWithEndBraceOnly.data(using: .utf8)!)
    //        }
    //
    //        let jsonWithStartBraceOnly = "{\"x\" : 42"
    //        #expect(throws: (any Error).self) {
    //            try deserializer.deserialize([String:Int].self, from: jsonWithStartBraceOnly.data(using: .utf8)!)
    //        }
    //
    //    }
    
    // TODO: Support BOM/serializations
    //    @Test func bomPrefixes() throws {
    //        let json = "\"👍🏻\""
    //        let deserializer = JSONDecoder()
    //
    //        // UTF-8 BOM
    //        let utf8_BOM = Data([0xEF, 0xBB, 0xBF])
    //        #expect(try "👍🏻" == deserializer.decode(String.self, from: utf8_BOM + json.data(using: .utf8)!))
    //
    //        // UTF-16 BE
    //        let utf16_BE_BOM = Data([0xFE, 0xFF])
    //        #expect(try "👍🏻" == deserializer.decode(String.self, from: utf16_BE_BOM + json.data(using: .utf16BigEndian)!))
    //
    //        // UTF-16 LE
    //        let utf16_LE_BOM = Data([0xFF, 0xFE])
    //        #expect(try "👍🏻" == deserializer.decode(String.self, from: utf16_LE_BOM + json.data(using: .utf16LittleEndian)!))
    //
    //        // UTF-32 BE
    //        let utf32_BE_BOM = Data([0x0, 0x0, 0xFE, 0xFF])
    //        #expect(try "👍🏻" == deserializer.decode(String.self, from: utf32_BE_BOM + json.data(using: .utf32BigEndian)!))
    //
    //        // UTF-32 LE
    //        let utf32_LE_BOM = Data([0xFE, 0xFF, 0, 0])
    //        #expect(try "👍🏻" == deserializer.decode(String.self, from: utf32_LE_BOM + json.data(using: .utf32LittleEndian)!))
    //
    //        // Try some mismatched BOMs
    //        #expect(throws: (any Error).self) {
    //            try deserializer.decode(String.self, from: utf32_LE_BOM + json.data(using: .utf32BigEndian)!)
    //        }
    //
    //        #expect(throws: (any Error).self) {
    //            try deserializer.decode(String.self, from: utf16_BE_BOM + json.data(using: .utf32LittleEndian)!)
    //        }
    //
    //        #expect(throws: (any Error).self) {
    //            try deserializer.decode(String.self, from: utf8_BOM + json.data(using: .utf16BigEndian)!)
    //        }
    //    }
    
    @Test func invalidUTF8AfterStringEscape() throws {
        let document = #""City:\nZürich""#
        let data = try #require(document.data(using: .isoLatin1))
        #expect(throws: DeserializationError.self) {
            try JSONDeserializer().deserialize(String.self, from: data)
        }
    }

    @Test func invalidKeyUTF8() {
        // {"key[255]":"value"}
        // The invalid UTF-8 byte sequence in the key should trigger a thrown error, not a crash.
        let data = Data([123, 34, 107, 101, 121, 255, 34, 58, 34, 118, 97, 108, 117, 101, 34, 125])
        struct Example: JSONDeserializable {
            let key: String
            
            static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Example {
                try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var key: String?
                    
                    try structDeserializer.deserializeEachKeyAndValue { keyName, valueDeserializer throws(DeserializationError) in
                        switch keyName {
                        case "key": key = try valueDeserializer.deserialize(String.self)
                        default: break // Skip unknown keys
                        }
                        return false
                    }
                    
                    guard let key else {
                        throw .dataCorrupted()
                    }
                    return Example(key: key)
                }
            }
        }
        #expect(throws: (any Error).self) {
            try JSONDeserializer().deserialize(Example.self, from: data)
        }
    }
    
    // A value that serializes nothing is written as an empty dictionary, as `JSONEncoder` does.
    @Test func typeSerializesNothing() {
        struct SerializesNothing : JSONSerializable {
            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                // Nothing.
            }
        }
        let enc = JSONSerializer()
        
        #expect(throws: Never.self) {
            let nothing = try enc.serialize(SerializesNothing())
            #expect("{}" == String(data: nothing, encoding: .utf8))
        }
        
        #expect(throws: Never.self) {
            let nothingArray = try enc.serialize([SerializesNothing(), SerializesNothing()])
            #expect("[{},{}]" == String(data: nothingArray, encoding: .utf8))
        }
        
        #expect(throws: Never.self) {
            let nothingDict = try enc.serialize(["test" : SerializesNothing()])
            #expect(#"{"test":{}}"# == String(data: nothingDict, encoding: .utf8))
        }
    }
    
    @Test func redundantKeys() throws {
        // NOTE: This API is different than Encodable. Redundant keys are ALL recorded in the output, unless the given serializer specifically states that it does the additional work to unique keys.
        struct RedundantSerialization : JSONSerializable {
            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeDictionary { dictSerializer throws(SerializationError) in
                    try dictSerializer.serialize(key: "key", value: 42)
                    try dictSerializer.serialize(key: "key", value: 67)
                }
            }
        }
        let data = try JSONSerializer().serialize(RedundantSerialization())
        #expect(String(data: data, encoding: .utf8) == (#"{"key":42,"key":67}"#))
    }
    
    // TODO: This is taken from the existing test suite, but seems very regression-test-y and not likely something I think we'd test for out the gate.
    @Test func serializationEmptyDictionaryWithNonstringKeyDoesRoundtrip() throws {
        struct Something: JSONSerializable, JSONDeserializable {
            struct Key: Hashable, SerializationStringKeyRepresentable {
                struct KeyDeserializationVisitor: DeserializationStringVisitor {
                    typealias DeserializedValue = Key
                    
                    public func visitString(_ string: String) throws(DeserializationError) -> DeserializedValue {
                        return .init(x: string)
                    }
                    
                    public func visitUTF8Bytes(_ buffer: UTF8Span) throws(DeserializationError) -> DeserializedValue {
                        return .init(x: String(copying: buffer))
                    }
                }
                
                static var serializationStringKeyVisitor: KeyDeserializationVisitor { KeyDeserializationVisitor() }
                
                func withSerializationStringUTF8Span<R, E>(_ body: (UTF8Span) throws(E) -> R) throws(E) -> R where E : Error {
                    try body(x.utf8Span)
                }
                
                var x: String
            }
            
            var dict: [Key: String]
            
            static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Something {
                var dict: [Key: String]?
                try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    if let key = try structDeserializer.nextKey() {
                        #expect(key == "dict")
                        dict = try structDeserializer.nextValue().deserialize([Key:String].self)
                    }
                }
                #expect(dict != nil)
                return .init(dict: dict!)
            }
            
            func serialize(to serializer: consuming some JSONSerializerProtocol & ~Copyable & ~Escapable) throws(SerializationError) {
                try serializer.serializeStruct(fieldCount: 1) { structSerializer throws(SerializationError) in
                    try structSerializer.serialize(key: "dict", value: self.dict)
                }
            }
        }
        
        let toSerialize = Something(dict: [:])
        let data = try JSONSerializer().serialize(toSerialize)
        let result = try JSONDeserializer().deserialize(Something.self, from: data)
        #expect(result.dict.count == 0)
    }
    
    @Test func deserializationStringExpectedType() {
        struct Test : JSONDeserializable {
            var key : String
            
            static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> Test {
                try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var key: String?
                    
                    try structDeserializer.deserializeEachKeyAndValue { keyName, valueDeserializer throws(DeserializationError) in
                        switch keyName {
                        case "key": key = try valueDeserializer.deserialize(String.self)
                        default: break // Skip unknown keys
                        }
                        return false
                    }
                    
                    guard let key else {
                        throw .dataCorrupted()
                    }
                    return Test(key: key)
                }
            }
        }
        
        let input = #"{"key": null}"#.data(using: .utf8)!
        #expect {
            _ = try JSONDeserializer().deserialize(Test.self, from: input)
        } throws: {
            return ($0 as! DeserializationError).debugDescription.contains("type mismatch: expected string")
        }
    }
    
    // TODO: Other serializations
    //    @Test func twoByteUTF16Inputs() throws {
    //        let json = "7"
    //        let deserializer = JSONDecoder()
    //
    //        #expect(try 7 == deserializer.deserialize(Int.self, from: json.data(using: .utf16BigEndian)!))
    //        #expect(try 7 == deserializer.decode(Int.self, from: json.data(using: .utf16LittleEndian)!))
    //    }
    
    private func _run_passTest<T:Codable & JSONSerializable & JSONDeserializable & Equatable>(name: String, json5: Bool = false, type: T.Type, sourceLocation: SourceLocation = #_sourceLocation) {
        let jsonData = testData(forResource: name, withExtension: json5 ? "json5" : "json" , subdirectory: json5 ? "JSON5/pass" : "JSON/pass")!
        
        let deserializer = JSONDeserializer()
        //        let deserializer = json5Deserializer
        
        let deserialized: T
        do {
            deserialized = try deserializer.deserialize(T.self, from: jsonData)
        } catch {
            Issue.record("Pass test \"\(name)\" failed with error: \(error)", sourceLocation: sourceLocation)
            return
        }
        
        // TODO: Pretty print
        //        let prettyPrintSerializer = JSONEncoder()
        //        prettyPrintSerializer.outputFormatting = .prettyPrinted
        
        for serializer in [JSONSerializer()/*, prettyPrintSerializer*/] {
            #expect(throws: Never.self, sourceLocation: sourceLocation) {
                let reserializedData = try serializer.serialize(deserialized)
                let redeserializedObjects = try deserializer.deserialize(T.self, from: reserializedData)
                #expect(deserialized == redeserializedObjects)
            }
        }
        
        #expect(throws: Never.self, sourceLocation: sourceLocation) {
            // TODO: json5
            let oldDeserializedJSON = try JSONDeserializer().deserialize(T.self, from: jsonData)
            #expect(oldDeserializedJSON == deserialized)
        }
    }
    
    @Test func jsonPassTests() {
        _run_passTest(name: "pass1-utf8", type: JSONPass.Test1.self)
        // TODO: Other serializations.
        //        _run_passTest(name: "pass1-utf16be", type: JSONPass.Test1.self)
        //        _run_passTest(name: "pass1-utf16le", type: JSONPass.Test1.self)
        //        _run_passTest(name: "pass1-utf32be", type: JSONPass.Test1.self)
        //        _run_passTest(name: "pass1-utf32le", type: JSONPass.Test1.self)
        _run_passTest(name: "pass2", type: JSONPass.Test2.self)
        _run_passTest(name: "pass3", type: JSONPass.Test3.self)
        _run_passTest(name: "pass4", type: JSONPass.Test4.self)
        _run_passTest(name: "pass5", type: JSONPass.Test5.self)
        _run_passTest(name: "pass6", type: JSONPass.Test6.self)
        _run_passTest(name: "pass7", type: JSONPass.Test7.self)
        _run_passTest(name: "pass8", type: JSONPass.Test8.self)
        _run_passTest(name: "pass9", type: JSONPass.Test9.self)
        _run_passTest(name: "pass10", type: JSONPass.Test10.self)
        _run_passTest(name: "pass11", type: JSONPass.Test11.self)
        _run_passTest(name: "pass12", type: JSONPass.Test12.self)
        _run_passTest(name: "pass13", type: JSONPass.Test13.self)
        _run_passTest(name: "pass14", type: JSONPass.Test14.self)
        _run_passTest(name: "pass15", type: JSONPass.Test15.self)
    }
    
    private func _run_failTest<T:JSONDeserializable>(name: String, type: T.Type, sourceLocation: SourceLocation = #_sourceLocation) {
        let jsonData = testData(forResource: name, withExtension: "json", subdirectory: "JSON/fail")!
        
        let deserializer = JSONDeserializer()
        //        deserializer.assumesTopLevelDictionary = true
        #expect(throws: (any Error).self, "Deserialization should have failed for invalid JSON data (test name: \(name))", sourceLocation: sourceLocation) {
            try deserializer.deserialize(T.self, from: jsonData)
        }
    }
    
    @Test func jsonFailTests() {
        enum JSONFail {
            typealias Test1 = String
            typealias Test2 = [String]
            typealias Test3 = [String:String]
            typealias Test4 = [String]
            typealias Test5 = [String]
            typealias Test6 = [String]
            typealias Test7 = [String]
            typealias Test8 = [String]
            typealias Test9 = [String]
            typealias Test10 = [String:Bool]
            typealias Test11 = [String:Int]
            typealias Test12 = [String:String]
            typealias Test13 = [String:Int]
            typealias Test14 = [String:Int]
            typealias Test15 = [String]
            typealias Test16 = [String]
            typealias Test17 = [String]
            typealias Test18 = [String]
            typealias Test19 = [String:String?]
            typealias Test21 = [String:String?]
            typealias Test22 = [String]
            typealias Test23 = [String]
            typealias Test24 = [String]
            typealias Test25 = [String]
            typealias Test26 = [String]
            typealias Test27 = [String]
            typealias Test28 = [String]
            typealias Test29 = [Float]
            typealias Test30 = [Float]
            typealias Test31 = [Float]
            typealias Test32 = [String:Bool]
            typealias Test33 = [String]
            typealias Test34 = [String]
            typealias Test35 = [String:String]
            typealias Test36 = [String:Int]
            typealias Test37 = [String:Int]
            typealias Test38 = [String:Float]
            typealias Test39 = [String:String]
            typealias Test40 = [String:String]
            typealias Test41 = [String:String]
        }
        
        // TODO: We need to fail for post-deserialize data being left over. That's mainly what's failing here.
        // TODO: fail1 is a little bogus, since we allow deserialization fragments. Foundation's version passes this test because it specifies assumesTopLevelDictionary = true, but that's not representative of this test's intent.
        //_run_failTest(name: "fail1", type: JSONFail.Test1.self)
        _run_failTest(name: "fail2", type: JSONFail.Test2.self)
        _run_failTest(name: "fail3", type: JSONFail.Test3.self)
        _run_failTest(name: "fail4", type: JSONFail.Test4.self)
        _run_failTest(name: "fail5", type: JSONFail.Test5.self)
        _run_failTest(name: "fail6", type: JSONFail.Test6.self)
        _run_failTest(name: "fail7", type: JSONFail.Test7.self)
        _run_failTest(name: "fail8", type: JSONFail.Test8.self)
        _run_failTest(name: "fail9", type: JSONFail.Test9.self)
        _run_failTest(name: "fail10", type: JSONFail.Test10.self)
        _run_failTest(name: "fail11", type: JSONFail.Test11.self)
        _run_failTest(name: "fail12", type: JSONFail.Test12.self)
        _run_failTest(name: "fail13", type: JSONFail.Test13.self)
        _run_failTest(name: "fail14", type: JSONFail.Test14.self)
        _run_failTest(name: "fail15", type: JSONFail.Test15.self)
        _run_failTest(name: "fail16", type: JSONFail.Test16.self)
        _run_failTest(name: "fail17", type: JSONFail.Test17.self)
        _run_failTest(name: "fail18", type: JSONFail.Test18.self)
        _run_failTest(name: "fail19", type: JSONFail.Test19.self)
        _run_failTest(name: "fail21", type: JSONFail.Test21.self)
        _run_failTest(name: "fail22", type: JSONFail.Test22.self)
        _run_failTest(name: "fail23", type: JSONFail.Test23.self)
        _run_failTest(name: "fail24", type: JSONFail.Test24.self)
        _run_failTest(name: "fail25", type: JSONFail.Test25.self)
        _run_failTest(name: "fail26", type: JSONFail.Test26.self)
        _run_failTest(name: "fail27", type: JSONFail.Test27.self)
        _run_failTest(name: "fail28", type: JSONFail.Test28.self)
        _run_failTest(name: "fail29", type: JSONFail.Test29.self)
        _run_failTest(name: "fail30", type: JSONFail.Test30.self)
        _run_failTest(name: "fail31", type: JSONFail.Test31.self)
        _run_failTest(name: "fail32", type: JSONFail.Test32.self)
        _run_failTest(name: "fail33", type: JSONFail.Test33.self)
        _run_failTest(name: "fail34", type: JSONFail.Test34.self)
        _run_failTest(name: "fail35", type: JSONFail.Test35.self)
        _run_failTest(name: "fail36", type: JSONFail.Test36.self)
        _run_failTest(name: "fail37", type: JSONFail.Test37.self)
        _run_failTest(name: "fail38", type: JSONFail.Test38.self)
        _run_failTest(name: "fail39", type: JSONFail.Test39.self)
        _run_failTest(name: "fail40", type: JSONFail.Test40.self)
        _run_failTest(name: "fail41", type: JSONFail.Test41.self)
        
    }

    /// A simple type that only deserializes the "name" field and skips all unknown keys.
    struct SkipValueOuter: JSONDeserializable, Equatable {
        var name: String

        static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> SkipValueOuter {
            try deserializer.deserializeStruct { s throws(DeserializationError) in
                var name: String?
                try s.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) -> Void in
                    switch key {
                    case "name": name = try valueDeserializer.deserialize(String.self)
                    default: break
                    }
                }
                return SkipValueOuter(name: name ?? "")
            }
        }
    }

    @Test func skipUnknownScalarValue() throws {
        let deserialized = try JSONDeserializer().deserialize(SkipValueOuter.self, from: Data(#"{"name":"hello","extra":42}"#.utf8))
        #expect(deserialized == SkipValueOuter(name: "hello"))
    }

    @Test func skipUnknownArrayValue() throws {
        let deserialized = try JSONDeserializer().deserialize(SkipValueOuter.self, from: Data(#"{"name":"hello","tags":["a","b"]}"#.utf8))
        #expect(deserialized == SkipValueOuter(name: "hello"))
    }

    @Test func skipUnknownObjectValue() throws {
        let deserialized = try JSONDeserializer().deserialize(SkipValueOuter.self, from: Data(#"{"name":"hello","meta":{"k":"v"}}"#.utf8))
        #expect(deserialized == SkipValueOuter(name: "hello"))
    }

    @Test func skipUnknownNestedArrayValue() throws {
        let deserialized = try JSONDeserializer().deserialize(SkipValueOuter.self, from: Data(#"{"name":"hello","items":[{"id":1},{"id":2}]}"#.utf8))
        #expect(deserialized == SkipValueOuter(name: "hello"))
    }

    // MARK: - Non-string object keys
    
    @Test(arguments: ["{{", "{ {", "{{}", "{[", "{1:2}", "{true:1}", "{null:1}", #"{"a":1,{"#, #"{"a":1, 2:3}"#])
    func rejectsNonStringKeys(json: String) {
        let bytes = Array(json.utf8)
        #expect(throws: DeserializationError.self) {
            try JSONDeserializer().deserialize([String: Int].self, from: bytes.span.bytes)
        }
    }

    @Test func reportsTheUnexpectedCharacter() {
        let bytes = Array("{{".utf8)
        let error = #expect(throws: DeserializationError.self) {
            try JSONDeserializer().deserialize([String: Int].self, from: bytes.span.bytes)
        }
        #expect(error?.message?.contains("at beginning of object key") == true)
    }

    @Test func preservesStringKeys() throws {
        let bytes = Array(#"{"a":1,"b":2}"#.utf8)
        #expect(try JSONDeserializer().deserialize([String: Int].self, from: bytes.span.bytes) == ["a": 1, "b": 2])
    }
}
