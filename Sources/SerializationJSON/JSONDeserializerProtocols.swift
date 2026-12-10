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

import Serialization

// MARK: - JSON Deserialization Context Design

/// Types that can be deserialized from JSON.
public protocol JSONDeserializable: ~Copyable {
    static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self
}

/// Types that can be deserialized from JSON with a context.
public protocol JSONDeserializableWithContext: ~Copyable {
    associatedtype JSONDeserializationContext: ~Copyable & ~Escapable
    static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D, context: inout JSONDeserializationContext) throws(DeserializationError) -> Self
}

// Convenience for Copyable contexts - allows static member syntax
extension JSONDeserializableWithContext where Self: ~Copyable, JSONDeserializationContext: Copyable {
    @inline(__always)
    @_alwaysEmitIntoClient
    public static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D, context: JSONDeserializationContext) throws(DeserializationError) -> Self {
        var mutableContext = context
        return try Self.deserialize(from: deserializer, context: &mutableContext)
    }
}

// TODO: Generalize for non-JSON?
public protocol JSONFieldDeserializer: CommonFieldDeserializer & ~Escapable {
    @inlinable
    func deserialize<T: DeserializationField>(_: T.Type) throws(DeserializationError) -> T
    
    @inlinable
    func matches(_ field: some DeserializationField) -> Bool
}

public protocol JSONDictionaryDeserializer: CommonStructDeserializer, CommonDictionaryDeserializer, ~Copyable, ~Escapable where
    FieldDeserializer: JSONFieldDeserializer & ~Escapable,
    KeyDeserializer: CommonDeserializer & ~Copyable & ~Escapable,
    ValueDeserializer: JSONDeserializerProtocol & ~Copyable & ~Escapable
{
    /// Like `expectField(required:matchingClosure:)`, but with a fast path that compares the key's raw bytes.
    @_lifetime(&self)
    mutating func expectField(required: Bool, matchingClosure: (UTF8Span) -> Bool, optimizedSafeStringKey: JSONSafeStringKey?) throws(DeserializationError) -> ValueDeserializer?
    
    /// A deserializer for everything still to come in this object, as if it were a value in its own right (for flattening).
    @_lifetime(&self)
    mutating func remainingFieldsDeserializer() throws(DeserializationError) -> ValueDeserializer
    
    func prepareIntermediateValueStorage() -> JSONIntermediateKeyValueStorage
    
    var capacityHint: Int? { get }
    
    var structurePath: StructurePath { get }
}

public extension JSONDictionaryDeserializer where Self: ~Copyable & ~Escapable {
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(&self)
    mutating func expectField(required: Bool, matchingClosure: (UTF8Span) -> Bool) throws(DeserializationError) -> ValueDeserializer? {
        try self.expectField(required: required, matchingClosure: matchingClosure, optimizedSafeStringKey: nil)
    }
    
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(&self)
    mutating func expectField<Field: JSONOptimizedDeserializationField>(_ field: Field, inOrder: inout Bool, required: Bool = true) throws(DeserializationError) -> ValueDeserializer? {
        guard inOrder else { return nil }
        if let valueDeserializer = try self.expectField(required: required, matchingClosure: { _ in false }, optimizedSafeStringKey: field.safeStringKey) {
            return valueDeserializer
        }
        inOrder = !required
        return nil
    }
}

extension ExpectedOrderDeserializer where Field: JSONOptimizedDeserializationField, Base: JSONDictionaryDeserializer & ~Copyable & ~Escapable {
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(&self)
    public mutating func expect(_ field: Field, required: Bool = true) throws(DeserializationError) -> Base.ValueDeserializer? {
        try base.expectField(field, inOrder: &isInOrder, required: required)
    }
    
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(&self)
    public mutating func expect<Other: JSONOptimizedDeserializationField>(_ field: Other, required: Bool = true) throws(DeserializationError) -> Base.ValueDeserializer? {
        try base.expectField(field, inOrder: &isInOrder, required: required)
    }
}

public protocol JSONArrayDeserializer: CommonArrayDeserializer, ~Copyable, ~Escapable where ElementDeserializer: JSONDeserializerProtocol & ~Copyable & ~Escapable {
    var capacityHint: Int? { get }
    
    var structurePath: StructurePath { get }
}

