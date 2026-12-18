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

/// Unsafely discard any lifetime dependency on the `dependent` argument. Return
/// a value identical to `dependent` with a lifetime dependency on the caller's
/// borrow scope of the `source` argument.
@unsafe
@_unsafeNonescapableResult
@_alwaysEmitIntoClient
@_transparent
@_lifetime(borrow source)
internal func _overrideLifetime<
  T: ~Copyable & ~Escapable, U: ~Copyable & ~Escapable
>(
  _ dependent: consuming T, borrowing source: borrowing U
) -> T {
  // TODO: Remove @_unsafeNonescapableResult. Instead, the unsafe dependence
  // should be expressed by a builtin that is hidden within the function body.
  dependent
}

/// Unsafely discard any lifetime dependency on the `dependent` argument.
/// Return a value identical to `dependent` with a lifetime dependency
/// on the caller's exclusive borrow scope of the `source` argument.
@unsafe
@_unsafeNonescapableResult
@_alwaysEmitIntoClient
@_transparent
@_lifetime(&source)
internal func _overrideLifetime<
  T: ~Copyable & ~Escapable, U: ~Copyable & ~Escapable
>(
  _ dependent: consuming T,
  mutating source: inout U
) -> T {
  dependent
}

extension RawSpan {
    @inlinable
    @inline(__always)
    package func _loadByteUnchecked(_ offset: Int) -> UInt8 {
        unsafeLoadUnaligned(fromUncheckedByteOffset: offset, as: UInt8.self)
    }
}

extension String {
    @usableFromInline
    package static func _tryFromUTF8(_ span: borrowing RawSpan) -> String? {
        return span.withUnsafeBytes {
            _tryFromUTF8($0.bindMemory(to: UInt8.self))
        }
    }
}

/// The base protocol for all deserialization visitors.
public protocol BaseDeserializationVisitor: ~Copyable & ~Escapable {
    /// The type of value being deserialized.
    associatedtype DeserializedValue: ~Copyable & ~Escapable
}

/// A type that will visit a boolean value from a deserializer to produce a deserialized value.
public protocol DeserializationBoolVisitor: BaseDeserializationVisitor & ~Copyable & ~Escapable {
    /// Produces a `DeserializedValue` from the boolean encountered by the deserializer
    /// or throws an error if the value is invalid.
    @_lifetime(immortal)
    func visit(_ bool: Bool) throws(DeserializationError) -> DeserializedValue
}

public protocol DeserializationNumberVisitor: BaseDeserializationVisitor & ~Copyable & ~Escapable {
    /// Produces a `DeserializedValue` from the integer encountered by the deserializer
    /// or throws an error if the value is invalid.
    @_lifetime(immortal)
    func visit(_ integer: Int) throws(DeserializationError) -> DeserializedValue
    
    /// Produces a `DeserializedValue` from the integer encountered by the deserializer
    /// or throws an error if the value is invalid.
    @_lifetime(immortal)
    func visit(_ integer: Int8) throws(DeserializationError) -> DeserializedValue
    
    /// Produces a `DeserializedValue` from the integer encountered by the deserializer
    /// or throws an error if the value is invalid.
    @_lifetime(immortal)
    func visit(_ integer: Int16) throws(DeserializationError) -> DeserializedValue
    
    /// Produces a `DeserializedValue` from the integer encountered by the deserializer
    /// or throws an error if the value is invalid.
    @_lifetime(immortal)
    func visit(_ integer: Int32) throws(DeserializationError) -> DeserializedValue
    
    /// Produces a `DeserializedValue` from the integer encountered by the deserializer
    /// or throws an error if the value is invalid.
    @_lifetime(immortal)
    func visit(_ integer: Int64) throws(DeserializationError) -> DeserializedValue
    
    /// Produces a `DeserializedValue` from the integer encountered by the deserializer
    /// or throws an error if the value is invalid.
    @_lifetime(immortal)
    func visit(_ integer: Int128) throws(DeserializationError) -> DeserializedValue
    
    /// Produces a `DeserializedValue` from the integer encountered by the deserializer
    /// or throws an error if the value is invalid.
    @_lifetime(immortal)
    func visit(_ integer: UInt) throws(DeserializationError) -> DeserializedValue
    
    /// Produces a `DeserializedValue` from the integer encountered by the deserializer
    /// or throws an error if the value is invalid.
    @_lifetime(immortal)
    func visit(_ integer: UInt8) throws(DeserializationError) -> DeserializedValue
    
    /// Produces a `DeserializedValue` from the integer encountered by the deserializer
    /// or throws an error if the value is invalid.
    @_lifetime(immortal)
    func visit(_ integer: UInt16) throws(DeserializationError) -> DeserializedValue
    
    /// Produces a `DeserializedValue` from the integer encountered by the deserializer
    /// or throws an error if the value is invalid.
    @_lifetime(immortal)
    func visit(_ integer: UInt32) throws(DeserializationError) -> DeserializedValue
    
    /// Produces a `DeserializedValue` from the integer encountered by the deserializer
    /// or throws an error if the value is invalid.
    @_lifetime(immortal)
    func visit(_ integer: UInt64) throws(DeserializationError) -> DeserializedValue
    
    /// Produces a `DeserializedValue` from the integer encountered by the deserializer
    /// or throws an error if the value is invalid.
    @_lifetime(immortal)
    func visit(_ integer: UInt128) throws(DeserializationError) -> DeserializedValue
    
