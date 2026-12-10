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
import SerializationJSON

// NOTE: Copied from swift-foundation's FoundationEssentials/Serialization. These Foundation conformances for
// Serialization will live in swift-foundation once the dependency is reversed; until then the tests carry their own copy.

// MARK: - StringFormattedSerializationStrategy

/// A `SerializationStrategy` that converts values to and from `String` formats using
/// a `SerializationParseableFormatStyle`.
///
/// Use the convenience static members for common formats:
///
///     @SerializeBy(.dateFormat(.iso8601))
///     let createdAt: Date
///
///     @SerializeBy(.dateFormat(.iso8601(.init(includingFractionalSeconds: true)))
///     let preciseTimestamp: Date
///
///     @SerializeBy(.dateFormat(.iso8601.year().month().day()))
///     let dateOnly: Date
///
// TODO: Can we eventually reimplement deserialization using a visitor? Or serialize to an OutputStream?
public struct StringFormattedSerializationStrategy<F: SerializationParseableFormatStyle>: CommonSerializationStrategy, CommonDeserializationStrategy, JSONSerializationStrategy, JSONDeserializationStrategy where F.FormatOutput == String {
    public typealias Value = F.FormatInput

    private let formatStyle: F

    public init(_ formatStyle: F) {
        self.formatStyle = formatStyle
    }
    
    public func serialize(_ value: borrowing F.FormatInput, to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        let string = formatStyle.format(value)
        try serializer.serialize(string)
    }
    
    public func deserialize(from deserializer: consuming some (CommonDeserializer & ~Copyable & ~Escapable)) throws(DeserializationError) -> F.FormatInput {
        let string = try deserializer.deserialize(String.self)
        do {
            return try formatStyle.parseStrategy.parse(string)
        } catch {
            throw .dataCorrupted(message: "Failed to parse '\(string)' using \(F.self): \(error)")
        }
    }
}

// MARK: Format Style Convenience

extension CommonSerializationStrategy {
    /// Serialize/deserialize a value as a string using a `SerializationParseableFormatStyle`.
    public static func format<F: SerializationParseableFormatStyle, Input>(_ style: F, type: Input.Type) -> StringFormattedSerializationStrategy<F> where Self == StringFormattedSerializationStrategy<F>, F.FormatOutput == String {
        .init(style)
    }
    
    /// Serialize/deserialize a value as a string using a `SerializationParseableFormatStyle`.
    public static func format<F: SerializationParseableFormatStyle>(_ style: F) -> StringFormattedSerializationStrategy<F> where Self == StringFormattedSerializationStrategy<F>, F.FormatOutput == String {
        .init(style)
    }
    
    /// Serialize/deserialize a date value as a string using a `SerializationParseableFormatStyle`.
    public static func dateFormat<F: SerializationParseableFormatStyle>(_ style: F) -> StringFormattedSerializationStrategy<F> where Self == StringFormattedSerializationStrategy<F>, F.FormatOutput == String, F.FormatInput == Date {
        .init(style)
    }
}

extension CommonDeserializationStrategy {
    /// Serialize/deserialize a value as a string using a `SerializationParseableFormatStyle`.
    public static func format<F: SerializationParseableFormatStyle, Input>(_ style: F, type: Input.Type) -> StringFormattedSerializationStrategy<F> where Self == StringFormattedSerializationStrategy<F>, F.FormatOutput == String {
        .init(style)
    }
    
    /// Serialize/deserialize a value as a string using a `SerializationParseableFormatStyle`.
    public static func format<F: SerializationParseableFormatStyle>(_ style: F) -> StringFormattedSerializationStrategy<F> where Self == StringFormattedSerializationStrategy<F>, F.FormatOutput == String {
        .init(style)
    }
    
    /// Serialize/deserialize a date value as a string using a `SerializationParseableFormatStyle`.
    public static func dateFormat<F: SerializationParseableFormatStyle>(_ style: F) -> StringFormattedSerializationStrategy<F> where Self == StringFormattedSerializationStrategy<F>, F.FormatOutput == String, F.FormatInput == Date {
        .init(style)
    }
}

// MARK: JSON Format Style Convenience

extension JSONSerializationStrategy {
    /// Serialize/deserialize a value as a string using a `SerializationParseableFormatStyle`.
    public static func format<F: SerializationParseableFormatStyle, Input>(_ style: F, type: Input.Type) -> StringFormattedSerializationStrategy<F> where Self == StringFormattedSerializationStrategy<F>, F.FormatOutput == String {
        .init(style)
    }
    
    /// Serialize/deserialize a value as a string using a `SerializationParseableFormatStyle`.
    public static func format<F: SerializationParseableFormatStyle>(_ style: F) -> StringFormattedSerializationStrategy<F> where Self == StringFormattedSerializationStrategy<F>, F.FormatOutput == String {
        .init(style)
    }
    
