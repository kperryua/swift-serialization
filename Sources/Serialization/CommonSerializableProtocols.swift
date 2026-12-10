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


/// A type that can serialize itself into an external representation based on "common" data types.
public protocol CommonSerializable: ~Copyable {
    /// Serializes this value into the given serializer.
    ///
    // TODO: Make sure this is true for the existing serializers.
    /// If the value does not actually serialize anything, `serializer` will serialize an empty
    /// dictionary in its place.
    ///
    /// This function throws(SerializationError) an error if any values are invalid for the given
    /// serializer's format.
    ///
    /// - Parameter serializer: The serializer to write data to.
    func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError)
}

public protocol CommonSerializableWithContext: ~Copyable {
    associatedtype CommonSerializationContext: ~Copyable & ~Escapable
    func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable, context: inout CommonSerializationContext) throws(SerializationError)
}

// Convenience for Copyable contexts - allows static member syntax
extension CommonSerializableWithContext where Self: ~Copyable, CommonSerializationContext: Copyable {
    @inline(__always)
    @_alwaysEmitIntoClient
    public func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable, context: CommonSerializationContext) throws(SerializationError) {
        var mutableContext = context
        try self.serialize(to: serializer, context: &mutableContext)
    }
}

/// A type that can serialize values based on "common" data types into a native format
/// for external representation.
public protocol CommonSerializer: ~Copyable, ~Escapable {
    
    /// The concrete type used by this serializer to serialize array values.
    associatedtype ArraySerializer: CommonArraySerializer & ~Copyable & ~Escapable
    
    /// The concrete type used by this serializer to serialize dictionary values.
    associatedtype DictionarySerializer: CommonDictionarySerializer & ~Copyable & ~Escapable
    
    /// The concrete type used by this serializer to serialize struct values.
    associatedtype StructSerializer: CommonStructSerializer & ~Copyable & ~Escapable
    
    /// The concrete type used by this serializer to serialize sequences of bytes.
    associatedtype BytesSerializer: CommonBytesSerializer & ~Copyable & ~Escapable
    
    // TODO: This overload is a workaround for the inability for serializers to dynamically cast to particular Copyable types. It has a default implementation that calls into the normal ~Copyable path.
    consuming func serialize<T: CommonSerializable>(_ value: borrowing T) throws(SerializationError)
    
    /// Serializes a nil value.
    ///
    /// - throws: TBD
    consuming func serializeNil() throws(SerializationError)
    
    /// Serializes a boolean value.
    ///
    /// - parameter value: The boolean to serialize.
    /// - throws: TBD
    consuming func serialize(_ bool: Bool) throws(SerializationError)
    
    /// Serializes a integer value.
    ///
    /// - parameter value: The integer to serialize.
    /// - throws: TBD
    consuming func serialize(_ value: Int) throws(SerializationError)
    
    // TODO: etc.
    consuming func serialize(_ value: Int8) throws(SerializationError)
    consuming func serialize(_ value: Int16) throws(SerializationError)
    consuming func serialize(_ value: Int32) throws(SerializationError)
    consuming func serialize(_ value: Int64) throws(SerializationError)
    consuming func serialize(_ value: Int128) throws(SerializationError)
    consuming func serialize(_ value: UInt) throws(SerializationError)
    consuming func serialize(_ value: UInt8) throws(SerializationError)
    consuming func serialize(_ value: UInt16) throws(SerializationError)
    consuming func serialize(_ value: UInt32) throws(SerializationError)
    consuming func serialize(_ value: UInt64) throws(SerializationError)
    consuming func serialize(_ value: UInt128) throws(SerializationError)
    consuming func serialize(_ value: Float) throws(SerializationError)
#if !((os(macOS) || targetEnvironment(macCatalyst)) && arch(x86_64)) // Float16 is unavailable on Intel Macs
    /// Serializes a half-precision value. The default implementation serializes it as a `Float`.
    consuming func serialize(_ value: Float16) throws(SerializationError)
#endif
    consuming func serialize(_ value: Double) throws(SerializationError)
    