    /// Produces a `DeserializedValue` from the integer encountered by the deserializer
    /// or throws an error if the value is invalid.
    @_lifetime(immortal)
    func visit(_ double: Double) throws(DeserializationError) -> DeserializedValue
    
    /// Produces a `DeserializedValue` from the integer encountered by the deserializer
    /// or throws an error if the value is invalid.
    @_lifetime(immortal)
    func visit(_ float: Float) throws(DeserializationError) -> DeserializedValue

#if !((os(macOS) || targetEnvironment(macCatalyst)) && arch(x86_64)) // Float16 is unavailable on Intel Macs
    /// Produces a `DeserializedValue` from the half-precision value encountered by the deserializer
    /// or throws an error if the value is invalid. The default implementation calls `visit(_:Float)`.
    @_lifetime(immortal)
    func visit(_ float16: Float16) throws(DeserializationError) -> DeserializedValue
#endif
}

/// A type that will visit a numerical value from a deserializer to produce a deserialized value.
public extension DeserializationNumberVisitor where Self: ~Copyable & ~Escapable {
    @_lifetime(immortal)
    func visit(_ integer: Int) throws(DeserializationError) -> DeserializedValue { try visit(Int64(integer)) }
    @_lifetime(immortal)
    func visit(_ integer: Int8) throws(DeserializationError) -> DeserializedValue { try visit(Int64(integer)) }
    @_lifetime(immortal)
    func visit(_ integer: Int16) throws(DeserializationError) -> DeserializedValue { try visit(Int64(integer)) }
    @_lifetime(immortal)
    func visit(_ integer: Int32) throws(DeserializationError) -> DeserializedValue { try visit(Int64(integer)) }
    @_lifetime(immortal)
    func visit(_ integer: Int64) throws(DeserializationError) -> DeserializedValue { throw .unsupportedType("Int64") }
    @_lifetime(immortal)
    func visit(_ integer: Int128) throws(DeserializationError) -> DeserializedValue { throw .unsupportedType("Int128") }
    @_lifetime(immortal)
    func visit(_ integer: UInt) throws(DeserializationError) -> DeserializedValue { try visit(UInt64(integer)) }
    @_lifetime(immortal)
    func visit(_ integer: UInt8) throws(DeserializationError) -> DeserializedValue { try visit(UInt64(integer)) }
    @_lifetime(immortal)
    func visit(_ integer: UInt16) throws(DeserializationError) -> DeserializedValue { try visit(UInt64(integer)) }
    @_lifetime(immortal)
    func visit(_ integer: UInt32) throws(DeserializationError) -> DeserializedValue { try visit(UInt64(integer)) }
    @_lifetime(immortal)
    func visit(_ integer: UInt64) throws(DeserializationError) -> DeserializedValue { throw .unsupportedType("UInt64") }
    @_lifetime(immortal)
    func visit(_ integer: UInt128) throws(DeserializationError) -> DeserializedValue { throw .unsupportedType("UInt128") }
    @_lifetime(immortal)
    func visit(_ float: Float) throws(DeserializationError) -> DeserializedValue { try visit(Double(float)) }
#if !((os(macOS) || targetEnvironment(macCatalyst)) && arch(x86_64)) // Float16 is unavailable on Intel Macs
    @_lifetime(immortal)
    func visit(_ float16: Float16) throws(DeserializationError) -> DeserializedValue { try visit(Float(float16)) }
#endif
    @_lifetime(immortal)
    func visit(_ double: Double) throws(DeserializationError) -> DeserializedValue { throw .unsupportedType("Double") }
}


/// A type that will visit a string value from a deserializer to produce a deserialized value.
///
/// Deserializers call the most specific method that matches how they hold the string:
///
/// | The string is...                                                                   | The deserializer calls                      |
/// |------------------------------------------------------------------------------------|----------------------------------------|
/// | valid UTF-8 contiguous in the deserialization input, e.g. a JSON string with no escapes   | `visitBorrowedUTF8Bytes(_:)`           |
/// | made of several pieces, e.g. a JSON string with escapes, or a CBOR chunked string  | `visitUTF8Bytes(_: inout iterator)`    |
/// | a `String` the deserializer already had, e.g. a deserializer over an in-memory tree          | `visitString(_:)`                      |
/// | valid UTF-8 in memory the deserializer owns and may reuse                               | `visitUTF8Bytes(_: UTF8Span)`          |
///
/// Deserializers only use the pieces form when the string is not contiguous in the input, so strings without escapes
/// never pay for it. Only `visitUTF8Bytes(_: UTF8Span)` must be implemented. The other methods have default
/// implementations that end up calling it, so a visitor can opt in to avoiding copies where it matters.
public protocol DeserializationStringVisitor: BaseDeserializationVisitor & ~Copyable & ~Escapable {
    /// Produces a `DeserializedValue` from a `UTF8Span` that is only guaranteed to be valid for the duration
    /// of this call, for example because the deserializer owns it transiently.
    /// The result must not borrow from `buffer`; copy what you need.
    ///
    /// This function must be implemented by conformers.
    @_lifetime(immortal)
    func visitUTF8Bytes(_ buffer: UTF8Span) throws(DeserializationError) -> DeserializedValue

    /// Produces a `DeserializedValue` from a `UTF8Span` that is contiguous in the deserialization input and therefore
    /// remains valid for as long as the input does, not just for this call.
    ///
    /// A visitor whose `DeserializedValue` is non-escapable can return a value that borrows from `span`, avoiding
    /// any copy; the result then cannot outlive the deserialization input.
    /// The default implementation calls `visitUTF8Bytes(_:)`, whose result cannot borrow from its argument.
    @_lifetime(copy span)
    func visitBorrowedUTF8Bytes(_ span: UTF8Span) throws(DeserializationError) -> DeserializedValue