extension JSONArrayDeserializer where Self: ~Copyable & ~Escapable {
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(self: copy self)
    public mutating func deserializeNext<T: JSONDeserializable & ~Copyable>(_ t: T.Type) throws(DeserializationError) -> T? {
        guard let elementDeserializer = try self.nextElement() else { return nil }
        return try elementDeserializer.deserialize(t)
    }
    
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(self: copy self)
    public mutating func deserializeRequiredNext<T: JSONDeserializable & ~Copyable>(_ t: T.Type) throws(DeserializationError) -> T {
        return try deserializeRequiredNext { elementDeserializer throws(DeserializationError) in
            try elementDeserializer.deserialize(t)
        }
    }
}

public protocol JSONDeserializerProtocol: CommonDeserializer & ~Copyable & ~Escapable where
    StructDeserializer: JSONDictionaryDeserializer & ~Copyable & ~Escapable,
    ArrayDeserializer: JSONArrayDeserializer & ~Copyable & ~Escapable,
    FieldDeserializer: JSONFieldDeserializer & ~Escapable
{    
    consuming func deserialize(_: Bool.Type) throws(DeserializationError) -> Bool
    
    consuming func deserialize(_ type: Int.Type) throws(DeserializationError) -> Int
    
    consuming func deserialize(_ type: Int8.Type) throws(DeserializationError) -> Int8
    
    consuming func deserialize(_ type: Int16.Type) throws(DeserializationError) -> Int16
    
    consuming func deserialize(_ type: Int32.Type) throws(DeserializationError) -> Int32
    
    consuming func deserialize(_ type: Int64.Type) throws(DeserializationError) -> Int64
    
    consuming func deserialize(_ type: Int128.Type) throws(DeserializationError) -> Int128
    
    consuming func deserialize(_ type: UInt.Type) throws(DeserializationError) -> UInt
    
    consuming func deserialize(_ type: UInt8.Type) throws(DeserializationError) -> UInt8
    
    consuming func deserialize(_ type: UInt16.Type) throws(DeserializationError) -> UInt16
    
    consuming func deserialize(_ type: UInt32.Type) throws(DeserializationError) -> UInt32
    
    consuming func deserialize(_ type: UInt64.Type) throws(DeserializationError) -> UInt64
    
    consuming func deserialize(_ type: UInt128.Type) throws(DeserializationError) -> UInt128
    
    consuming func deserialize(_ type: Float.Type) throws(DeserializationError) -> Float
    
#if !((os(macOS) || targetEnvironment(macCatalyst)) && arch(x86_64)) // Float16 is unavailable on Intel Macs
    consuming func deserialize(_ type: Float16.Type) throws(DeserializationError) -> Float16
#endif

    consuming func deserialize(_ type: Double.Type) throws(DeserializationError) -> Double
    
    consuming func deserialize(_: String.Type) throws(DeserializationError) -> String
    
    @_lifetime(copy self)
    consuming func deserializeString<V: DeserializationStringVisitor & ~Copyable & ~Escapable>(_ visitor: borrowing V) throws(DeserializationError) -> V.DeserializedValue
    
    @_lifetime(copy self)
    consuming func deserializeBytes<V: DeserializationBytesVisitor>(_ visitor: V) throws(DeserializationError) -> V.DeserializedValue
    
    consuming func deserializeNumber() throws(DeserializationError) -> JSONPrimitive.Number
    
    @_lifetime(self: copy self)
    mutating func deserializeNil() throws(DeserializationError) -> Bool
    
    @_lifetime(copy self)
    consuming func deserializeAny<V: JSONDeserializationVisitor & ~Copyable & ~Escapable>(_ visitor: borrowing V) throws(DeserializationError) -> V.DeserializedValue
    
    consuming func deserializeJSONPrimitive() throws(DeserializationError) -> JSONPrimitive
    
    // TODO: Reconsider whether this is necessary. For this to work, both the `JSONDeserializable & CommonDeserializable` and `CommonDeserializable` overloads need to be in the SAME place (as requirements, and on the concrete type). It doesn't work if the former is in an extension on just `JSONDeserializerProtocol` alone.
    consuming func deserialize<T: JSONDeserializable & ~Copyable>(_ type: T.Type) throws(DeserializationError) -> T
    
    consuming func deserialize<T: JSONDeserializable & CommonDeserializable & ~Copyable>(_ type: T.Type) throws(DeserializationError) -> T
    
    consuming func deserialize<T: CommonDeserializable & ~Copyable>(_ t: T.Type) throws(DeserializationError) -> T
    
#if !hasFeature(Embedded)
    @_disfavoredOverload
    consuming func deserialize<T: Decodable>(_ t: T.Type) throws(DeserializationError) -> T
#endif
    
    /// Specialization hook for generic code that has already checked `Self.self == JSONParserDeserializer.self`
    /// (casting a `~Copyable` value to a concrete type is not possible). Traps for any other deserializer.
    @_lifetime(copy self)
    consuming func _asJSONParserDeserializer() -> JSONParserDeserializer
    
    var structurePath: StructurePath { get }
}