    /// Serializes a string value.
    ///
    /// The default implementation calls `serializeString(_:UTF8Span)`.
    ///
    /// - parameter string: The string to serialize..
    /// - throws: TBD
    consuming func serialize(_ string: String) throws(SerializationError)
    
    /// Serializes `UTF8Span` as a string.
    ///
    /// - parameter span: The span to serialize.
    /// - throws: TBD
    consuming func serializeString(_ span: UTF8Span) throws(SerializationError)
    
    /// Starts serialization bytes, in whatever representation is best for the format implemented by the serializer.
    /// Write the bytes, in one or more pieces, with the returned serializer, then call `finish()`.
    ///
    /// - parameter byteCount: The exact number of bytes that will be written, if known. Some serialization formats
    /// serialize this in advance of the bytes, so an incorrect value may result in a malformed payload, or the serializer
    /// may throw an error. Passing `nil` may cause the data to be copied first before serialization, or the serializer may
    /// throw an error if its format requires the count.
    /// - throws: TBD
    @_lifetime(copy self)
    consuming func beginBytes(byteCount: Int?) throws(SerializationError) -> BytesSerializer

    /// Serializes bytes generated directly into the serializer's output.
    ///
    /// The default implementation stages the bytes in a temporary buffer and serializes them with
    /// `serializeBytes(_: RawSpan)`.
    ///
    /// - parameter capacity: An upper bound on the number of bytes `body` appends. The
    /// bytes serialized are those in the span when `body` returns.
    /// - parameter body: A closure that appends at most `capacity` bytes to the span.
    /// - throws: `SerializationError` if `body` throws or the serializer does not support bytes.
    consuming func serializeBytes(capacity: Int, initializingWith body: (inout OutputRawSpan) throws(SerializationError) -> Void) throws(SerializationError)

    /// Begins serialization a struct. Serialize its fields with the returned serializer, then call `finish()`.
    ///
    /// - parameter fieldCount: The exact number of fields that will be serialized, if known. Some
    /// serialization formats serialize this in advance of the struct contents, so an incorrect value
    /// may result in a malformed payload, or the serializer may throw an error. Passing `nil` may
    /// cause the fields to be buffered first before serialization, or the serializer may throw an error
    /// if its format requires the count.
    /// - throws: TBD
    @_lifetime(copy self)
    consuming func beginStruct(fieldCount: Int?) throws(SerializationError) -> StructSerializer

    /// Begins serialization a dictionary of keys and values. Serialize each pair with the returned serializer
    /// (key, then value), then call `finish()`.
    ///
    /// Because serializers are encouraged to serialize values immediately, the order in which
    /// dictionary key-value pairs is important and will often have a direct impact on the resulting
    /// serialized data.
    ///
    /// - parameter pairCount: The exact number of key-value pairs that will be serialized, if
    /// known. Some serialization formats serialize this in advance of the dictionary contents, so an
    /// incorrect value may result in a malformed payload, or the serializer may throw an error.
    /// Passing `nil` may cause the contents to be buffered first before serialization, or the serializer
    /// may throw an error if its format requires the count.
    /// - throws: TBD
    @_lifetime(copy self)
    consuming func beginDictionary(pairCount: Int?) throws(SerializationError) -> DictionarySerializer
    
    /// Begins serialization an array of values. Serialize each element with the returned serializer, then
    /// call `finish()`.
    ///
    /// - parameter elementCount: The exact number of elements that will be serialized, if known.
    /// Some serialization formats serialize this in advance of the array contents, so an incorrect
    /// value may result in a malformed payload, or the serializer may throw an error. Passing `nil`
    /// may cause the contents to be buffered first before serialization, or the serializer may throw an
    /// error if its format requires the count.
    /// - throws: TBD
    @_lifetime(copy self)
    consuming func beginArray(elementCount: Int?) throws(SerializationError) -> ArraySerializer
    