    /// Produces a `DeserializedValue` from a string that the deserializer can supply in pieces, for example the runs of
    /// text between the escape sequences of a JSON string, and the deserialized escapes.
    ///
    /// Every piece is a complete `UTF8Span`, so no piece splits a Unicode scalar. Pieces may split extended
    /// grapheme clusters, so do not assume that a piece ends at a character boundary. Concatenating the pieces
    /// in order gives the string. Where one piece ends and the next begins is up to the deserializer, so only the
    /// concatenation is meaningful.
    ///
    /// Implement this function to avoid building the whole string, for example to compare it or hash it. The
    /// default implementation gathers the pieces into one buffer, reserving `byteCountHint` if available, and
    /// calls `visitUTF8Bytes(_:UTF8Span)`.
    @_lifetime(iterator: copy iterator)
    @_lifetime(immortal)
    func visitUTF8Bytes(_ iterator: inout some (DeserializationUTF8Iterator & ~Copyable & ~Escapable)) throws(DeserializationError) -> DeserializedValue

    /// Produces a `DeserializedValue` from a string that the deserializer already had as a `String`.
    /// The default implementation calls `visitUTF8Bytes(_:)`.
    @_lifetime(immortal)
    func visitString(_ string: String) throws(DeserializationError) -> DeserializedValue
}

public extension DeserializationStringVisitor where Self: ~Copyable & ~Escapable {
    @_lifetime(copy span)
    func visitBorrowedUTF8Bytes(_ span: UTF8Span) throws(DeserializationError) -> DeserializedValue {
        try visitUTF8Bytes(span)
    }

    @_lifetime(immortal)
    func visitString(_ string: String) throws(DeserializationError) -> DeserializedValue {
        // TODO: watchOS/32-bit.
        return try visitUTF8Bytes(string.utf8Span)
    }

    @_lifetime(iterator: copy iterator)
    @_lifetime(immortal)
    func visitUTF8Bytes(_ iterator: inout some (DeserializationUTF8Iterator & ~Copyable & ~Escapable)) throws(DeserializationError) -> DeserializedValue {
        // Most strings are short, so gather them on the stack, and only use the heap when they do not fit.
        var stack = InlineArray<256, UInt8>(repeating: 0)
        var count = 0
        var heap = UniqueArray<UInt8>() // empty: no allocation until it is used
        var onHeap = false
        if let hint = iterator.byteCountHint, hint > 256 {
            heap.reserveCapacity(hint)
            onHeap = true
        }
        while let piece = try iterator.nextChunk() {
            let length = piece.span.count
            if !onHeap && count + length <= 256 {
                var all = stack.mutableSpan
                let start = count
                piece.span.withUnsafeBufferPointer { source in
                    all.withUnsafeMutableBufferPointer { destination in
                        (destination.baseAddress! + start).update(from: source.baseAddress!, count: length)
                    }
                }
                count += length
            } else {
                if !onHeap {
                    heap.reserveCapacity(Swift.max(512, (count + length) * 2))
                    heap.append(copying: stack.span.extracting(first: count))
                    onHeap = true
                }
                heap.append(copying: piece.span)
            }
        }
        // Every piece is a `UTF8Span`, which cannot hold a partial scalar, and the concatenation of valid UTF-8
        // is valid UTF-8, so the result needs no validation.
        return if onHeap {
            try visitUTF8Bytes(UTF8Span(unchecked: heap.span, isKnownASCII: false))
        } else {
            try visitUTF8Bytes(UTF8Span(unchecked: stack.span.extracting(first: count), isKnownASCII: false))
        }
    }
}

/// A type that will visit a collection of serialized bytes from a deserializer to produce a deserialized value.
///
/// Deserializers call the most specific method that matches how they hold the bytes:
///
/// | The bytes are...                                                  | The deserializer calls                |
/// |-------------------------------------------------------------------|----------------------------------|
/// | contiguous in the deserialization input, e.g. a binary plist data object | `visitBorrowedBytes(_:)`         |
/// | produced in pieces, e.g. Base64 text or an array of integers      | `visitBytes(_: inout iterator)`  |
/// | contiguous in memory the deserializer owns and may reuse               | `visitBytes(_: RawSpan)`         |
///
/// Only `visitBytes(_: RawSpan)` must be implemented. The other methods have default implementations
/// that end up calling it, so a visitor can opt in to avoiding copies where it matters.
public protocol DeserializationBytesVisitor: BaseDeserializationVisitor & ~Copyable & ~Escapable {
    /// Produces a `DeserializedValue` from bytes that are contiguous in memory but only guaranteed to be
    /// valid for the duration of this call, for example because the deserializer owns them transiently.
    /// The result must not borrow from `span`; copy what you need.
    ///
    /// This function must be implemented by conformers.
    @_lifetime(immortal)
    func visitBytes(_ span: RawSpan) throws(DeserializationError) -> DeserializedValue

    /// Produces a `DeserializedValue` from bytes that are contiguous in the deserialization input and therefore remain
    /// valid for as long as the input does, not just for this call.
    ///
    /// Deserializers of formats that store bytes inline, such as binary property lists, call this function.
    /// A visitor whose `DeserializedValue` is non-escapable can return a value that borrows from `span`,
    /// for example the `RawSpan` itself, avoiding any copy; the result then cannot outlive the deserialization input.
    /// The default implementation calls `visitBytes(_:RawSpan)`, whose result cannot borrow from its argument.
    @_lifetime(copy span)
    func visitBorrowedBytes(_ span: RawSpan) throws(DeserializationError) -> DeserializedValue