    /// Serialize/deserialize a date value as a string using a `SerializationParseableFormatStyle`.
    public static func dateFormat<F: SerializationParseableFormatStyle>(_ style: F) -> StringFormattedSerializationStrategy<F> where Self == StringFormattedSerializationStrategy<F>, F.FormatOutput == String, F.FormatInput == Date {
        .init(style)
    }
}

extension JSONDeserializationStrategy {
    /// Serialize/deserialize a value as a string using a `SerializationParseableFormatStyle`.
    public static func format<F: SerializationParseableFormatStyle, Input>(_ style: F, type: Input.Type) -> StringFormattedSerializationStrategy<F> where Self == StringFormattedSerializationStrategy<F>, F.FormatOutput == String {
        .init(style)
    }
    
    /// Serialize/deserialize a value as a string using a `SerializationParseableFormatStyle`.
    public static func format<F: SerializationParseableFormatStyle>(_ style: F) -> StringFormattedSerializationStrategy<F> where Self == StringFormattedSerializationStrategy<F>, F.FormatOutput == String {
        .init(style)
    }
    
    /// Serialize/deserialize a date value as a string using a `SerializationParseableFormatStyle`.
    public static func dateFormat<F: SerializationParseableFormatStyle>(_ style: F) -> StringFormattedSerializationStrategy<F> where Self == StringFormattedSerializationStrategy<F>, F.FormatOutput == String, F.FormatInput == Date {
        .init(style)
    }
}

extension SerializationFormatParseStrategy where Self: ParseStrategy {
    public func parse(_ value: ParseInput) throws(DeserializationError) -> ParseOutput {
        do throws(any Error) {
            @_transparent
            func _callParseStrategy<S: ParseStrategy>(_ strategy: S, value: S.ParseInput) throws -> S.ParseOutput {
                try strategy.parse(value)
            }
            return try _callParseStrategy(self, value: value)
        } catch {
            // TODO: Proper error translation
            throw .dataCorrupted(message: String(describing: error))
        }
    }
}

extension Date.ISO8601FormatStyle: SerializationFormatStyle, SerializationFormatParseStrategy, SerializationParseableFormatStyle { }
extension Date.HTTPFormatStyle: SerializationFormatStyle, SerializationFormatParseStrategy, SerializationParseableFormatStyle { }
extension DateComponents.ISO8601FormatStyle: SerializationFormatStyle, SerializationFormatParseStrategy, SerializationParseableFormatStyle { }
extension DateComponents.HTTPFormatStyle: SerializationFormatStyle, SerializationFormatParseStrategy, SerializationParseableFormatStyle { }

extension SerializationParseableFormatStyle where Self == Date.ISO8601FormatStyle {
    /// An ISO 8601 format style for use with ``StringFormattedSerializationStrategy``.
    @_disfavoredOverload
    public static var iso8601: Self { return Date.ISO8601FormatStyle() }
}
extension SerializationFormatStyle where Self == Date.ISO8601FormatStyle {
    /// An ISO 8601 format style for use with ``StringFormattedSerializationStrategy``.
    @_disfavoredOverload
    public static var iso8601: Self { return Date.ISO8601FormatStyle() }
}
extension SerializationFormatParseStrategy where Self == Date.ISO8601FormatStyle {
    /// An ISO 8601 format style for use with ``StringFormattedSerializationStrategy``.
    @_disfavoredOverload
    public static var iso8601: Self { return Date.ISO8601FormatStyle() }
}

extension SerializationParseableFormatStyle where Self == Date.HTTPFormatStyle {
    /// An HTTP date format style for use with ``StringFormattedSerializationStrategy``.
    @_disfavoredOverload
    public static var http: Self { return Date.HTTPFormatStyle() }
}
extension SerializationFormatStyle where Self == Date.HTTPFormatStyle {
    /// An HTTP date format style for use with ``StringFormattedSerializationStrategy``.
    @_disfavoredOverload
    public static var http: Self { return Date.HTTPFormatStyle() }
}
extension SerializationFormatParseStrategy where Self == Date.HTTPFormatStyle {
    /// An HTTP date format style for use with ``StringFormattedSerializationStrategy``.
    @_disfavoredOverload
    public static var http: Self { return Date.HTTPFormatStyle() }
}

extension SerializationParseableFormatStyle where Self == DateComponents.ISO8601FormatStyle {
    /// An ISO 8601 format style for use with ``StringFormattedSerializationStrategy``.
    @_disfavoredOverload
    public static var iso8601: Self { return DateComponents.ISO8601FormatStyle() }
}
extension SerializationFormatStyle where Self == DateComponents.ISO8601FormatStyle {
    /// An ISO 8601 format style for use with ``StringFormattedSerializationStrategy``.
    @_disfavoredOverload
    public static var iso8601: Self { return DateComponents.ISO8601FormatStyle() }
}
extension SerializationFormatParseStrategy where Self == DateComponents.ISO8601FormatStyle {
    /// An ISO 8601 format style for use with ``StringFormattedSerializationStrategy``.
    @_disfavoredOverload
    public static var iso8601: Self { return DateComponents.ISO8601FormatStyle() }
}