    /// Serializes an enum case with no associated values.
    ///
    /// This function has an inlinable default implementation that calls through to
    /// `serializeEnumCase(field.key)`. This is more convenient for the caller and
    /// also enables the optimizer to eliminate the `switch` statement that usually exists
    /// inside the `SerializationField.key` property's implementation.
    ///
    /// This is typically used for `enum` types that are not `RawRepresentable`,
    /// but also have no associated values. The standardized representation of these
    /// is dictionary whose key identifies the case, and whose value is an empty dictionary.
    ///
    /// - parameter name: The name of the enum case.
    /// - throws: TBD
    consuming func serializeEnumCase(_ field: some SerializationField) throws(SerializationError)
    
    /// Serializes an enum case with no associated values.
    ///
    /// This is typically used for `enum` types that are not `RawRepresentable`,
    /// but also have no associated values. The standardized representation of these
    /// is dictionary whose key identifies the case, and whose value is an empty dictionary.
    ///
    /// Some serialization formats do not serialize string-based names for enums, so calling this
    /// function directly is typically discouraged without some knowledge about what serialization
    /// format is being used.
    ///
    /// - parameter name: The name of the enum case.
    /// - throws: TBD
    consuming func serializeEnumCase(_ name: UTF8Span) throws(SerializationError)
        
    /// Begins serialization an enum case with associated values. Serialize the associated values with the
    /// returned serializer, then call `finish()`, which also closes the case's wrapper.
    ///
    /// This is typically used for `enum` types that have associated values.
    /// The standardized representation of these is a struct whose field identifies the case,
    /// and whose value is a struct containing the associated values. If the serialization format
    /// uses strings, the associated are values keyed by label names, if any or `"_0"`, `"_1"`,
    /// etc. for any values that have no explicit label.
    ///
    /// - parameter field: The field of the enum case.
    /// - parameter associatedValueCount: The number of associated values
    /// that will be serialized. Some serialization formats serialize this in advance of the struct
    /// contents; providing an incorrect value may result in a malformed payload, or the serializer
    /// may throw an error.
    /// - throws: TBD
    @_lifetime(copy self)
    consuming func beginEnumCase(_ field: some SerializationField, associatedValueCount: Int) throws(SerializationError) -> StructSerializer
    
    /// Begins serialization an enum case with associated values, identified by name.
    ///
    /// Some serialization formats do not serialize string-based names for enums, so calling this
    /// function directly is typically discouraged without some knowledge about what serialization
    /// format is being used.
    ///
    /// - parameter name: The name of the enum case.
    /// - parameter associatedValueCount: As for `beginEnumCase(_:associatedValueCount:)`.
    /// - throws: TBD
    @_lifetime(copy self)
    consuming func beginEnumCase(_ name: UTF8Span, associatedValueCount: Int) throws(SerializationError) -> StructSerializer
        
#if !hasFeature(Embedded)
    @_disfavoredOverload
    consuming func serialize(_ value: some Encodable) throws(SerializationError)
#endif
    
    var structurePath: StructurePath { get }
}

public extension CommonSerializer where Self: ~Copyable & ~Escapable {
    /// Serializes a struct's fields inside `closure`: `beginStruct`, the closure, then `finish()`.
    @_alwaysEmitIntoClient
    @inline(__always)
    consuming func serializeStruct(fieldCount: Int?, _ closure: (inout StructSerializer) throws(SerializationError) -> Void) throws(SerializationError) {
        var serializer = try self.beginStruct(fieldCount: fieldCount)
        try closure(&serializer)
        try serializer.finish()
    }
    
    /// Serializes a dictionary inside `closure`: `beginDictionary`, the closure, then `finish()`.
    @_alwaysEmitIntoClient
    @inline(__always)
    consuming func serializeDictionary(pairCount: Int?, _ closure: (inout DictionarySerializer) throws(SerializationError) -> Void) throws(SerializationError) {
        var serializer = try self.beginDictionary(pairCount: pairCount)
        try closure(&serializer)
        try serializer.finish()
    }
    