    /// Produces a `DeserializedValue` from bytes that the deserializer can supply in chunks, for example when
    /// deserialization Base64 text or an array of integers from a text format.
    ///
    /// Implement this function to avoid materializing all of the bytes at once. The default
    /// implementation gathers the chunks into a single buffer, reserving `byteCountHint` if available, and calls
    /// `visitBytes(_:RawSpan)`.
    @_lifetime(iterator: copy iterator)
    @_lifetime(immortal)
    func visitBytes(_ iterator: inout some (DeserializationBytesIterator & ~Copyable & ~Escapable)) throws(DeserializationError) -> DeserializedValue
}

public extension DeserializationBytesVisitor where Self: ~Copyable & ~Escapable {
    @_lifetime(copy span)
    func visitBorrowedBytes(_ span: RawSpan) throws(DeserializationError) -> DeserializedValue {
        try visitBytes(span)
    }

    @_lifetime(iterator: copy iterator)
    @_lifetime(immortal)
    func visitBytes(_ iterator: inout some (DeserializationBytesIterator & ~Copyable & ~Escapable)) throws(DeserializationError) -> DeserializedValue {
        var bytes = UniqueArray<UInt8>(minimumCapacity: iterator.byteCountHint ?? 0)
        while let chunk = try iterator.nextChunk() {
            chunk.withUnsafeBytes { buffer -> Void in
                bytes.append(copying: Span(_unsafeElements: buffer.bindMemory(to: UInt8.self)))
            }
        }
        return try visitBytes(bytes.span.bytes)
    }
}


/// A non-escapable source of byte chunks originating from a deserializer.
public protocol DeserializationBytesIterator: ~Copyable & ~Escapable {
    /// The total number of bytes this iterator will produce, or an upper bound, if known.
    var byteCountHint: Int? { get }

    /// Advances to the next chunk of bytes and returns it, or nil if no bytes remain.
    ///
    /// The returned bytes are valid until the next call to this function.
    /// - throws: An error if deserialization the next chunk fails.
    @_lifetime(&self)
    mutating func nextChunk() throws(DeserializationError) -> RawSpan?
}

public extension DeserializationBytesIterator where Self: ~Copyable & ~Escapable {
    package var byteCountHint: Int? { nil }
}

/// A non-escapable source of the pieces of a string originating from a deserializer.
public protocol DeserializationUTF8Iterator: ~Copyable & ~Escapable {
    /// The total number of UTF-8 bytes this iterator will produce, or an upper bound, if known.
    var byteCountHint: Int? { get }

    /// Advances to the next piece of the string and returns it, or nil if no pieces remain.
    ///
    /// The returned `UTF8Span` is a complete piece, so it never splits a Unicode scalar, and it is valid until
    /// the next call to this function.
    /// - throws: An error if deserialization the next piece fails.
    @_lifetime(&self)
    mutating func nextChunk() throws(DeserializationError) -> UTF8Span?
}

public extension DeserializationUTF8Iterator where Self: ~Copyable & ~Escapable {
    package var byteCountHint: Int? { nil }
}

public protocol DeserializationFieldUTF8SpanComparator: ~Escapable {
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(copy span)
    init(_ span: UTF8Span)
    
    @_alwaysEmitIntoClient
    @inline(__always)
    func matchesSpan(_ span: UTF8Span) -> Bool
    
    @_alwaysEmitIntoClient
    @inline(__always)
    static func ~= (lhs: StaticString, rhs: Self) -> Bool
}

public extension DeserializationFieldUTF8SpanComparator where Self: ~Escapable {
    @_alwaysEmitIntoClient
    @inline(__always)
    static func ~= (lhs: StaticString, rhs: Self) -> Bool {
        if lhs.hasPointerRepresentation {
            let utf8Span = UTF8Span(unchecked: .init(_unsafeStart: lhs.utf8Start, count: lhs.utf8CodeUnitCount), isKnownASCII: lhs.isASCII)
            return rhs.matchesSpan(utf8Span)
        } else {
#if $Embedded
            fatalError("non-pointer representation not supported in embedded Swift")
#else
            // TODO: More efficient without allocations.
            return rhs.matchesSpan(String(lhs.unicodeScalar).utf8Span)
#endif
        }
    }
}
 
// TODO: This comparator needs testing.

@frozen
public struct DeserializationFieldUTF8SpanCanonicalEquivalenceComparator: DeserializationFieldUTF8SpanComparator, ~Escapable {
    public let span: UTF8Span
    
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(copy span)
    public init(_ span: UTF8Span) {
        self.span = span
    }
    
    @_alwaysEmitIntoClient
    @inline(__always)
    public func matchesSpan(_ span: UTF8Span) -> Bool {
        self.span.isCanonicallyEquivalent(to: span)
    }
}

@frozen
public struct DeserializationFieldUTF8SpanRawByteEquivalenceComparator: DeserializationFieldUTF8SpanComparator, ~Escapable {
//    public let span: UTF8Span
    public let buffer: UnsafeBufferPointer<UInt8>
    
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(copy span)
    public init(_ span: UTF8Span) {
//        self.span = span
        // TODO: This is **AWFUL** but the UTF8Span version isn't getting optimized into the memcmp, which is necessary for the optimized length-bucketed binary search `switch` implementation we want.
        self.buffer = span.span.withUnsafeBufferPointer {
            $0
        }
    }
    
