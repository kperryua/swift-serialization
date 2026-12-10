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


@usableFromInline
enum JSONError: Swift.Error, Equatable {
    @usableFromInline
    typealias SourceLocation = DeserializationError.SourceLocation
    
    case cannotConvertEntireInputDataToUTF8
    case cannotConvertInputStringDataToUTF8(location: SourceLocation)
    case unexpectedCharacter(context: String? = nil, ascii: UInt8, location: SourceLocation)
    case unexpectedEndOfFile
    case tooManyNestedArraysOrDictionaries(location: SourceLocation? = nil)
    case invalidHexDigitSequence(String, location: SourceLocation)
    case invalidEscapedNullValue(location: SourceLocation)
    case invalidSpecialValue(expected: String, location: SourceLocation)
    case unexpectedEscapedCharacter(ascii: UInt8, location: SourceLocation)
    case unescapedControlCharacterInString(ascii: UInt8, location: SourceLocation)
    case expectedLowSurrogateUTF8SequenceAfterHighSurrogate(location: SourceLocation)
    case couldNotCreateUnicodeScalarFromUInt32(location: SourceLocation, unicodeScalarValue: UInt32)
    case numberWithLeadingZero(location: SourceLocation)
    case numberIsNotRepresentableInSwift(parsed: String)
    case singleFragmentFoundButNotAllowed

    // JSON5

    case unterminatedBlockComment

    @usableFromInline
    var debugDescription : String {
        switch self {
        case .cannotConvertEntireInputDataToUTF8:
            return "Unable to convert data to a string using the detected serialization. The data may be corrupt."
        case let .cannotConvertInputStringDataToUTF8(location):
            return "Unable to convert data to a string around \(location)"
        case let .unexpectedCharacter(context, ascii, location):
            if let context {
                return "Unexpected character '\(String(UnicodeScalar(ascii)))' \(context) around \(location)."
            } else {
                return "Unexpected character '\(String(UnicodeScalar(ascii)))' around \(location)."
            }
        case .unexpectedEndOfFile:
            return "Unexpected end of file"
        case .tooManyNestedArraysOrDictionaries(let location):
            if let location {
                return "Too many nested arrays or dictionaries around \(location)."
            } else {
                return "Too many nested arrays or dictionaries."
            }
        case let .invalidHexDigitSequence(hexSequence, location):
            return "Invalid hex digit in unicode escape sequence '\(hexSequence)' around \(location)."
        case let .invalidEscapedNullValue(location):
            return "Unsupported escaped null around \(location)."
        case let .invalidSpecialValue(expected, location):
            return "Invalid \(expected) value around \(location)."
        case let .unexpectedEscapedCharacter(ascii, location):
            return "Invalid escape sequence '\(String(UnicodeScalar(ascii)))' around \(location)."
        case let .unescapedControlCharacterInString(ascii, location):
            return "Unescaped control character '0x\(String(ascii, radix: 16))' around \(location)."
        case let .expectedLowSurrogateUTF8SequenceAfterHighSurrogate(location):
            return "Missing low code point in surrogate pair around \(location)."
        case let .couldNotCreateUnicodeScalarFromUInt32(location, unicodeScalarValue):
            return "Invalid unicode scalar value '0x\(String(unicodeScalarValue, radix: 16))' around \(location)."
        case let .numberWithLeadingZero(location):
            return "Number with leading zero around \(location)."
        case let .numberIsNotRepresentableInSwift(parsed):
            return "Number \(parsed) is not representable in Swift."
        case .singleFragmentFoundButNotAllowed:
            return "JSON input did not start with array or object as required by options."

        // JSON5

        case .unterminatedBlockComment:
            return "Unterminated block comment"
        }
    }

    @usableFromInline
    var sourceLocation: SourceLocation? {
        switch self {
        case let .cannotConvertInputStringDataToUTF8(location), let .unexpectedCharacter(_, _, location):
            return location
        case let .tooManyNestedArraysOrDictionaries(location):
            return location
        case let .invalidHexDigitSequence(_, location), let .invalidEscapedNullValue(location), let .invalidSpecialValue(_, location):
            return location
        case let .unexpectedEscapedCharacter(_, location), let .unescapedControlCharacterInString(_, location), let .expectedLowSurrogateUTF8SequenceAfterHighSurrogate(location):
            return location
        case let .couldNotCreateUnicodeScalarFromUInt32(location, _), let .numberWithLeadingZero(location):
            return location
        default:
            return nil
        }
    }
}

extension JSONError {
    @usableFromInline
    func at(_ path: StructurePath) -> DeserializationError {
        let (description, location) = Self.extractJSONErrorInfo(from: self)
        
        return .dataCorrupted(at: path, sourceLocation: location, message: description)
    }
    
    @usableFromInline
    func at(_ path: StructurePath, serializationValueDescription: String) -> SerializationError {
        let (description, _) = Self.extractJSONErrorInfo(from: self)
        
        return .invalidValue(serializationValueDescription, at: path, message: description)
    }
    