    /// Serializes an array inside `closure`: `beginArray`, the closure, then `finish()`.
    @_alwaysEmitIntoClient
    @inline(__always)
    consuming func serializeArray(elementCount: Int?, _ closure: (inout ArraySerializer) throws(SerializationError) -> Void) throws(SerializationError) {
        var serializer = try self.beginArray(elementCount: elementCount)
        try closure(&serializer)
        try serializer.finish()
    }
    
    @_alwaysEmitIntoClient
    @inline(__always)
    consuming func serializeEnumCase(_ field: some SerializationField, associatedValueCount: Int, _ associatedValueClosure: (inout StructSerializer) throws(SerializationError) -> Void) throws(SerializationError) {
        var serializer = try self.beginEnumCase(field, associatedValueCount: associatedValueCount)
        try associatedValueClosure(&serializer)
        try serializer.finish()
    }
    
    @_alwaysEmitIntoClient
    @inline(__always)
    consuming func serializeEnumCase(_ name: UTF8Span, associatedValueCount: Int, _ associatedValueClosure: (inout StructSerializer) throws(SerializationError) -> Void) throws(SerializationError) {
        var serializer = try self.beginEnumCase(name, associatedValueCount: associatedValueCount)
        try associatedValueClosure(&serializer)
        try serializer.finish()
    }
}

public extension CommonSerializer where Self: ~Copyable & ~Escapable {
#if !((os(macOS) || targetEnvironment(macCatalyst)) && arch(x86_64)) // Float16 is unavailable on Intel Macs
    @_alwaysEmitIntoClient
    @inline(__always)
    consuming func serialize(_ value: Float16) throws(SerializationError) {
        try serialize(Float(value))
    }
#endif

    consuming func serializeBytes(capacity: Int, initializingWith body: (inout OutputRawSpan) throws(SerializationError) -> Void) throws(SerializationError) {
        precondition(capacity >= 0, "Negative capacity")
        // A closure can't consume a captured `self` directly; route it through an Optional.
        var serializer: Self? = self
        try withTemporaryAllocation(byteCount: capacity, alignment: 1) { (output: inout OutputRawSpan) throws(SerializationError) in
            try body(&output)
            try serializer.take()!.serializeBytes(output.bytes)
        }
    }

    @_alwaysEmitIntoClient
    @inline(__always)
    consuming func serializeDictionary<Key: SerializationStringKeyRepresentable, Value: CommonSerializable>(_ dictionary: [Key:Value]) throws(SerializationError) {
        var dictSerializer = try beginDictionary(pairCount: dictionary.count)
        for (key, value) in dictionary {
            try key.withSerializationStringUTF8Span { keySpan throws(SerializationError) in
                try dictSerializer.serialize(key: keySpan, value: value)
            }
        }
        try dictSerializer.finish()
    }

    @_alwaysEmitIntoClient
    @inline(__always)
    consuming func serialize<Element: CommonSerializable & ~Copyable>(_ elements: Span<Element>) throws(SerializationError) {
        var arraySerializer = try beginArray(elementCount: elements.count)
        try arraySerializer.serializeElements(elements)
        try arraySerializer.finish()
    }
    
    @_alwaysEmitIntoClient
    @inline(__always)
    consuming func serializeEnumCase(_ field: some SerializationField) throws(SerializationError) {
        var serializer: Self? = self
        try field.withUTF8Span { span throws(SerializationError) in
            try serializer.take()!.serializeEnumCase(span)
        }
    }
    
    @_disfavoredOverload
    @_alwaysEmitIntoClient
    @inline(__always)
    consuming func serializeEnumCase(_ name: String) throws(SerializationError) {
        // TODO: watchOS 32-bit
        try self.serializeEnumCase(name.utf8Span)
    }