    @_alwaysEmitIntoClient
    @inline(__always)
    public func matchesSpan(_ span: UTF8Span) -> Bool {
        guard self.buffer.count == span.count else { return false }
        guard !self.buffer.isEmpty else { return false }
        
        return span.span.withUnsafeBufferPointer { buf2 in
            Platform.bytesCompare(self.buffer.baseAddress!, buf2.baseAddress!, self.buffer.count) == 0
        }
    }
    
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func ~= (lhs: StaticString, rhs: Self) -> Bool {
        guard lhs.utf8CodeUnitCount == rhs.buffer.count else {
            return false
        }

        return Platform.bytesCompare(lhs.utf8Start, rhs.buffer.baseAddress!, lhs.utf8CodeUnitCount) == 0

    }
}

public protocol DeserializationField: ~Escapable {
    associatedtype UTF8SpanComparator: DeserializationFieldUTF8SpanComparator & ~Escapable = DeserializationFieldUTF8SpanCanonicalEquivalenceComparator
    
    // TODO: Reconsider these callouts. Should there be a `RawSpan/Span<UInt8>` callout when we want to opt in the literal byte comparison (e.g. DeserializationFieldUTF8SpanRawByteEquivalenceComparator) to skip the effort of validating the input's UTF-8? If it matches another valid UTF8Span and the client doesn't care about canonical equivalance, then this is redundant work.
    
    /// Converts the given `String` into the corresponding `Field`. If the value is
    /// unexpected, this can return `.unknown` or throw an error, depending on the
    /// desired deserialization semantics.
    ///
    /// The default implementation calls `field(for key: UTF8Span)` with `key`'s
    /// `UTF8Span` and returns the result.
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(immortal)
    static func field(for key: String) throws(DeserializationError) -> Self
    
    /// Converts the given `UTF8Span` into the corresponding `Field`. If the value is
    /// unexpected, this can return `.unknown` or throw an error, depending on the
    /// desired deserialization semantics.
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(immortal)
    static func field(for key: UTF8Span) throws(DeserializationError) -> Self

    @_alwaysEmitIntoClient
    @inline(__always)
    func matches(_ key: UTF8Span) -> Bool
    
    @_alwaysEmitIntoClient
    @inline(__always)
    // TODO: This doesn't work in the unfortunate case where a StaticString is not a pointer representation.
//    var utf8Span: UTF8Span { @_lifetime(borrow self) get }
    func withUTF8Span<T: ~Copyable, E>(_ closure: (UTF8Span) throws(E) -> T) throws(E) -> T
}

public extension DeserializationField where Self: ~Escapable {
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(immortal)
    static func field(for key: String) throws(DeserializationError) -> Self {
        try self.field(for: key.utf8Span)
    }
    
    @_alwaysEmitIntoClient
    func matches(_ key: UTF8Span) -> Bool {
        return self.withUTF8Span { thisSpan in
            let comparator = UTF8SpanComparator(thisSpan)
            return comparator.matchesSpan(key)
        }
    }
    
    @_alwaysEmitIntoClient
    @inline(__always)
    func matches(_ key: String) -> Bool {
        return matches(key.utf8Span)
    }
    
    @_alwaysEmitIntoClient
    @inline(__always)
    var exactUTF8BCodeUnitCount: Int? { nil }
}

public protocol StaticStringDeserializationField: DeserializationField & ~Escapable {
    @inline(__always)
    var staticString: StaticString { get }
}

public extension DeserializationField where Self: ~Escapable, Self: StaticStringDeserializationField {
    @_alwaysEmitIntoClient
    @inline(__always)
    func matches(_ key: UTF8Span) -> Bool {
        let comparator = UTF8SpanComparator(key)
        return self.staticString ~= comparator
    }
    
    @_alwaysEmitIntoClient
    @inline(__always)
    func withUTF8Span<T: ~Copyable, E>(_ closure: (UTF8Span) throws(E) -> T) throws(E) -> T {
        try self.staticString.withUTF8SpanForSerializable(closure)
    }
}

public extension SerializationField where Self: ~Escapable, Self: StaticStringSerializationField {
    @_alwaysEmitIntoClient
    @inline(__always)
    func withUTF8Span<T: ~Copyable, E>(_ closure: (UTF8Span) throws(E) -> T) throws(E) -> T {
        try self.staticString.withUTF8SpanForSerializable(closure)
    }
}

public protocol RawByteEquivalenceDeserializationField: DeserializationField & ~Escapable where UTF8SpanComparator == DeserializationFieldUTF8SpanRawByteEquivalenceComparator {
}

public extension RawByteEquivalenceDeserializationField where Self: ~Escapable & StaticStringDeserializationField {
    var exactUTF8BCodeUnitCount: Int? { self.staticString.utf8CodeUnitCount }
}

public protocol SerializationField: ~Escapable {
    
    @_alwaysEmitIntoClient
    @inline(__always)
    // TODO: This doesn't work in the unfortunate case where a StaticString is not a pointer representation.
//    var utf8Span: UTF8Span { @_lifetime(borrow self) get }
    func withUTF8Span<T: ~Copyable, E>(_ closure: (UTF8Span) throws(E) -> T) throws(E) -> T

}

public protocol StaticStringSerializationField: SerializationField, ~Escapable {
    @inline(__always)
    var staticString: StaticString { get }
}