    private static func extractJSONErrorInfo(from jsonError: JSONError) -> (String, DeserializationError.SourceLocation?) {
        switch jsonError {
        case .cannotConvertEntireInputDataToUTF8:
            return ("Data conversion failure", nil)
        case .cannotConvertInputStringDataToUTF8(let location):
            return ("Data conversion failure", location)
        case .unexpectedCharacter(let context, let ascii, let location):
            let desc = "Unexpected character '\(String(UnicodeScalar(ascii)))'" + (context.map { " (\($0))" } ?? "")
            return (desc, location)
        case .unexpectedEndOfFile:
            return ("Unexpected end of file", nil)
        case .tooManyNestedArraysOrDictionaries(let location):
            return ("Too many nested containers", location)
        case .invalidHexDigitSequence(let sequence, let location):
            return ("Invalid hex sequence '\(sequence)'", location)
        case .invalidEscapedNullValue(let location):
            return ("Invalid escape sequence (null)", location)
        case .invalidSpecialValue(let expected, let location):
            return ("Invalid \(expected) value", location)
        case .unexpectedEscapedCharacter(let ascii, let location):
            return ("Invalid escape sequence '\(String(UnicodeScalar(ascii)))'", location)
        case .unescapedControlCharacterInString(let ascii, let location):
            return ("Unescaped control character '0x\(String(ascii, radix: 16))'", location)
        case .expectedLowSurrogateUTF8SequenceAfterHighSurrogate(let location):
            return ("Invalid UTF-8 sequence (surrogate pair)", location)
        case .couldNotCreateUnicodeScalarFromUInt32(let location, let value):
            return ("Invalid unicode scalar value '0x\(String(value, radix: 16))'", location)
        case .numberWithLeadingZero(let location):
            return ("Invalid number: leading zero", location)
        case .numberIsNotRepresentableInSwift(let parsed):
            return ("Invalid number: \(parsed)", nil)
        case .singleFragmentFoundButNotAllowed:
            return ("Invalid JSON structure (single fragment not allowed)", nil)
        case .unterminatedBlockComment:
            return ("Unterminated comment", nil)
        }
    }
}

// MARK: - Mixed Error Handling

// A typed union of the two error types that can be thrown during JSON deserialization.
// This avoids the need for `any Error` existential catch blocks.
@frozen @usableFromInline
enum _JSONDeserializationError: Error {
    case json(JSONError)
    case deserialization(DeserializationError)
}

// Tag types for the `^^` operator. These allow syntax like `try expr ^^ .deserializationError`
// by giving the compiler a concrete enum type to resolve the shorthand member
// expression against. This is a little more ergonomic than `try expr ^^ DeserializationError.self`
// Ideally `^^` would be a postfix unary operator with the throws(X) type of the
// autoclosure used to disambiguate overloads, but that currently isn't implemented
// by the language.
@frozen @usableFromInline enum _LiftJSON { case jsonError }
@frozen @usableFromInline enum _LiftSerialization { case deserializationError }
@frozen @usableFromInline enum _LiftVisitor { case visitorError }

// Operator for lifting typed-throw expressions into _JSONDeserializationError.
// Uses CastingPrecedence (same as `as`/`is`) because `^^` is semantically
// behaving as a cast for the error type.
infix operator ^^: CastingPrecedence

// Lifts a `JSONError`-throwing expression into `_JSONDeserializationError`.
// Usage: `try expr ^^ .jsonError`
//
// `T` may be non-escapable, for example a `UTF8Span` of the input. The result then has the same lifetime
// dependencies as the value the expression produces, because it copies the lifetime of `body`.
@inlinable @inline(__always)
#if compiler(>=6.5)
@_lifetime(copy body)
#else
// Swift 6.4 can't express a dependency on an autoclosure's result, so the lifetime is not checked there.
@_lifetime(immortal)
#endif
func ^^ <T: ~Copyable & ~Escapable>(
    _ body: @autoclosure () throws(JSONError) -> T,
    _ tag: _LiftJSON
) throws(_JSONDeserializationError) -> T {
    do throws(JSONError) {
        return try body()
    } catch {
        throw .json(error)
    }
}

// Lifts a `DeserializationError`-throwing expression that produces a visitor's `DeserializedValue` into
// `_JSONDeserializationError`.
// Usage: `try visitor.visit(value) ^^ .visitorError`
//
// A non-escapable result of an autoclosure depends on everything the closure captured, which here includes the
// (possibly non-escapable) visitor, so `.deserializationError` cannot be used. Every `visit` method is declared
// `@_lifetime(immortal)`, so the result depends on none of that. This overload asserts exactly that and
// nothing more: only use it for the result of a call to a `visit` method, never for `visitBorrowedBytes`.
@inlinable @inline(__always)
@_lifetime(immortal)
func ^^ <T: ~Copyable & ~Escapable>(
    _ body: @autoclosure () throws(DeserializationError) -> T,
    _ tag: _LiftVisitor
) throws(_JSONDeserializationError) -> T {
    do throws(DeserializationError) {
        return try body()
    } catch {
        throw .deserialization(error)
    }
}

// Lifts a `DeserializationError`-throwing expression into `_JSONDeserializationError`.
// Usage: `try expr ^^ .deserializationError`
//
// `T` may be non-escapable, for example a visitor's `DeserializedValue`. The result then has the same lifetime
// dependencies as the value the expression produces, because it copies the lifetime of `body`.
@inlinable @inline(__always)
#if compiler(>=6.5)
@_lifetime(copy body)
#else
// Swift 6.4 can't express a dependency on an autoclosure's result, so the lifetime is not checked there.
@_lifetime(immortal)
#endif
func ^^ <T: ~Copyable & ~Escapable>(
    _ body: @autoclosure () throws(DeserializationError) -> T,
    _ tag: _LiftSerialization
) throws(_JSONDeserializationError) -> T {
    do throws(DeserializationError) {
        return try body()
    } catch {
        throw .deserialization(error)
    }
}