    @_alwaysEmitIntoClient
    @inline(__always)
    consuming func serializeEnumCase(_ name: StaticString) throws(SerializationError) {
        if name.hasPointerRepresentation {
            let utf8Span = UTF8Span(unchecked: .init(_unsafeStart: name.utf8Start, count: name.utf8CodeUnitCount), isKnownASCII: false)
            try self.serializeEnumCase(utf8Span)
        } else {
#if $Embedded
            fatalError("non-pointer representation not supported in embedded Swift")
#else
            // TODO: More efficient without allocations.
            try self.serializeEnumCase(String(name.unicodeScalar).utf8Span)
#endif
        }
    }
    
    @_disfavoredOverload
    @_alwaysEmitIntoClient
    @inline(__always)
    consuming func serializeEnumCase(_ name: String, associatedValueCount: Int, _ associatedValueClosure: (inout StructSerializer) throws(SerializationError) -> Void) throws(SerializationError) {
        // TODO: watchOS 32-bit
        try self.serializeEnumCase(name.utf8Span, associatedValueCount: associatedValueCount, associatedValueClosure)
    }
    
    @_alwaysEmitIntoClient
    @inline(__always)
    consuming func serializeEnumCase(_ name: StaticString, associatedValueCount: Int, _ associatedValueClosure: (inout StructSerializer) throws(SerializationError) -> Void) throws(SerializationError) {
        if name.hasPointerRepresentation {
            let utf8Span = UTF8Span(unchecked: .init(_unsafeStart: name.utf8Start, count: name.utf8CodeUnitCount), isKnownASCII: false)
            try self.serializeEnumCase(utf8Span, associatedValueCount: associatedValueCount, associatedValueClosure)
        } else {
#if $Embedded
            fatalError("non-pointer representation not supported in embedded Swift")
#else
            // TODO: More efficient without allocations.
            try self.serializeEnumCase(String(name.unicodeScalar).utf8Span, associatedValueCount: associatedValueCount, associatedValueClosure)
#endif
        }
    }
}

extension CommonSerializer where Self: ~Copyable & ~Escapable {
    /// Convenience: serialize a JSONSerializable value using its default implementation.
    @inline(__always)
    @_alwaysEmitIntoClient
    public consuming func serialize<T: CommonSerializable & ~Copyable>(_ value: borrowing T) throws(SerializationError) {
        try value.serialize(to: self)
    }
    
    // Copyable overload by default calls back into the ~Copyable one. See above.
    @inline(__always)
    @_alwaysEmitIntoClient
    public consuming func serialize<T: CommonSerializable>(_ value: borrowing T) throws(SerializationError) {
        try value.serialize(to: self)
    }
    
    /// Convenience: serialize using an explicit context (inout version for stateful contexts).
    @inline(__always)
    @_alwaysEmitIntoClient
    public consuming func serialize<T: CommonSerializableWithContext & ~Copyable>(_ value: borrowing T, context: inout T.CommonSerializationContext) throws(SerializationError) {
        try value.serialize(to: self, context: &context)
    }
    
    /// Convenience: serialize using an explicit context (copyable version for static member syntax).
    /// This enables clean syntax: `serializer.serialize(date, context: .iso8601)`
    @inline(__always)
    @_alwaysEmitIntoClient
    public consuming func serialize<T: CommonSerializableWithContext & ~Copyable>(_ value: borrowing T, context: T.CommonSerializationContext) throws(SerializationError) where T.CommonSerializationContext: Copyable {
        try value.serialize(to: self, context: context)
    }
}

/// What struct and dictionary serializers have in common: values keyed by text. Every keyed `serialize`
/// overload funnels into the one `UTF8Span`-keyed requirement; `String` and `SerializationField` keys are
/// conveniences that convert to it. "String" here means UTF-8 text, not `Swift.String` (as with
/// `DeserializationStringVisitor`).
///
/// Serialize each entry by calling `valueSerializer(forKey:)` and consuming the returned serializer, and call
/// `finish()` when done. A value serializer that serializes nothing is replaced by an empty dictionary.
public protocol CommonStringKeyedSerializer: ~Copyable, ~Escapable {
    associatedtype ValueSerializer: CommonSerializer & ~Copyable & ~Escapable