public extension StaticStringSerializationField where Self: StaticStringDeserializationField, Self: ~Escapable {
    @_alwaysEmitIntoClient
    @inline(__always)
//    var utf8Span: UTF8Span { @_lifetime(borrow self) get }
    func withUTF8Span<T: ~Copyable, E>(_ closure: (UTF8Span) throws(E) -> T) throws(E) -> T {
        try self.staticString.withUTF8SpanForSerializable(closure)
    }
}


extension StaticString {
    @_alwaysEmitIntoClient
    @inline(__always)
    package func withUTF8SpanForSerializable<T: ~Copyable, E>(_ closure: (UTF8Span) throws(E) -> T) throws(E) -> T {
        if self.hasPointerRepresentation {
            let utf8Span = UTF8Span(unchecked: .init(_unsafeStart: self.utf8Start, count: self.utf8CodeUnitCount), isKnownASCII: isASCII)
            return try closure(utf8Span)
        } else {
#if $Embedded
            fatalError("non-pointer representation not supported in embedded Swift")
#else
            // TODO: More efficient without allocations.
            return try closure(String(self.unicodeScalar).utf8Span)
#endif
        }
    }
}

public protocol SerializationStringKeyRepresentable: ~Copyable {
    associatedtype KeyDeserializationVisitor: DeserializationStringVisitor & ~Copyable where KeyDeserializationVisitor.DeserializedValue == Self
    static var serializationStringKeyVisitor: KeyDeserializationVisitor { get }
    
    func withSerializationStringUTF8Span<R, E>(_ body: (UTF8Span) throws(E) -> R) throws(E) -> R
}

extension String: SerializationStringKeyRepresentable {
    public static var serializationStringKeyVisitor: String.Visitor {
        String.Visitor()
    }
    
    public func withSerializationStringUTF8Span<R, E>(_ body: (UTF8Span) throws(E) -> R) throws(E) -> R {
        try body(self.utf8Span)
    }
}

extension Int: SerializationStringKeyRepresentable {
    public struct KeyDeserializationVisitor: DeserializationStringVisitor {
        public typealias DeserializedValue = Int
        
        public init() {}
        
        public func visitUTF8Bytes(_ buffer: UTF8Span) throws(DeserializationError) -> Int {
            // Try to parse directly from UTF8 bytes for efficiency
            let bytes = buffer.span
            guard bytes.count > 0 else {
                throw .dataCorrupted(message: "Empty string cannot be converted to Int key")
            }
            
            var result = 0
            var isNegative = false
            var startIndex = 0
            
            // Check for negative sign
            if bytes[startIndex] == UInt8(ascii: "-") {
                isNegative = true
                startIndex &+= 1
                guard startIndex < bytes.count else {
                    throw .dataCorrupted(message: "String '-' cannot be converted to Int key")
                }
            } else if bytes[startIndex] == UInt8(ascii: "+") {
                startIndex &+= 1
                guard startIndex < bytes.count else {
                    throw .dataCorrupted(message: "String '+' cannot be converted to Int key")
                }
            }
            
            // Parse digits
            for i in startIndex..<bytes.count {
                let byte = bytes[i]
                guard byte >= UInt8(ascii: "0") && byte <= UInt8(ascii: "9") else {
                    throw .dataCorrupted(message: "String with non-digit character cannot be converted to Int key")
                }
                
                let digit = Int(byte - UInt8(ascii: "0"))
                let (newResult, overflow) = result.multipliedReportingOverflow(by: 10)
                guard !overflow else {
                    throw .dataCorrupted(message: "Integer overflow when converting string to Int key")
                }
                
                // Accumulate in the direction of the sign so that `Int.min`, whose magnitude exceeds `Int.max`, does not overflow.
                let (finalResult, addOverflow) = isNegative
                    ? newResult.subtractingReportingOverflow(digit)
                    : newResult.addingReportingOverflow(digit)
                guard !addOverflow else {
                    throw .dataCorrupted(message: "Integer overflow when converting string to Int key")
                }
                
                result = finalResult
            }
            
            return result
        }
        
        public func visitString(_ string: String) throws(DeserializationError) -> Int {
            // Fallback to standard parsing for String case
            guard let intValue = Int(string) else {
                throw .dataCorrupted(message: "String '\(string)' cannot be converted to Int key")
            }
            return intValue
        }
    }
    
    public static var serializationStringKeyVisitor: KeyDeserializationVisitor {
        KeyDeserializationVisitor()
    }
    
    public func withSerializationStringUTF8Span<R, E>(_ body: (UTF8Span) throws(E) -> R) throws(E) -> R {
        try self.withDecimalDescriptionUTF8Span(body)
    }
}

extension String {
    public struct Visitor: DeserializationStringVisitor {
        public typealias DeserializedValue = String
        
        public func visitString(_ string: String) throws(DeserializationError) -> DeserializedValue {
            return string
        }
        
        public func visitUTF8Bytes(_ buffer: UTF8Span) throws(DeserializationError) -> String {
            String(copying: buffer)
        }
    }
}

extension Bool {
    @frozen
    @usableFromInline
    struct Visitor: DeserializationBoolVisitor {
        @usableFromInline
        typealias DeserializedValue = Bool
        
        @_alwaysEmitIntoClient
        @inline(__always)
        func visit(_ bool: Bool) throws(DeserializationError) -> Bool { bool }
        
        @_alwaysEmitIntoClient
        @inline(__always)
        init(){}
    }
}