extension SerializationParseableFormatStyle where Self == DateComponents.HTTPFormatStyle {
    /// An HTTP date components format style for use with ``StringFormattedSerializationStrategy``.
    @_disfavoredOverload
    public static var http: Self { return DateComponents.HTTPFormatStyle() }
}
extension SerializationFormatStyle where Self == DateComponents.HTTPFormatStyle {
    /// An HTTP date components format style for use with ``StringFormattedSerializationStrategy``.
    @_disfavoredOverload
    public static var http: Self { return DateComponents.HTTPFormatStyle() }
}
extension SerializationFormatParseStrategy where Self == DateComponents.HTTPFormatStyle {
    /// An HTTP date components format style for use with ``StringFormattedSerializationStrategy``.
    @_disfavoredOverload
    public static var http: Self { return DateComponents.HTTPFormatStyle() }
}

// MARK: - StringBase64DataSerializationStrategy

/// A `SerializationStrategy` that serializes `Data` values as base64 strings.
///
/// Use with `@SerializeBy(.base64)`:
///
///     @SerializeBy(.base64)
///     let payload: Data
///
// TODO: Can we eventually reimplement deserialization using a visitor? Or serialize to an OutputStream?
public struct StringBase64DataSerializationStrategy: CommonSerializationStrategy, CommonDeserializationStrategy {
    public typealias Value = Data

    private let encodingOptions: Data.Base64EncodingOptions
    private let decodingOptions: Data.Base64DecodingOptions

    public init(
        encodingOptions: Data.Base64EncodingOptions = [],
        decodingOptions: Data.Base64DecodingOptions = []
    ) {
        self.encodingOptions = encodingOptions
        self.decodingOptions = decodingOptions
    }

    public func serialize(_ value: borrowing Value, to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        let string = value.base64EncodedString(options: encodingOptions)
        try serializer.serialize(string)
    }
    
    public func deserialize(from deserializer: consuming some (CommonDeserializer & ~Copyable & ~Escapable)) throws(DeserializationError) -> Value {
        let string = try deserializer.deserialize(String.self)
        guard let data = Data(base64Encoded: string, options: decodingOptions) else {
            throw .dataCorrupted(message: "Expected base64-serialized string")
        }
        return data
    }
}

extension StringBase64DataSerializationStrategy: JSONSerializationStrategy, JSONDeserializationStrategy {
    // TODO: Implement a JSON-specific version of this that doesn't require instantiating a String.
}

extension CommonSerializationStrategy where Self == StringBase64DataSerializationStrategy {
    public static var base64: Self { .init() }

    public static func base64(
        encodingOptions: Data.Base64EncodingOptions = [],
    ) -> Self {
        .init(encodingOptions: encodingOptions)
    }
}

extension CommonDeserializationStrategy where Self == StringBase64DataSerializationStrategy {
    public static var base64: Self { .init() }

    public static func base64(
        decodingOptions: Data.Base64DecodingOptions = []
    ) -> Self {
        .init(decodingOptions: decodingOptions)
    }
}


// MARK: JSON Base64 Convenience

extension JSONSerializationStrategy where Self == StringBase64DataSerializationStrategy {
    public static var base64: Self { .init() }

    public static func base64(
        encodingOptions: Data.Base64EncodingOptions = []
    ) -> Self {
        .init(encodingOptions: encodingOptions)
    }
}

extension JSONDeserializationStrategy where Self == StringBase64DataSerializationStrategy {
    public static var base64: Self { .init() }

    public static func base64(
        decodingOptions: Data.Base64DecodingOptions = []
    ) -> Self {
        .init(decodingOptions: decodingOptions)
    }
}

// MARK: - SerializationStrategySyntax extensions

extension SerializationStrategySyntax {
    /// Serialize/deserialize a value as a string using a `SerializationParseableFormatStyle`.
    public static func format<F: SerializationParseableFormatStyle, Input>(_ style: F, type: Input.Type) -> SerializationStrategySyntax where F.FormatOutput == String, F.FormatInput == Input {
        .init()
    }
    
    /// Serialize/deserialize a value as a string using a `SerializationParseableFormatStyle`.
    public static func format<F: SerializationParseableFormatStyle>(_ style: F) -> SerializationStrategySyntax where F.FormatOutput == String {
        .init()
    }
    
    /// Serialize/deserialize a date value as a string using a `SerializationParseableFormatStyle`.
    public static func dateFormat<F: SerializationParseableFormatStyle>(_ style: F) -> SerializationStrategySyntax where F.FormatOutput == String, F.FormatInput == Date {
        .init()
    }
    
    /// Serialize/deserialize `Data` as a base64 string.
    public static var base64: SerializationStrategySyntax { .init() }

    /// Serialize/deserialize `Data` as a base64 string with options.
    public static func base64(
        encodingOptions: Data.Base64EncodingOptions = [],
        decodingOptions: Data.Base64DecodingOptions = []
    ) -> SerializationStrategySyntax {
        .init()
    }
}