    /// The serializer for the value of the entry named `key`. The returned serializer depends on `key`'s storage,
    /// so it can't outlive it.
    @_lifetime(&self, copy key)
    mutating func valueSerializer(forKey key: UTF8Span) throws(SerializationError) -> ValueSerializer

    /// Completes the container. It must be called when all of its contents have been serialized, or the output is
    /// incomplete. (`serializeStruct(…) { }` and `serializeDictionary(…) { }` create the container, call the closure and
    /// call `finish()` for you.)
    consuming func finish() throws(SerializationError)

    var structurePath: StructurePath { get }
}

/// A type that can serialize a string-based dictionary based on "common"
/// data types into a native format for external representation.
///
/// Besides string keys (`valueSerializer(forKey:)`), a pair can be serialized by calling `keySerializer()` and then
/// `valueSerializer()` (in that order), consuming each returned serializer.
public protocol CommonDictionarySerializer: CommonStringKeyedSerializer, ~Copyable, ~Escapable {
    associatedtype KeySerializer: CommonSerializer & ~Copyable & ~Escapable

    /// The serializer for the next pair's key.
    @_lifetime(&self)
    mutating func keySerializer() throws(SerializationError) -> KeySerializer

    /// The serializer for the value of the key just serialized.
    @_lifetime(&self)
    mutating func valueSerializer() throws(SerializationError) -> ValueSerializer
}

public extension CommonDictionarySerializer where Self: ~Copyable & ~Escapable {
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    mutating func serialize<K: CommonSerializable & ~Copyable, V: CommonSerializable & ~Copyable>(key: borrowing K, value: borrowing V) throws(SerializationError) {
        try self.keySerializer().serialize(key)
        try self.valueSerializer().serialize(value)
    }
}

/// A type that can serialize a struct type based on "common" data types into a native format for
/// external representation.
public protocol CommonStructSerializer: CommonStringKeyedSerializer, ~Copyable, ~Escapable { }

// Written once for both struct and dictionary serializers.
public extension CommonStringKeyedSerializer where Self: ~Copyable & ~Escapable {
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    mutating func serialize(key: UTF8Span, valueSerializer: (consuming ValueSerializer) throws(SerializationError) -> Void) throws(SerializationError) {
        try valueSerializer(try self.valueSerializer(forKey: key))
    }

    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    mutating func serialize(key: String, valueSerializer: (consuming ValueSerializer) throws(SerializationError) -> Void) throws(SerializationError) {
        let span = key.utf8Span
        try valueSerializer(try self.valueSerializer(forKey: span))
        withExtendedLifetime(span) {}
    }

    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    mutating func serialize(key: String, value: borrowing some CommonSerializable & ~Copyable) throws(SerializationError) {
        let span = key.utf8Span
        try self.valueSerializer(forKey: span).serialize(value)
        withExtendedLifetime(span) {}
    }

    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    mutating func serialize(key: UTF8Span, value: borrowing some CommonSerializable & ~Copyable) throws(SerializationError) {
        try self.valueSerializer(forKey: key).serialize(value)
    }

#if !hasFeature(Embedded)
    @_disfavoredOverload
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    mutating func serialize(key: String, value: some Encodable) throws(SerializationError) {
        let span = key.utf8Span
        try self.valueSerializer(forKey: span).serialize(value)
        withExtendedLifetime(span) {}
    }

    @_disfavoredOverload
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    mutating func serialize(key: UTF8Span, value: some Encodable) throws(SerializationError) {
        try self.valueSerializer(forKey: key).serialize(value)
    }
#endif
}

