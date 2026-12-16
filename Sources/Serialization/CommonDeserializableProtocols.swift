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


/// A type that can deserialize itself from an external representation based on "common" data types.
public protocol CommonDeserializable: ~Copyable {
    /// Creates a new instance by deserialization from the given deserializer.
    ///
    /// This initializer throws an error if reading from the deserializer fails, or
    /// if the data read is corrupted or otherwise invalid.
    ///
    /// - Parameter deserializer: The deserializer to read data from.
    static func deserialize(from deserializer: consuming some (CommonDeserializer & ~Copyable & ~Escapable)) throws(DeserializationError) -> Self
}

public protocol CommonDeserializableWithContext: ~Copyable {
    associatedtype CommonDeserializationContext: ~Copyable & ~Escapable
    static func deserialize<D: CommonDeserializer & ~Copyable & ~Escapable>(from deserializer: consuming D, context: inout CommonDeserializationContext) throws(DeserializationError) -> Self
}

// Convenience for Copyable contexts - allows static member syntax
extension CommonDeserializableWithContext where Self: ~Copyable, CommonDeserializationContext: Copyable {
    @inline(__always)
    @_alwaysEmitIntoClient
    public static func deserialize<D: CommonDeserializer & ~Copyable & ~Escapable>(from deserializer: consuming D, context: CommonDeserializationContext) throws(DeserializationError) -> Self {
        var mutableContext = context
        return try Self.deserialize(from: deserializer, context: &mutableContext)
    }
}

public protocol CommonFieldDeserializer: ~Escapable {
    @inlinable
    func deserialize<T: DeserializationField>(_: T.Type) throws(DeserializationError) -> T
    
    @inlinable
    func matches(_ field: some DeserializationField) -> Bool
}

