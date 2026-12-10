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

#if canImport(FoundationEssentials)
import FoundationEssentials
#elseif FOUNDATION_FRAMEWORK
import Foundation
#endif
import Serialization

// NOTE: Copied from swift-foundation's FoundationEssentials/Serialization. These Foundation conformances for
// Serialization will live in swift-foundation once the dependency is reversed; until then the tests carry their own copy.

// NOTE: This is a provisional proof-of-concept. It will be up to Foundation how exactly they want to expose .format() and FormatStyles in @SerializeBy() macros.

/// A type that converts a value into a representation in another type using a
/// locale-independent format.
///
/// `SerializationFormatStyle` is the serialization counterpart of Foundation's `FormatStyle`.
/// While `FormatStyle` is designed for human-facing presentation and adapts its
/// output to the user's locale (e.g. grouping separators, decimal points,
/// measurement units), `SerializationFormatStyle` produces output that is
/// deterministic and locale-independent. This makes it suitable for data
/// interchange, serialization, and wire formats where both serializer and deserializer
/// must agree on a single, stable representation regardless of locale.
///
/// ### Using with serialization strategies
///
/// `SerializationFormatStyle` is most commonly used through
/// ``StringFormattedSerializationStrategy``, which wraps a
/// ``SerializationParseableFormatStyle`` to serialize a value as a formatted string and
/// deserialize it back using the style's ``SerializationParseableFormatStyle/parseStrategy``.
/// The `.dateFormat(_:)` strategy and `SerializationStrategySyntax` shorthand makes this concise:
///
/// ```swift
/// @SerializeBy(.dateFormat(.iso8601))
/// var createdAt: Date
/// ```
public protocol SerializationFormatStyle {
    /// The type of value this format style accepts as input.
    associatedtype FormatInput

    /// The type of representation this format style produces as output.
    associatedtype FormatOutput
    
    /// Formats a value, using this style.
    ///
    /// Use this method when you want to create a single style instance, and then use it to format
    /// multiple values.
    ///
    /// - Parameter value: The value to format.
    /// - Returns: A representation of `value`, in the ``FormatOutput`` type, formatted according to
    ///   the style's configuration.
    func format(_ value: FormatInput) -> FormatOutput
}

/// A type that parses a formatted representation back into a value, using a
/// locale-independent format.
///
/// `SerializationFormatParseStrategy` is the serialization counterpart of Foundation's
/// `ParseStrategy`. It performs the inverse of ``SerializationFormatStyle/format(_:)``
/// — given a formatted representation (such as a `String`), it produces the
/// original value.
///
/// Like ``SerializationFormatStyle``, this protocol is designed for locale-independent
/// formats used in data interchange. The parse logic must not depend on any
/// ambient locale; the same input must always produce the same output.
///
/// ### Error handling
///
/// Unlike Foundation's `ParseStrategy`, which throws `any Error`,
/// `SerializationFormatParseStrategy` throws ``DeserializationError``. This allows
/// parse failures to integrate directly with the serialization error hierarchy,
/// providing structured diagnostics when a value cannot be deserialized.
///
/// Types that conform to both `ParseStrategy` and `SerializationFormatParseStrategy`
/// receive a default implementation of ``parse(_:)`` that forwards to
/// `ParseStrategy.parse(_:)` and wraps any thrown error in a
/// ``DeserializationError`` value.
///
/// ### Conforming to SerializationFormatParseStrategy
///
/// Implement ``parse(_:)`` to convert `ParseInput` into `ParseOutput`, throwing
/// ``DeserializationError`` if the input is malformed:
///
/// ```swift
/// struct MyParseStrategy: SerializationFormatParseStrategy {
///     func parse(_ value: String) throws(DeserializationError) -> MyValue {
///         guard let result = MyValue(rawString: value) else {
///             throw .dataCorrupted(
///                 message: "Invalid MyValue: \(value)")
///         }
///         return result
///     }
/// }
/// ```
public protocol SerializationFormatParseStrategy : Codable, Hashable {
    /// The type of formatted representation this strategy accepts as input.
    associatedtype ParseInput

    /// The type of value this strategy produces as output.
    associatedtype ParseOutput

    /// Parses a value, using this strategy.
    ///
    /// This method throws an error if the parse strategy can't parse `value`.
    ///
    /// - Parameter value: A value whose type matches the strategy's ``ParseInput`` type.
    /// - Returns: A parsed value of the type declared by ``ParseOutput``.
    func parse(_ value: ParseInput) throws(DeserializationError) -> ParseOutput
}

/// A ``SerializationFormatStyle`` that can also parse its output back into the
/// original value.
///
/// `SerializationParseableFormatStyle` combines formatting and parsing into a single
/// type, enabling round-trip conversion between a value and its serialized
/// representation. It is the serialization counterpart of Foundation's
/// `ParseableFormatStyle`.
///
/// A conforming type must provide a ``parseStrategy`` whose input and output
/// types mirror the format style's output and input types, respectively:
///
/// - `Strategy.ParseInput == FormatOutput` — the parse strategy accepts the
///   formatted representation.
/// - `Strategy.ParseOutput == FormatInput` — the parse strategy produces the
///   original value.
///
/// This constraint ensures that ``SerializationFormatStyle/format(_:)`` and
/// ``SerializationFormatParseStrategy/parse(_:)`` are true inverses.
///
/// ### Usage with StringFormattedSerializationStrategy
///
/// ``StringFormattedSerializationStrategy`` requires its generic parameter to be a
/// `SerializationParseableFormatStyle` whose `FormatOutput` is `String`. This allows
/// it to serialize a value as a formatted string and deserialize it by parsing that
/// string back:
///
/// ```swift
/// // ISO 8601 dates stored as strings in JSON:
/// @SerializeBy(.dateFormat(.iso8601))
/// var timestamp: Date
///
/// // HTTP-date format (RFC 7231):
/// @SerializeBy(.dateFormat(.http))
/// var lastModified: Date
/// ```
public protocol SerializationParseableFormatStyle: SerializationFormatStyle {
    /// The parse strategy type that can convert this style's output back into
    /// its input.
    associatedtype Strategy: SerializationFormatParseStrategy where Strategy.ParseInput == FormatOutput, Strategy.ParseOutput == FormatInput

    /// A ``SerializationFormatParseStrategy`` that can parse this format style's
    /// output back into its input type.
    var parseStrategy: Strategy { get }
}