public extension CommonStructSerializer where Self: ~Copyable & ~Escapable {
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    mutating func serialize(field: some SerializationField, valueSerializer: (consuming ValueSerializer) throws(SerializationError) -> Void) throws(SerializationError) {
        try field.withUTF8Span { span throws(SerializationError) in
            try valueSerializer(try self.valueSerializer(forKey: span))
        }
    }

    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    mutating func serialize(field: some SerializationField, value: borrowing some CommonSerializable & ~Copyable) throws(SerializationError) {
        try field.withUTF8Span { span throws(SerializationError) in
            try self.valueSerializer(forKey: span).serialize(value)
        }
    }

#if !hasFeature(Embedded)
    @_disfavoredOverload
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    mutating func serialize(field: some SerializationField, value: some Encodable) throws(SerializationError) {
        try field.withUTF8Span { span throws(SerializationError) in
            try self.valueSerializer(forKey: span).serialize(value)
        }
    }
#endif
}

/// A type that can serialize an array based on "common" data types into
/// a native format for external representation.
///
/// Serialize each element by calling `elementSerializer()` and consuming the returned serializer, and
/// call `finish()` when done. An element serializer that serializes nothing is replaced by an empty dictionary.
public protocol CommonArraySerializer: ~Copyable, ~Escapable {
    associatedtype ElementSerializer: CommonSerializer & ~Copyable & ~Escapable
    
    /// The serializer for the next element.
    @_lifetime(&self)
    mutating func elementSerializer() throws(SerializationError) -> ElementSerializer
    
    /// Completes the array. It must be called when all of its contents have been serialized, or the output is
    /// incomplete. (`serializeArray(…) { }` creates the container, calls the closure and calls `finish()` for you.)
    consuming func finish() throws(SerializationError)
    
    var structurePath: StructurePath { get }
}

extension CommonArraySerializer where Self: ~Copyable & ~Escapable {
    /// Convenience: serialize a CommonSerializable value directly.
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func serialize<T: CommonSerializable & ~Copyable>(_ value: borrowing T) throws(SerializationError) {
        try self.elementSerializer().serialize(value)
    }
    
#if !hasFeature(Embedded)
    /// Convenience: serialize an Encodable value directly.
    @_disfavoredOverload
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func serialize<T: Encodable>(_ value: T) throws(SerializationError) {
        try self.elementSerializer().serialize(value)
    }
#endif
    
    /// Convenience: serialize each CommonSerializable element of a span, in order.
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func serializeElements<T: CommonSerializable & ~Copyable>(_ elements: Span<T>) throws(SerializationError) {
        for i in elements.indices {
            try self.serialize(elements[i])
        }
    }
    
#if !hasFeature(Embedded)
    /// Convenience: serialize each Encodable element of a span, in order.
    @_disfavoredOverload
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func serializeElements<T: Encodable>(_ elements: Span<T>) throws(SerializationError) {
        for i in elements.indices {
            try self.serialize(elements[i])
        }
    }
#endif
}