extension JSONDeserializerProtocol where Self: ~Copyable & ~Escapable {
    @_lifetime(copy self)
    public consuming func _asJSONParserDeserializer() -> JSONParserDeserializer {
        fatalError("Not a JSONParserDeserializer")
    }
}

// MARK: - Convenience Extensions

extension JSONDeserializerProtocol where Self: ~Copyable & ~Escapable {
#if !((os(macOS) || targetEnvironment(macCatalyst)) && arch(x86_64)) // Float16 is unavailable on Intel Macs
    public consuming func deserialize(_ type: Float16.Type) throws(DeserializationError) -> Float16 {
        let path = structurePath
        let float = try deserialize(Float.self)
        guard let result = Float16(deserialization: float) else {
            throw Float16.notRepresentableError(float, at: path)
        }
        return result
    }
#endif

    /// Convenience: deserialize a value using the provided context.
    @inline(__always)
    @_alwaysEmitIntoClient
    public consuming func deserialize<T: JSONDeserializableWithContext & ~Copyable>(context: inout T.JSONDeserializationContext) throws(DeserializationError) -> T {
        try T.deserialize(from: self, context: &context)
    }
    
    /// Convenience: deserialize a JSONDeserializable type using its default implementation.
    @inline(__always)
    @_alwaysEmitIntoClient
    public consuming func deserialize<T: JSONDeserializable & ~Copyable>(_ type: T.Type) throws(DeserializationError) -> T {
        try T.deserialize(from: self)
    }
    
    /// Convenience: deserialize a JSONDeserializable type using its default implementation, using return value type inference to determine the deserializable type
    @inline(__always)
    @_alwaysEmitIntoClient
    public consuming func deserialize<T: JSONDeserializable & ~Copyable>() throws(DeserializationError) -> T {
        try T.deserialize(from: self)
    }
    
    /// Convenience: deserialize using an explicit context (inout version for stateful contexts).
    @inline(__always)
    @_alwaysEmitIntoClient
    public consuming func deserialize<T: JSONDeserializableWithContext & ~Copyable>(_ type: T.Type, context: inout T.JSONDeserializationContext) throws(DeserializationError) -> T {
        try T.deserialize(from: self, context: &context)
    }
    
    /// Convenience: deserialize using an explicit context (copyable version for static member syntax).
    /// This enables clean syntax: `deserializer.deserialize(Date.self, context: .iso8601)`
    @inline(__always)
    @_alwaysEmitIntoClient
    public consuming func deserialize<T: JSONDeserializableWithContext & ~Copyable>(_ type: T.Type, context: T.JSONDeserializationContext) throws(DeserializationError) -> T where T.JSONDeserializationContext: Copyable {
        try T.deserialize(from: self, context: context)
    }
}