struct IntegerVisitor<DeserializedValue: FixedWidthInteger>: DeserializationNumberVisitor {
    @inline(__always) func visit(_ integer: DeserializedValue) throws(DeserializationError) -> DeserializedValue { integer }
    @inline(__always) func visit(_ integer: Int64) throws(DeserializationError) -> DeserializedValue {
        guard let exact = DeserializedValue(exactly: integer) else {
            fatalError("TODO: Error")
        }
        return exact
    }
    @inline(__always) func visit(_ integer: Int128) throws(DeserializationError) -> DeserializedValue {
        guard let exact = DeserializedValue(exactly: integer) else {
            fatalError("TODO: Error")
        }
        return exact
    }
    @inline(__always) func visit(_ integer: UInt64) throws(DeserializationError) -> DeserializedValue {
        guard let exact = DeserializedValue(exactly: integer) else {
            fatalError("TODO: Error")
        }
        return exact
    }
    @inline(__always) func visit(_ integer: UInt128) throws(DeserializationError) -> DeserializedValue {
        guard let exact = DeserializedValue(exactly: integer) else {
            fatalError("TODO: Error")
        }
        return exact
    }
    @inline(__always) func visit(_ float: Float) throws(DeserializationError) -> DeserializedValue {
        guard let exact = DeserializedValue(exactly: float) else {
            fatalError("TODO: Error")
        }
        return exact
    }
    @inline(__always) func visit(_ double: Double) throws(DeserializationError) -> DeserializedValue {
        guard let exact = DeserializedValue(exactly: double) else {
            fatalError("TODO: Error")
        }
        return exact
    }
}

struct FloatingPointVisitor<DeserializedValue: BinaryFloatingPoint>: DeserializationNumberVisitor {
    @inline(__always) func visit(_ fp: DeserializedValue) throws(DeserializationError) -> DeserializedValue { fp }
    @inline(__always) func visit(_ integer: Int64) throws(DeserializationError) -> DeserializedValue {
        guard let exact = DeserializedValue(exactly: integer) else {
            fatalError("TODO: Error")
        }
        return exact
    }
    @inline(__always) func visit(_ integer: Int128) throws(DeserializationError) -> DeserializedValue {
        guard let exact = DeserializedValue(exactly: integer) else {
            fatalError("TODO: Error")
        }
        return exact
    }
    @inline(__always) func visit(_ integer: UInt64) throws(DeserializationError) -> DeserializedValue {
        guard let exact = DeserializedValue(exactly: integer) else {
            fatalError("TODO: Error")
        }
        return exact
    }
    @inline(__always) func visit(_ integer: UInt128) throws(DeserializationError) -> DeserializedValue {
        guard let exact = DeserializedValue(exactly: integer) else {
            fatalError("TODO: Error")
        }
        return exact
    }
    @inline(__always) func visit(_ float: Float) throws(DeserializationError) -> DeserializedValue {
        if float.isNaN { return .nan }
        
        guard let exact = DeserializedValue(exactly: float) else {
            fatalError("TODO: Error")
        }
        return exact
    }
    @inline(__always) func visit(_ double: Double) throws(DeserializationError) -> DeserializedValue {
        if double.isNaN { return .nan }
        
        guard let exact = DeserializedValue(exactly: double) else {
            fatalError("TODO: Error")
        }
        return exact
    }
}

extension BinaryInteger {
    
    // Copied from EmbeddedSwift's version of `.description` and simplified down for Base 10 only.
    // TODO: "public" only as a proxy for a similar API the stdlib hopefully exposes. This needs to be used by Twitter's IntString for full coverage.
    @inlinable
    @inline(never)
    public func withDecimalDescriptionSpan<T, E>(_ closure: (Span<UInt8>) throws(E) -> T) throws(E) -> T {
        if self == (0 as Self) {
            let array: InlineArray<1, UInt8> = [UInt8(("0" as Unicode.Scalar).value)]
            return try closure(array.span)
        }
        
        return try withUnsafeTemporaryAllocation(of: UInt8.self, capacity: 40) { buffer throws(E) in
            func _ascii(_ digit: UInt8) -> UTF8.CodeUnit {
                UInt8(("0" as Unicode.Scalar).value) + digit
            }
            let isNegative = Self.isSigned && self < (0 as Self)
            var value = magnitude
            
            var index = buffer.count&-1
            while value != 0 {
                let (quotient, remainder) = value.quotientAndRemainder(dividingBy: 10)
                buffer[index] = _ascii(UInt8(truncatingIfNeeded: remainder))
                index -= 1
                value = quotient
            }
            if isNegative {
                buffer[index] = UInt8(("-" as Unicode.Scalar).value)
                index -= 1
            }
            let length = buffer.count &- (index &+ 1)
            
            return try closure(buffer.span.extracting(last: length))
        }

    }
    
    public func withDecimalDescriptionUTF8Span<T, E>(_ closure: (UTF8Span) throws(E) -> T) throws(E) -> T {
        try withDecimalDescriptionSpan { (rawSpan) throws(E) -> T in
            try closure(UTF8Span(unchecked: rawSpan, isKnownASCII: true))
        }
    }
    
}

// TODO: Adopt UniqueArray publicly.
public struct StructurePath: Sendable {
    public var components: [Component]
    
    public init(_ components: [Component]) {
        self.components = components
    }
}

extension StructurePath: CustomStringConvertible, CustomDebugStringConvertible {
    public var description: String {
        components.reduce(into: "") {
            $0.append($1.pathDescription(asFirst: $0.isEmpty))
        }
    }
    
    public var debugDescription: String {
        description
    }
}

extension StructurePath {
    public enum Component: Sendable {
        case stringKey(String)
        case integerKey(Int)
        case index(Int)
    }
}