public protocol CommonDeserializationVisitor: DeserializationBoolVisitor, DeserializationNumberVisitor, DeserializationStringVisitor, DeserializationBytesVisitor, ~Copyable, ~Escapable {
    @_lifetime(deserializer: copy deserializer)
    @_lifetime(immortal)
    func visit(deserializer: inout some CommonDictionaryDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> DeserializedValue
    @_lifetime(deserializer: copy deserializer)
    @_lifetime(immortal)
    func visit(deserializer: inout some CommonArrayDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> DeserializedValue

    @_lifetime(immortal)
    func visitNone() throws(DeserializationError) -> DeserializedValue
}

// TODO: Traditional Decodable support

/// A type that can deserialize values based on "common" data types from a native format
///  into in-memory representations.
public protocol CommonDeserializer: ~Copyable, ~Escapable {
    associatedtype StructDeserializer: CommonStructDeserializer & ~Copyable & ~Escapable
    associatedtype DictionaryDeserializer: CommonDictionaryDeserializer & ~Copyable & ~Escapable
    associatedtype ArrayDeserializer: CommonArrayDeserializer & ~Copyable & ~Escapable
    associatedtype FieldDeserializer: CommonFieldDeserializer & ~Escapable
    
    // TODO: This overload is a workaround for the inability for deserializer to dynamically cast particular Copyable types to T: CommonDeserializable & ~Copyable. It has a default implementation that calls into the normal ~Copyable path.
    consuming func deserialize<T: CommonDeserializable>(_: T.Type) throws(DeserializationError) -> T
    
    /// Starts deserialization a struct. Read its fields from the returned deserializer, then call `finish()`.
    @_lifetime(copy self)
    consuming func beginStruct() throws(DeserializationError) -> StructDeserializer
    
    /// Starts deserialization a dictionary. Read its entries from the returned deserializer, then call `finish()`.
    @_lifetime(copy self)
    consuming func beginDictionary() throws(DeserializationError) -> DictionaryDeserializer
    
    /// Starts deserialization an array. Read its elements from the returned deserializer, then call `finish()`.
    @_lifetime(copy self)
    consuming func beginArray() throws(DeserializationError) -> ArrayDeserializer
    
    // MARK: - Enum Deserialization

    /// Starts deserialization an enum case.
    ///
    /// The returned struct deserializer has one field, the case, whose value is a struct holding the case's associated
    /// values. Read the case with `nextField(_:)`, get the associated values with `nextValue().beginStruct()`, and
    /// finish that struct. Then call `finishEnumCase()`, which checks that nothing else follows the case and ends the
    /// enum.
    ///
    /// The default implementation calls `beginStruct()`, which suits formats that write an enum case as
    /// `{"case": {...}}`. A format that writes cases another way can provide its own deserializer with the same shape.
    @_lifetime(copy self)
    consuming func beginEnumCase() throws(DeserializationError) -> StructDeserializer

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
    /// Deserializes a half-precision value. The default implementation deserializes a `Float` and
    /// throws if it is not representable as `Float16`.
    consuming func deserialize(_ type: Float16.Type) throws(DeserializationError) -> Float16
#endif

    consuming func deserialize(_ type: Double.Type) throws(DeserializationError) -> Double
    
    consuming func deserialize(_: String.Type) throws(DeserializationError) -> String
    
    @_lifetime(copy self)
    consuming func deserializeString<V: DeserializationStringVisitor & ~Copyable>(_ visitor: borrowing V) throws(DeserializationError) -> V.DeserializedValue
    
    @_lifetime(self: copy self)
    mutating func deserializeNil() throws(DeserializationError) -> Bool
    
    /// Skips the value without deserialization it.
    ///
    /// Only a self-describing format can support this. If a value can be read only by knowing its type in
    /// advance, there is no way to find where it ends, and the deserializer throws
    /// `DeserializationError.unsupportedType(_:)`.
    ///
    /// The default implementation deserializes the value with `deserializeAny(_:)` and discards the result, so it throws for
    /// any deserializer that doesn't support `deserializeAny(_:)`.
    ///
    /// Containers depend on the same ability to skip the fields, elements and entries that are never deserialized.
    consuming func skip() throws(DeserializationError)
    
    // TODO: Require this, or just have `deserializeAny` throw?
    var supportsDeserializeAny: Bool { get }
    
    @_lifetime(copy self)
    consuming func deserializeAny<V: CommonDeserializationVisitor>(_ visitor: V) throws(DeserializationError) -> V.DeserializedValue
    
    /// Deserialize a value using a visitor, with a hint that a collection of bytes is expected in the serialized data.
    ///
    /// - parameter visitor: An instance of the type that will create the `DeserializedValue`
    ///   from the bytes the deserializer makes it visit.
    /// - returns: The value created by the `visitor`.
    /// - throws: TBD. An error thrown by the `visitor`. Others?
    @_lifetime(copy self)
    consuming func deserializeBytes<V: DeserializationBytesVisitor & ~Copyable>(_ visitor: borrowing V) throws(DeserializationError) -> V.DeserializedValue
    
#if !hasFeature(Embedded)
    /// Deserializes a value conforming to the standard `Decodable` protocol using `deserializeAny` and an `AdaptorDecoder`.
    ///
    /// This method provides a bridge between the new `CommonDeserializer` protocol and the existing `Decodable` protocol
    /// by using `deserializeAny` to capture the raw value and then wrapping it in an `AdaptorDecoder` for standard deserialization.
    ///
    /// - parameter type: The type of value to deserialize.
    /// - returns: The deserialized value.
    /// - throws: `DeserializationError` if deserialization fails.
    @_disfavoredOverload
    consuming func deserialize<D: Decodable>(_: D.Type) throws(DeserializationError) -> D
#endif
    
    var structurePath: StructurePath { get }
}

extension CommonDeserializer where Self: ~Copyable & ~Escapable {
    @inline(__always)
    @_alwaysEmitIntoClient
    public consuming func deserialize<T: CommonDeserializable & ~Copyable>(_: T.Type) throws(DeserializationError) -> T {
        try T.deserialize(from: self)
    }
    
    @inline(__always)
    @_alwaysEmitIntoClient
    public consuming func deserialize<T: CommonDeserializable>(_: T.Type) throws(DeserializationError) -> T {
        try T.deserialize(from: self)
    }
    
    /// Convenience: deserialize a CommonDeserializable type using its default implementation, using return value type inference to determine the deserializable type
    @inline(__always)
    @_alwaysEmitIntoClient
    public consuming func deserialize<T: CommonDeserializable & ~Copyable>() throws(DeserializationError) -> T {
        try T.deserialize(from: self)
    }
    
    @inline(__always)
    @_alwaysEmitIntoClient
    public consuming func deserialize<T: CommonDeserializableWithContext & ~Copyable>(context: inout T.CommonDeserializationContext) throws(DeserializationError) -> T {
        try T.deserialize(from: self, context: &context)
    }
    
    /// Convenience: deserialize using an explicit context (inout version for stateful contexts).
    @inline(__always)
    @_alwaysEmitIntoClient
    public consuming func deserialize<T: CommonDeserializableWithContext & ~Copyable>(_ type: T.Type, context: inout T.CommonDeserializationContext) throws(DeserializationError) -> T {
        try T.deserialize(from: self, context: &context)
    }
    
    /// Convenience: deserialize using an explicit context (copyable version for static member syntax).
    /// This enables clean syntax: `deserializer.deserialize(Date.self, context: .iso8601)`
    @inline(__always)
    @_alwaysEmitIntoClient
    public consuming func deserialize<T: CommonDeserializableWithContext & ~Copyable>(_ type: T.Type, context: T.CommonDeserializationContext) throws(DeserializationError) -> T where T.CommonDeserializationContext: Copyable {
        try T.deserialize(from: self, context: context)
    }
}

/// Deserializes the leading fields of a struct on the assumption that they arrive in a known order.
///
/// Call `expect(_:required:)` for each field in order. It returns the field's value deserializer if the next key is that
/// field and `nil` otherwise, in which case later calls return `nil` without looking. Then call
/// `resumeUnorderedFields()`.
@frozen
public struct ExpectedOrderDeserializer<Field: DeserializationField, Base: CommonStructDeserializer & ~Copyable & ~Escapable>: ~Copyable, ~Escapable {
    @usableFromInline package var base: Base
    @usableFromInline package var isInOrder: Bool
    
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(copy base)
    public init(base: consuming Base) {
        self.base = base
        self.isInOrder = true
    }
    
    /// Returns the struct deserializer for the fields that didn't arrive in order, or `nil` if there are none.
    ///
    /// If every field arrived in order, this also finishes the struct, skipping any fields after the expected ones,
    /// and returns `nil`. Otherwise it returns the struct deserializer, positioned at the first field that didn't match.
    /// The caller must deserialize the remaining fields and call `finish()` on it.
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(copy self)
    public consuming func resumeUnorderedFields() throws(DeserializationError) -> Base? {
        if isInOrder {
            try base.finish()
            return nil
        }
        return base
    }
}

extension ExpectedOrderDeserializer where Base: ~Copyable & ~Escapable {
    /// The value deserializer for the next field if its key is `field`; otherwise `nil`.
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(&self)
    public mutating func expect(_ field: Field, required: Bool = true) throws(DeserializationError) -> Base.ValueDeserializer? {
        try base.expectField(field, inOrder: &isInOrder, required: required)
    }
    
    /// The value deserializer for the next field if its key is `field`, a field of some other type; otherwise `nil`.
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(&self)
    public mutating func expect<Other: DeserializationField>(_ field: Other, required: Bool = true) throws(DeserializationError) -> Base.ValueDeserializer? {
        try base.expectField(field, inOrder: &isInOrder, required: required)
    }
}

/// An enum case being deserialized: the case, as a `Field`, and a way to reach its associated values.
///
/// Read `field`, get the associated values with `associatedValues()` and finish that struct, then call `finish()`.
@frozen
public struct EnumCaseDeserializer<Field: DeserializationField, Base: CommonStructDeserializer & ~Copyable & ~Escapable>: ~Copyable, ~Escapable {
    /// The case being deserialized.
    public let field: Field
    @usableFromInline package var base: Base
    
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(copy base)
    public init(field: Field, base: consuming Base) {
        self.field = field
        self.base = base
    }
    
    /// Ends the enum case, throwing if anything follows the case.
    @_alwaysEmitIntoClient
    @inline(__always)
    public consuming func finish() throws(DeserializationError) {
        try base.finishEnumCase()
    }
}

extension EnumCaseDeserializer where Base: ~Copyable & ~Escapable {
    /// The deserializer for the case's associated values. Finish it before calling `finish()` on this deserializer.
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(&self)
    public mutating func associatedValues() throws(DeserializationError) -> Base.ValueDeserializer.StructDeserializer {
        try base.nextValue().beginStruct()
    }
}

/// A deserializer for the fields of a struct (or the string-keyed entries of a dictionary), one at a time.
///
/// Call `nextField()` or `nextKey()` for a key, and then `nextValue()` for its value, until the key is `nil`
/// (or `expectField` for fields expected in a particular order). A value that isn't asked for, or whose deserializer is
/// dropped without deserialization anything, is skipped. Call `finish()` to skip what is left and end the struct.
public protocol CommonStructDeserializer: ~Copyable, ~Escapable {
    associatedtype FieldDeserializer: CommonFieldDeserializer & ~Escapable
    associatedtype ValueDeserializer: CommonDeserializer & ~Copyable & ~Escapable
    
    /// The next field's key, or `nil` after the last field. Follow it with `nextValue()`.
    @_lifetime(self: copy self)
    @_lifetime(copy self)
    mutating func nextField() throws(DeserializationError) -> FieldDeserializer?
    
    /// The next entry's key as a string, or `nil` after the last entry. Follow it with `nextValue()`.
    @_lifetime(self: copy self)
    mutating func nextKey() throws(DeserializationError) -> String?
    
    /// The deserializer for the value of the key that `nextField()` or `nextKey()` just returned.
    @_lifetime(&self)
    mutating func nextValue() throws(DeserializationError) -> ValueDeserializer
    
    /// The value deserializer for the next field if its key matches; otherwise `nil`, and the struct is left where it was.
    @_lifetime(&self)
    mutating func expectField(required: Bool, matchingClosure: (UTF8Span) -> Bool) throws(DeserializationError) -> ValueDeserializer?
    
    /// Skips any fields not yet deserialized and ends the struct. It must be called, or the deserializer is left in the
    /// middle of the struct. (`deserializeStruct { }` creates the deserializer, calls the closure and calls `finish()` for you.)
    consuming func finish() throws(DeserializationError)
    
    var capacityHint: Int? { get }
    var structurePath: StructurePath { get }
}

public extension CommonStructDeserializer where Self: ~Copyable & ~Escapable {
    var capacityHint: Int? { nil }
    
    /// Ends an enum case started with `beginEnumCase()`, throwing if anything follows the case.
    @_alwaysEmitIntoClient
    @inline(__always)
    consuming func finishEnumCase() throws(DeserializationError) {
        if case .some = try self.nextField() {
            throw .dataCorrupted(at: self.structurePath, message: "Expected exactly one key-value pair for enum case")
        }
        try self.finish()
    }
    
    /// Starts deserialization the leading fields as `Field`s that are expected in order. See `ExpectedOrderDeserializer`.
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(copy self)
    consuming func beginExpectedOrder<Field: DeserializationField>(_ type: Field.Type) -> ExpectedOrderDeserializer<Field, Self> {
        ExpectedOrderDeserializer(base: self)
    }
    
    /// Returns the next field's key as a `Field`, or `nil` if there are no more fields.
    ///
    /// Call `nextValue()` next to get the deserializer for the field's value. Whether a key that doesn't name a known
    /// field throws or maps to a case such as `unknown` is up to `Field`.
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(self: copy self)
    mutating func nextField<Field: DeserializationField>(_ type: Field.Type) throws(DeserializationError) -> Field? {
        guard let fieldDeserializer = try self.nextField() else { return nil }
        return try fieldDeserializer.deserialize(Field.self)
    }
    
    /// The value deserializer for the next field if its key is `field`. `inOrder` tracks whether the fields are still
    /// arriving in the expected order; once it is `false`, this returns `nil` without looking.
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(&self)
    mutating func expectField(_ field: some DeserializationField, inOrder: inout Bool, required: Bool = true) throws(DeserializationError) -> ValueDeserializer? {
        guard inOrder else { return nil }
        if let valueDeserializer = try self.expectField(required: required, matchingClosure: { span in field.matches(span) }) {
            return valueDeserializer
        }
        inOrder = !required
        return nil
    }
    
    // MARK: Closure conveniences
    
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(self: copy self)
    mutating func deserializeEachField(_ fieldDeserializerClosure: (inout FieldDeserializer) throws(DeserializationError) -> Void, andValue valueDeserializerClosure: (consuming ValueDeserializer) throws(DeserializationError) -> Void) throws(DeserializationError) {
        while var fieldDeserializer = try self.nextField() {
            try fieldDeserializerClosure(&fieldDeserializer)
            try valueDeserializerClosure(try self.nextValue())
        }
    }
    
    /// Calls `closure` with each entry's string key and value deserializer. Returning `true` stops early, leaving the rest
    /// for later calls.
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(self: copy self)
    mutating func deserializeEachKeyAndValue(_ closure: (String, consuming ValueDeserializer) throws(DeserializationError) -> Bool) throws(DeserializationError) {
        while let key = try self.nextKey() {
            if try closure(key, try self.nextValue()) { return }
        }
    }
    
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(self: copy self)
    mutating func deserializeEachKeyAndValue(_ closure: (String, consuming ValueDeserializer) throws(DeserializationError) -> Void) throws(DeserializationError) {
        while let key = try self.nextKey() {
            try closure(key, try self.nextValue())
        }
    }
}

/// A deserializer for the entries of a dictionary whose keys are deserialized like any other value.
///
/// Call `nextKeyDeserializer()` for a key and `nextValue()` for its value, until the key is `nil`, then `finish()`.
public protocol CommonDictionaryDeserializer: ~Copyable, ~Escapable {
    associatedtype KeyDeserializer: CommonDeserializer & ~Copyable & ~Escapable
    associatedtype ValueDeserializer: CommonDeserializer & ~Copyable & ~Escapable
    
    /// The deserializer for the next entry's key, or `nil` after the last entry. Follow it with `nextValue()`.
    @_lifetime(&self)
    mutating func nextKeyDeserializer() throws(DeserializationError) -> KeyDeserializer?
    
    /// The next entry's key as a string, or `nil` after the last entry. Follow it with `nextValue()`.
    ///
    /// The default implementation deserializes the key as a `String` with `nextKeyDeserializer()`, so it throws for a format
    /// whose keys are not strings. A deserializer can implement this directly to avoid the key deserializer.
    @_lifetime(self: copy self)
    mutating func nextKey() throws(DeserializationError) -> String?
    
    /// The deserializer for the value of the entry whose key `nextKeyDeserializer()` just returned.
    @_lifetime(&self)
    mutating func nextValue() throws(DeserializationError) -> ValueDeserializer
    
    /// Skips any entries not yet deserialized and ends the dictionary. It must be called, or the deserializer is left in the
    /// middle of the dictionary. (`deserializeDictionary { }` calls it for you.)
    consuming func finish() throws(DeserializationError)
    
    var capacityHint: Int? { get }
    var structurePath: StructurePath { get }
}

public extension CommonDictionaryDeserializer where Self: ~Copyable & ~Escapable {
    var capacityHint: Int? { nil }
    
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(self: copy self)
    mutating func nextKey() throws(DeserializationError) -> String? {
        guard let keyDeserializer = try self.nextKeyDeserializer() else { return nil }
        return try keyDeserializer.deserialize(String.self)
    }
    
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(self: copy self)
    mutating func deserializeEachKey(_ keyDeserializationClosure: (consuming KeyDeserializer) throws(DeserializationError) -> Void, andValue valueDeserializerClosure: (consuming ValueDeserializer) throws(DeserializationError) -> Void) throws(DeserializationError) {
        while let keyDeserializer = try self.nextKeyDeserializer() {
            try keyDeserializationClosure(keyDeserializer)
            try valueDeserializerClosure(try self.nextValue())
        }
    }
}

/// A deserializer for the elements of an array: call `nextElement()` until it returns `nil`, then `finish()`
/// (which skips any elements you stopped before).
public protocol CommonArrayDeserializer: ~Copyable, ~Escapable {
    associatedtype ElementDeserializer: CommonDeserializer & ~Copyable & ~Escapable
    
    /// The deserializer for the next element, or `nil` after the last one. The previous element's deserializer must be consumed.
    @_lifetime(&self)
    mutating func nextElement() throws(DeserializationError) -> ElementDeserializer?
    
    /// Skips any elements not yet deserialized and ends the array. It must be called, or the deserializer is left in the
    /// middle of the array. (`deserializeArray { }` calls it for you.)
    consuming func finish() throws(DeserializationError)
    
    var capacityHint: Int? { get }
    var structurePath: StructurePath { get }
}

public extension CommonArrayDeserializer where Self: ~Copyable & ~Escapable {
    var capacityHint: Int? { nil }
    
    // MARK: Closure conveniences
    
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(self: copy self)
    mutating func deserializeEachElement(_ closure: (consuming ElementDeserializer) throws(DeserializationError) -> Void) throws(DeserializationError) {
        while let elementDeserializer = try self.nextElement() {
            try closure(elementDeserializer)
        }
    }
    
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(self: copy self)
    mutating func deserializeNext<T: CommonDeserializable & ~Copyable>(_ t: T.Type) throws(DeserializationError) -> T? {
        guard let elementDeserializer = try self.nextElement() else { return nil }
        return try elementDeserializer.deserialize(t)
    }
    
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(self: copy self)
    mutating func deserializeRequiredNext<T: ~Copyable>(_ closure: (consuming ElementDeserializer) throws(DeserializationError) -> T) throws(DeserializationError) -> T {
        guard let elementDeserializer = try self.nextElement() else {
            throw .valueNotFound(expected: "array element")
        }
        return try closure(elementDeserializer)
    }
    
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(self: copy self)
    mutating func deserializeRequiredNext<T: CommonDeserializable & ~Copyable>(_ t: T.Type) throws(DeserializationError) -> T {
        return try deserializeRequiredNext { elementDeserializer throws(DeserializationError) in
            try elementDeserializer.deserialize(t)
        }
    }
    
#if !hasFeature(Embedded)
    @_disfavoredOverload
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(self: copy self)
    mutating func deserializeNext<T: Decodable>(_ t: T.Type) throws(DeserializationError) -> T? {
        guard let elementDeserializer = try self.nextElement() else { return nil }
        return try elementDeserializer.deserialize(t)
    }
    
    @_disfavoredOverload
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(self: copy self)
    mutating func deserializeRequiredNext<T: Decodable>(_ t: T.Type) throws(DeserializationError) -> T {
        return try deserializeRequiredNext { elementDeserializer throws(DeserializationError) in
            try elementDeserializer.deserialize(t)
        }
    }
#endif
}

#if !((os(macOS) || targetEnvironment(macCatalyst)) && arch(x86_64)) // Float16 is unavailable on Intel Macs
extension Float16 {
    /// Converts a deserialized `Float`, returning `nil` for finite values that overflow to infinity or
    /// underflow to zero, matching the JSON deserializers' policy for `Float` and `Double`.
    package init?(deserialization float: Float) {
        let result = Float16(float)
        if float.isFinite && (result.isInfinite || (result == 0 && float != 0)) {
            return nil
        }
        self = result
    }

    package static func notRepresentableError(_ float: Float, at structurePath: StructurePath) -> DeserializationError {
        .dataCorrupted(at: structurePath, message: "Number \(float) is not representable as Float16")
    }
}
#endif

public extension CommonDeserializer where Self: ~Copyable & ~Escapable {
#if !((os(macOS) || targetEnvironment(macCatalyst)) && arch(x86_64)) // Float16 is unavailable on Intel Macs
    consuming func deserialize(_ type: Float16.Type) throws(DeserializationError) -> Float16 {
        let path = structurePath
        let float = try deserialize(Float.self)
        guard let result = Float16(deserialization: float) else {
            throw Float16.notRepresentableError(float, at: path)
        }
        return result
    }
#endif
}

public extension CommonDeserializer where Self: ~Copyable & ~Escapable {
    @_lifetime(copy self)
    consuming func beginStruct() throws(DeserializationError) -> StructDeserializer {
        throw .unsupportedType("struct")
    }
    
    @_lifetime(copy self)
    consuming func beginDictionary() throws(DeserializationError) -> DictionaryDeserializer {
        throw .unsupportedType("dictionary")
    }
    
    @_lifetime(copy self)
    consuming func beginArray() throws(DeserializationError) -> ArrayDeserializer {
        throw .unsupportedType("array")
    }
    
    @_lifetime(copy self)
    consuming func beginEnumCase() throws(DeserializationError) -> StructDeserializer {
        try self.beginStruct()
    }
    
    /// Starts deserialization an enum case and reads the case as a `Field`.
    ///
    /// Get the associated values from the returned deserializer with `associatedValues()`, finish that struct, then call
    /// `finish()` on the deserializer.
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(copy self)
    consuming func beginEnumCase<Field: DeserializationField>(_ type: Field.Type) throws(DeserializationError) -> EnumCaseDeserializer<Field, StructDeserializer> {
        var base = try self.beginEnumCase()
        guard let fieldDeserializer = try base.nextField() else {
            throw .dataCorrupted(at: base.structurePath, message: "Missing enum case")
        }
        let field = try fieldDeserializer.deserialize(Field.self)
        return EnumCaseDeserializer(field: field, base: base)
    }
    
    // MARK: Closure conveniences
    
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(copy self)
    consuming func deserializeStruct<T: ~Copyable & ~Escapable>(_ closure: (inout StructDeserializer) throws(DeserializationError) -> T) throws(DeserializationError) -> T {
        var structDeserializer = try self.beginStruct()
        let result = try closure(&structDeserializer)
        try structDeserializer.finish()
        return result
    }
    
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(copy self)
    consuming func deserializeDictionary<T: ~Copyable & ~Escapable>(_ closure: (inout DictionaryDeserializer) throws(DeserializationError) -> T) throws(DeserializationError) -> T {
        var dictionaryDeserializer = try self.beginDictionary()
        let result = try closure(&dictionaryDeserializer)
        try dictionaryDeserializer.finish()
        return result
    }
    
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(copy self)
    consuming func deserializeArray<T: ~Copyable & ~Escapable>(_ closure: (inout ArrayDeserializer) throws(DeserializationError) -> T) throws(DeserializationError) -> T {
        var arrayDeserializer = try self.beginArray()
        let result = try closure(&arrayDeserializer)
        try arrayDeserializer.finish()
        return result
    }
    
    /// Calls `closure` with this deserializer unless the value is `nil`, which it consumes instead.
    @_alwaysEmitIntoClient
    @inline(__always)
    consuming func deserializeOptional(_ closure: (consuming Self) throws(DeserializationError) -> Void) throws(DeserializationError) {
        if try self.deserializeNil() {
            return
        }
        try closure(self)
    }
    
    /// Deserializes an enum case in two steps: `caseDeserializer` reads the case, then `valueDeserializer` reads the associated
    /// values.
    @_alwaysEmitIntoClient
    @inline(__always)
    consuming func deserializeEnumCase<T: ~Copyable>(
        _ caseDeserializer: (inout StructDeserializer.FieldDeserializer) throws(DeserializationError) -> Void,
        associatedValues valueDeserializer: (inout StructDeserializer.ValueDeserializer.StructDeserializer) throws(DeserializationError) -> T
    ) throws(DeserializationError) -> T {
        var enumDeserializer = try self.beginEnumCase()
        guard var fieldDeserializer = try enumDeserializer.nextField() else {
            throw .dataCorrupted(at: enumDeserializer.structurePath, message: "Missing enum case")
        }
        try caseDeserializer(&fieldDeserializer)
        var valuesDeserializer = try enumDeserializer.nextValue().beginStruct()
        let result = try valueDeserializer(&valuesDeserializer)
        try valuesDeserializer.finish()
        try enumDeserializer.finishEnumCase()
        return result
    }
    
    consuming func deserialize(_: Bool.Type) throws(DeserializationError) -> Bool { throw .unsupportedType("boolean") }
    
    consuming func deserialize(_ type: Int.Type) throws(DeserializationError) -> Int { throw .unsupportedType("Int") }
    
    consuming func deserialize(_ type: Int8.Type) throws(DeserializationError) -> Int8 { throw .unsupportedType("Int8") }
    
    consuming func deserialize(_ type: Int16.Type) throws(DeserializationError) -> Int16 { throw .unsupportedType("Int16") }
    
    consuming func deserialize(_ type: Int32.Type) throws(DeserializationError) -> Int32 { throw .unsupportedType("Int32") }
    
    consuming func deserialize(_ type: Int64.Type) throws(DeserializationError) -> Int64 { throw .unsupportedType("Int64") }
    
    consuming func deserialize(_ type: Int128.Type) throws(DeserializationError) -> Int128 { throw .unsupportedType("Int128") }
    
    consuming func deserialize(_ type: UInt.Type) throws(DeserializationError) -> UInt { throw .unsupportedType("UInt") }
    
    consuming func deserialize(_ type: UInt8.Type) throws(DeserializationError) -> UInt8 { throw .unsupportedType("UInt8") }
    
    consuming func deserialize(_ type: UInt16.Type) throws(DeserializationError) -> UInt16 { throw .unsupportedType("UInt16") }
    
    consuming func deserialize(_ type: UInt32.Type) throws(DeserializationError) -> UInt32 { throw .unsupportedType("UInt32") }
    
    consuming func deserialize(_ type: UInt64.Type) throws(DeserializationError) -> UInt64 { throw .unsupportedType("UInt64") }
    
    consuming func deserialize(_ type: UInt128.Type) throws(DeserializationError) -> UInt128 { throw .unsupportedType("UInt128") }
    
    consuming func deserialize(_ type: Float.Type) throws(DeserializationError) -> Float { throw .unsupportedType("Float") }
    
    consuming func deserialize(_ type: Double.Type) throws(DeserializationError) -> Double { throw .unsupportedType("Double") }
    
    consuming func deserialize(_: String.Type) throws(DeserializationError) -> String {
        try deserializeString(String.Visitor())
    }
    
    @_lifetime(copy self)
    consuming func deserializeString<V: DeserializationStringVisitor & ~Copyable>(_ visitor: borrowing V) throws(DeserializationError) -> V.DeserializedValue { throw .unsupportedType("string") }

    @_lifetime(self: copy self)
    mutating func deserializeNil() throws(DeserializationError) -> Bool { throw .unsupportedType("nil") }
    
    consuming func skip() throws(DeserializationError) {
        try self.deserializeAny(CommonSkipVisitor())
    }
    
    var supportsDeserializeAny: Bool { false }
    
    @_lifetime(copy self)
    consuming func deserializeAny<V: CommonDeserializationVisitor>(_ visitor: V) throws(DeserializationError) -> V.DeserializedValue  { throw .unsupportedType("any") }
    
    //    @_lifetime(self: copy self)
    //    mutating func deserializePrimitive() throws(DeserializationError) -> CommonSerializationPrimitive { throw .unsupportedType("primitive") }
    
    
    /// Deserialize a value using a visitor, with a hint that a collection of bytes is expected in the serialized data.
    ///
    /// - parameter visitor: An instance of the type that will create the `DeserializedValue`
    ///   from the bytes the deserializer makes it visit.
    /// - returns: The value created by the `visitor`.
    /// - throws: TBD. An error thrown by the `visitor`. Others?
    @_lifetime(copy self)
    consuming func deserializeBytes<V: DeserializationBytesVisitor & ~Copyable>(_ visitor: borrowing V) throws(DeserializationError) -> V.DeserializedValue  { throw .unsupportedType("bytes") }
}

public extension CommonDeserializationVisitor where Self: ~Copyable & ~Escapable {
    @_lifetime(deserializer: copy deserializer)
    @_lifetime(immortal)
    func visit(deserializer: inout some CommonDictionaryDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> DeserializedValue {
        throw .unsupportedType("dictionary")
    }
    
    @_lifetime(deserializer: copy deserializer)
    @_lifetime(immortal)
    func visit(deserializer: inout some CommonArrayDeserializer & ~Copyable & ~Escapable) throws(DeserializationError) -> DeserializedValue {
        throw .unsupportedType("sequence")
    }

    @_lifetime(immortal)
    func visitNone() throws(DeserializationError) -> DeserializedValue {
        throw .unsupportedType("none")
    }
    
    // A conformer of just DeserializationBytesVisitor or DeserializationStringVisitor is expected to implement these methods, but a general CommonDeserializationVisitor does not.
    
    @_lifetime(immortal)
    func visitUTF8Bytes(_ buffer: UTF8Span) throws(DeserializationError) -> DeserializedValue {
        throw .unsupportedType("UTF8 string bytes")
    }
    
    @_lifetime(immortal)
    func visitBytes(_ span: RawSpan) throws(DeserializationError) -> DeserializedValue {
        throw .unsupportedType("bytes")
    }
}

#if !hasFeature(Embedded)
public extension CommonDeserializer where Self: ~Copyable & ~Escapable {
    /// Default implementation for deserialization standard `Decodable` types using `deserializeAny` and `AdaptorDecoder`.
    ///
    /// This implementation uses a visitor pattern to capture the raw value as `LegacyCodablePrimitive` via `deserializeAny`,
    /// then wraps it in an `AdaptorDecoder` to provide the standard `Decoder` interface expected by `Decodable` types.
    @_disfavoredOverload
    consuming func deserialize<D: Decodable>(_: D.Type) throws(DeserializationError) -> D {
        guard self.supportsDeserializeAny else {
            throw .unsupportedType("any")
        }
        
        let visitor = CommonPrimitiveVisitor()
        let structurePath = self.structurePath.toCodingKeys()
        let element = try self.deserializeAny(visitor)
        let deserializer = AdaptorDecoder(value: element, decoderContext: [:], codingPath: structurePath)
        
        do {
            return try D(from: deserializer)
        } catch {
            // TODO: Wrap error better.
            throw .unsupportedType("Failed to deserialize \(D.self): \(error)")
        }
    }
}
#endif