// Fall back error implementations:
public extension CommonSerializer where Self: ~Copyable & ~Escapable {
    consuming func serializeNil() throws(SerializationError) { throw SerializationError.unsupportedSerializationType("nil") }
    consuming func serialize(_ bool: Bool) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("boolean") }
    consuming func serialize(_ value: Int) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("Int") }
    consuming func serialize(_ value: Int8) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("Int8") }
    consuming func serialize(_ value: Int16) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("Int16") }
    consuming func serialize(_ value: Int32) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("Int32") }
    consuming func serialize(_ value: Int64) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("Int64") }
    consuming func serialize(_ value: Int128) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("Int128") }
    consuming func serialize(_ value: UInt) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("UInt") }
    consuming func serialize(_ value: UInt8) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("UInt8") }
    consuming func serialize(_ value: UInt16) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("UInt16") }
    consuming func serialize(_ value: UInt32) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("UInt32") }
    consuming func serialize(_ value: UInt64) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("UInt64") }
    consuming func serialize(_ value: UInt128) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("UInt128") }
    consuming func serialize(_ value: Float) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("Float") }
    consuming func serialize(_ value: Double) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("Double") }
    consuming func serialize(_ string: String) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("string") }
    consuming func serializeString(_ span: UTF8Span) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("string (UTF8Span)") }
    @_lifetime(copy self)
    consuming func beginStruct(fieldCount: Int?) throws(SerializationError) -> StructSerializer { throw SerializationError.unsupportedSerializationType("struct") }
    @_lifetime(copy self)
    consuming func beginDictionary(pairCount: Int?) throws(SerializationError) -> DictionarySerializer { throw SerializationError.unsupportedSerializationType("dictionary") }
    @_lifetime(copy self)
    consuming func beginArray(elementCount: Int?) throws(SerializationError) -> ArraySerializer { throw SerializationError.unsupportedSerializationType("array") }
    @_lifetime(copy self)
    consuming func beginBytes(byteCount: Int?) throws(SerializationError) -> BytesSerializer { throw SerializationError.unsupportedSerializationType("bytes") }
    consuming func serializeEnumCase(_ name: UTF8Span) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("enum") }
    @_lifetime(copy self)
    consuming func beginEnumCase(_ field: some SerializationField, associatedValueCount: Int) throws(SerializationError) -> StructSerializer { throw SerializationError.unsupportedSerializationType("enum") }
    @_lifetime(copy self)
    consuming func beginEnumCase(_ name: UTF8Span, associatedValueCount: Int) throws(SerializationError) -> StructSerializer { throw SerializationError.unsupportedSerializationType("enum") }
#if !hasFeature(Embedded)
    @_disfavoredOverload
    consuming func serialize(_ value: some Encodable) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("Encodable") }
#endif
}


/// Serializes a byte string that arrives in one or more pieces.
///
/// Call `CommonSerializer.beginBytes(byteCount:)` to get one. `finish()` must be called.
public protocol CommonBytesSerializer: ~Copyable, ~Escapable {
    /// Appends one byte.
    mutating func serialize(_ byte: UInt8) throws(SerializationError)
    
    /// Appends a span of bytes.
    mutating func serialize(_ bytes: RawSpan) throws(SerializationError)
    
    /// Ends the byte string. It must be called, or the serializer's output is left incomplete.
    consuming func finish() throws(SerializationError)
}

// MARK: Bytes conveniences

public extension CommonSerializer where Self: ~Copyable & ~Escapable {
    /// Serializes a `RawSpan` as bytes, in whatever representation is best for the format implemented by the serializer.
    @_alwaysEmitIntoClient
    consuming func serializeBytes(_ span: RawSpan) throws(SerializationError) {
        var bytesSerializer = try self.beginBytes(byteCount: span.byteCount)
        try bytesSerializer.serialize(span)
        try bytesSerializer.finish()
    }
    
    /// Serializes the bytes in `bytes`, in whatever representation is best for the format implemented by the serializer.
    ///
    /// - parameter byteCount: The exact number of bytes in `bytes`, if known. See `beginBytes(byteCount:)`.
    @_alwaysEmitIntoClient
    consuming func serializeBytes(_ bytes: some Sequence<UInt8>, byteCount: Int? = nil) throws(SerializationError) {
        var bytesSerializer = try self.beginBytes(byteCount: byteCount)
        for byte in bytes {
            try bytesSerializer.serialize(byte)
        }
        try bytesSerializer.finish()
    }
    
    /// Serializes bytes written by `body` in pieces: the closure form of `beginBytes(byteCount:)`.
    @_alwaysEmitIntoClient
    consuming func serializeBytes(byteCount: Int? = nil, _ body: (inout BytesSerializer) throws(SerializationError) -> Void) throws(SerializationError) {
        var bytesSerializer = try self.beginBytes(byteCount: byteCount)
        try body(&bytesSerializer)
        try bytesSerializer.finish()
    }
}