extension StructurePath {
    public func appending(_ key: String) -> StructurePath {
        .init(self.components + [.stringKey(key)])
    }
    public func appending(index: Int) -> StructurePath {
        .init(self.components + [.index(index)])
    }
    @usableFromInline
    package mutating func replaceLast(with key: String) {
        self.components = self.components.dropLast() + [.stringKey(key)]
    }
    @usableFromInline
    package mutating func replaceLast(withIndex idx: Int) {
        self.components = self.components.dropLast() + [.index(idx)]
    }
    @usableFromInline
    package mutating func incrementLast() {
        guard case let .index(idx) = components.last else {
            fatalError("Wrong serialization path component type")
        }
        self.components = self.components.dropLast() + [.index(idx + 1)]
    }
}

extension StructurePath.Component: CustomStringConvertible, CustomDebugStringConvertible {
    public var description: String {
        switch self {
        case .stringKey(let string): string
        case .integerKey(let integer): integer.description
        case .index(let integer): "Index \(integer)"
        }
    }
    
    public var debugDescription: String {
        description
    }
}

extension StructurePath.Component {
    internal func pathDescription(asFirst: Bool) -> String {
        switch self {
        case .stringKey(let string): (asFirst ? "" : ".") + string
        case .integerKey(let integer): (asFirst ? "" : ".") + integer.description
        case .index(let index): "[\(index)]"
        }
    }
}
#if !hasFeature(Embedded)
extension StructurePath {
    /// Converts the serialization path components to an array of `CodingKey` values
    /// for use with traditional `Decoder` APIs.
    public func toCodingKeys() -> [any CodingKey] {
        components.map { component in
            switch component {
            case .stringKey(let string):
                return _StringCodingKey(stringValue: string)
            case .integerKey(let integer):
                return _IntCodingKey(intValue: integer)
            case .index(let index):
                return _IntCodingKey(intValue: index)
            }
        }
    }
}

/// A simple `CodingKey` implementation for string keys.
private struct _StringCodingKey: CodingKey {
    let stringValue: String
    var intValue: Int? { nil }
    
    init(stringValue: String) {
        self.stringValue = stringValue
    }
    
    init?(intValue: Int) {
        return nil
    }
}

/// A simple `CodingKey` implementation for integer keys/indices.
private struct _IntCodingKey: CodingKey {
    let _intValue: Int
    var stringValue: String { "\(_intValue)" }
    var intValue: Int? { _intValue }
    
    init(intValue: Int) {
        self._intValue = intValue
    }
    
    init?(stringValue: String) {
        guard let intValue = Int(stringValue) else {
            return nil
        }
        self._intValue = intValue
    }
}
#endif

/// Deserializes Base64 text that is contiguous in memory into chunks of bytes.
///
/// Each chunk is a whole number of four-character groups, so no state carries from one chunk
/// to the next. The deserialization itself is `Base64._deserialize`, which only vectorizes large inputs, hence the
/// large chunks: 1024 four-character groups deserialize to 3072 bytes.
package struct Base64ChunkIterator: DeserializationBytesIterator, ~Copyable, ~Escapable {
    private static var charactersPerChunk: Int { 4096 }

    private let text: Span<UInt8>
    private var offset = 0
    private var scratch = InlineArray<3072, UInt8>(repeating: 0)
    package let byteCountHint: Int?

    @_lifetime(copy text)
    package init(text: Span<UInt8>) {
        self.text = text
        self.byteCountHint = Base64.deserializedLength(of: text)
    }

    /// Gives the decoded bytes to `visitor`: all at once, with `visitBytes(_: RawSpan)`, when the text is short enough to
    /// decode in one piece, and otherwise in chunks, with `visitBytes(_: inout iterator)`.
    @_lifetime(self: copy self)
    @_lifetime(immortal)
    package mutating func accept<V: DeserializationBytesVisitor & ~Copyable & ~Escapable>(_ visitor: borrowing V) throws(DeserializationError) -> V.DeserializedValue {
        guard text.count <= Self.charactersPerChunk else {
            return try visitor.visitBytes(&self)
        }
        if let decoded = try nextChunk() {
            return try visitor.visitBytes(decoded)
        }
        return try visitor.visitBytes(RawSpan())
    }

    @_lifetime(&self)
    package mutating func nextChunk() throws(DeserializationError) -> RawSpan? {
        guard byteCountHint != nil else { throw Base64.DecodingError.invalidLength.serializationError }
        guard offset < text.count else { return nil }
        let end = min(offset &+ Self.charactersPerChunk, text.count)
        // Padding is only valid at the very end of the text.
        if end < text.count, text[end &- 1] == Base64.serializePaddingCharacter {
            throw Base64.DecodingError.unexpectedPaddingCharacter.serializationError
        }
        var count = 0
        do throws(Base64.DecodingError) {
            var output = scratch.mutableSpan
            count = try Base64._deserialize(from: text.extracting(offset..<end), into: &output)
        } catch {
            throw error.serializationError
        }
        offset = end
        return scratch.span.bytes.extracting(first: count)
    }
}

extension Base64.DecodingError {
    var serializationError: DeserializationError {
        switch self {
        case .invalidLength:
            .dataCorrupted(message: "Invalid Base64 data: the length is not a multiple of four")
        case .invalidCharacter(let byte):
            .dataCorrupted(message: "Invalid Base64 data: unexpected byte \(byte)")
        case .unexpectedPaddingCharacter:
            .dataCorrupted(message: "Invalid Base64 data: unexpected padding")
        }
    }
}