public protocol JSONDeserializationVisitor: DeserializationBoolVisitor, DeserializationNumberVisitor, DeserializationStringVisitor, ~Copyable, ~Escapable {
    @_lifetime(deserializer: copy deserializer)
    @_lifetime(immortal)
    func visit(deserializer: inout some JSONDictionaryDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> DeserializedValue
    @_lifetime(deserializer: copy deserializer)
    @_lifetime(immortal)
    func visit(deserializer: inout some JSONArrayDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> DeserializedValue

    // TODO: Should these be in a JSON-specific refinement of DeserializationNumberVisitor?
    var prefersArbitraryPrecisionNumbers: Bool { get }
    @_lifetime(immortal)
    func visitArbitraryPrecisionNumber(_ span: UTF8Span) throws(DeserializationError) -> DeserializedValue
    @_lifetime(immortal)
    func visitArbitraryPrecisionNumber(_ string: String) throws(DeserializationError) -> DeserializedValue

    @_lifetime(immortal)
    func visitNone() throws(DeserializationError) -> DeserializedValue
}

extension JSONDeserializationVisitor where Self: ~Copyable & ~Escapable {
    var prefersArbitraryPrecisionNumbers: Bool { false }
}

// MARK: Primitive type adoptions:

extension Bool: JSONDeserializable {
    @inline(__always)
    @_alwaysEmitIntoClient
    public static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension String: JSONDeserializable {
    @inline(__always)
    @_alwaysEmitIntoClient
    public static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension Int: JSONDeserializable {
    @inline(__always)
    @_alwaysEmitIntoClient
    public static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension Int8: JSONDeserializable {
    @inline(__always)
    @_alwaysEmitIntoClient
    public static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension Int16: JSONDeserializable {
    @inline(__always)
    @_alwaysEmitIntoClient
    public static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension Int32: JSONDeserializable {
    @inline(__always)
    @_alwaysEmitIntoClient
    public static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension Int64: JSONDeserializable {
    @inline(__always)
    @_alwaysEmitIntoClient
    public static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension Int128: JSONDeserializable {
    @inline(__always)
    @_alwaysEmitIntoClient
    public static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension UInt: JSONDeserializable {
    @inline(__always)
    @_alwaysEmitIntoClient
    public static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension UInt8: JSONDeserializable {
    @inline(__always)
    @_alwaysEmitIntoClient
    public static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension UInt16: JSONDeserializable {
    @inline(__always)
    @_alwaysEmitIntoClient
    public static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension UInt32: JSONDeserializable {
    @inline(__always)
    @_alwaysEmitIntoClient
    public static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension UInt64: JSONDeserializable {
    @inline(__always)
    @_alwaysEmitIntoClient
    public static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension UInt128: JSONDeserializable {
    @inline(__always)
    @_alwaysEmitIntoClient
    public static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension Float: JSONDeserializable {
    @inline(__always)
    @_alwaysEmitIntoClient
    public static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

#if !((os(macOS) || targetEnvironment(macCatalyst)) && arch(x86_64)) // Float16 is unavailable on Intel Macs
extension Float16: JSONDeserializable {
    @inline(__always)
    @_alwaysEmitIntoClient
    public static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}
#endif

extension Double: JSONDeserializable {
    @inline(__always)
    @_alwaysEmitIntoClient
    public static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension Optional: JSONDeserializable where Wrapped: JSONDeserializable & ~Copyable {
    @inline(__always)
    @_alwaysEmitIntoClient
    public static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        var deserializer = deserializer
        if try deserializer.deserializeNil() { return nil }
        return try deserializer.deserialize(Wrapped.self)
    }
}

extension Array: JSONDeserializable where Element: JSONDeserializable {
    @inline(__always)
    @_alwaysEmitIntoClient
    public static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        var arrayDeserializer = try deserializer.beginArray()
        var result = [Element]()
        if let hint = arrayDeserializer.capacityHint {
            result.reserveCapacity(hint)
        }
        while let elementDeserializer = try arrayDeserializer.nextElement() {
            result.append(try elementDeserializer.deserialize(Element.self))
        }
        try arrayDeserializer.finish()
        return result
    }
}

extension Dictionary: JSONDeserializable where Key: SerializationStringKeyRepresentable, Value: JSONDeserializable {
    @inline(__always)
    @_alwaysEmitIntoClient
    public static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        var structDeserializer = try deserializer.beginStruct()
        var result = [Key: Value]()
        if let hint = structDeserializer.capacityHint {
            result.reserveCapacity(hint)
        }
        while let keyDeserializer = try structDeserializer.nextKeyDeserializer() {
            let key = try keyDeserializer.deserializeString(Key.serializationStringKeyVisitor)
            result[key] = try structDeserializer.nextValue().deserialize(Value.self)
        }
        try structDeserializer.finish()
        return result
    }
}

// MARK: RawRepresentable extension

extension RawRepresentable where Self: JSONDeserializable, RawValue: JSONDeserializable {
    @_alwaysEmitIntoClient
    @inlinable
    public static func deserialize<D: JSONDeserializerProtocol & ~Copyable & ~Escapable>(from deserializer: consuming D) throws(DeserializationError) -> Self {
        let rawValue = try deserializer.deserialize(RawValue.self)
        guard let result = Self(rawValue: rawValue) else {
            throw DeserializationError.dataCorrupted(debugDescription: "Invalid raw value \(rawValue) for type \(Self.self)")
        }
        return result
    }
}

// MARK: stdlib adoptions

extension InlineArray: JSONDeserializable where Element: JSONDeserializable & ~Copyable {
    @inline(__always)
    @_alwaysEmitIntoClient
    public static func deserialize(from deserializer: consuming some (JSONDeserializerProtocol & ~Copyable & ~Escapable)) throws(DeserializationError) -> InlineArray<count, Element> {
        var arrayDeserializer = try deserializer.beginArray()
        let result = try InlineArray<count, Element>(initializingWith: { outputSpan throws(DeserializationError) in
            var total = 0
            while let elementDeserializer = try arrayDeserializer.nextElement() {
                total &+= 1
                // TODO: Error.
                guard total <= Self.count else { throw DeserializationError.dataCorrupted() }
                let element = try elementDeserializer.deserialize(Element.self)
                outputSpan.append(element)
            }
            guard total == Self.count else {
                // TODO: Error.
                throw DeserializationError.dataCorrupted()
            }
        })
        try arrayDeserializer.finish()
        return result
    }
}

extension Range: JSONDeserializable where Bound: JSONDeserializable {
    public static func deserialize(from deserializer: consuming some (JSONDeserializerProtocol & ~Copyable & ~Escapable)) throws(DeserializationError) -> Range {
        var arrayDeserializer = try deserializer.beginArray()
        let lowerBound = try arrayDeserializer.deserializeRequiredNext(Bound.self)
        let upperBound = try arrayDeserializer.deserializeRequiredNext(Bound.self)
        try arrayDeserializer.finish()
        
        guard lowerBound <= upperBound else {
            throw DeserializationError.dataCorrupted(
              debugDescription: "Cannot initialize \(Range.self) with a lowerBound (\(lowerBound)) greater than upperBound (\(upperBound))"
            )
        }
        return self.init(uncheckedBounds: (lower: lowerBound, upper: upperBound))
    }
}

extension PartialRangeUpTo: JSONDeserializable where Bound: JSONDeserializable {
    public static func deserialize(from deserializer: consuming some (JSONDeserializerProtocol & ~Copyable & ~Escapable)) throws(DeserializationError) -> PartialRangeUpTo {
        var arrayDeserializer = try deserializer.beginArray()
        let upperBound = try arrayDeserializer.deserializeRequiredNext(Bound.self)
        try arrayDeserializer.finish()
        return .init(upperBound)
    }
}

// TODO: Etc.

@frozen
public struct JSONSafeStringKey {
    public let string: StaticString
    
    @inline(__always)
    @_alwaysEmitIntoClient
    init(_ string: StaticString) {
        // TODO: The idea was that this would be constant-folded at compile time for any given string, but it appears to stop working after 9 characters in lenght.
//        if Self.containsUnescapedQuote(string) {
//            preconditionFailure("Unsafe JSON key")
//        }
        self.string = string
    }
    
//    @inline(__always)
//    @_alwaysEmitIntoClient
//    static func containsUnescapedQuote(_ string: StaticString) -> Bool {
//        let utf8Start = string.utf8Start
//        let count = string.utf8CodeUnitCount
//        
//        var i = 0
//        while i < count {
//            let byte = utf8Start[i]
//            
//            // Check if we found a quote
//            if byte == UInt8(ascii: "\"") {
//                // Count preceding backslashes
//                var backslashCount = 0
//                var j = i - 1
//                while j >= 0 && utf8Start[j] == UInt8(ascii: "\\") {
//                    backslashCount += 1
//                    j -= 1
//                }
//                
//                // If even number of backslashes (including 0), the quote is unescaped
//                if backslashCount % 2 == 0 {
//                    return true
//                }
//            }
//            
//            i += 1
//        }
//        
//        return false
//    }
}

public protocol JSONOptimizedDeserializationField: StaticStringDeserializationField, ~Escapable where Self.UTF8SpanComparator == DeserializationFieldUTF8SpanRawByteEquivalanceComparator {
    var safeStringKey: JSONSafeStringKey { get }
}

public extension JSONOptimizedDeserializationField where Self: ~Escapable {
    @inline(__always)
    @_alwaysEmitIntoClient
    var safeStringKey: JSONSafeStringKey {
        .init(self.staticString)
    }
}
