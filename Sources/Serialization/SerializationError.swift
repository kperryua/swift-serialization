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

// MARK: - Shared storage

/// Heap storage shared by `DeserializationError` and `SerializationError`.
///
/// Keeps both error types one pointer wide, so typed-throws functions
/// don't return large errors indirectly.
@usableFromInline
final class _ErrorStorage<Kind: Sendable>: Sendable {
    @usableFromInline let kind: Kind
    @usableFromInline let structurePath: StructurePath?
    @usableFromInline let sourceLocation: DeserializationError.SourceLocation?
    @usableFromInline let message: String?

    @usableFromInline
    init(
        kind: Kind,
        structurePath: StructurePath?,
        sourceLocation: DeserializationError.SourceLocation?,
        message: String?
    ) {
        self.kind = kind
        self.structurePath = structurePath
        self.sourceLocation = sourceLocation
        self.message = message
    }
}

// MARK: - DeserializationError

@frozen
public struct DeserializationError: Error, Sendable {
    public enum Kind: Sendable {
        case typeMismatch(expected: String, found: String)
        case keyNotFound(StructurePath.Component)
        case valueNotFound(expected: String)
        case unknownKey(StructurePath.Component)
        case unsupportedType(String)
        case dataCorrupted
        /// Any other kind of failure, as a human-readable message.
        case custom(String)
    }

    public struct SourceLocation: Hashable, Sendable {
        public var byteOffset: Int
        /// 1-based line, if known.
        public var line: Int?
        /// 1-based column in bytes, if known.
        public var column: Int?

        public init(byteOffset: Int, line: Int? = nil, column: Int? = nil) {
            self.byteOffset = byteOffset
            self.line = line
            self.column = column
        }
    }

    @usableFromInline
    let storage: _ErrorStorage<Kind>

    public init(_ kind: Kind, at structurePath: StructurePath? = nil, sourceLocation: SourceLocation? = nil, message: String? = nil) {
        self.storage = _ErrorStorage(kind: kind, structurePath: structurePath, sourceLocation: sourceLocation, message: message)
    }

    public var kind: Kind { storage.kind }
    public var structurePath: StructurePath? { storage.structurePath }
    public var sourceLocation: SourceLocation? { storage.sourceLocation }
    /// Extra human-readable context.
    public var message: String? { storage.message }

    /// Returns this error with `path` attached, unless it already has a path.
    public func settingStructurePathIfAbsent(_ path: StructurePath) -> Self {
        if structurePath != nil { return self }
        return Self(kind, at: path, sourceLocation: sourceLocation, message: message)
    }
}

// MARK: - DeserializationError conveniences

extension DeserializationError {
    public static func typeMismatch(
        expected: String,
        found: String,
        at structurePath: StructurePath? = nil,
        sourceLocation: SourceLocation? = nil,
        message: String? = nil
    ) -> Self {
        Self(.typeMismatch(expected: expected, found: found), at: structurePath, sourceLocation: sourceLocation, message: message)
    }

    public static func keyNotFound(
        _ key: String,
        at structurePath: StructurePath? = nil,
        sourceLocation: SourceLocation? = nil,
        message: String? = nil
    ) -> Self {
        keyNotFound(.stringKey(key), at: structurePath, sourceLocation: sourceLocation, message: message)
    }

    public static func keyNotFound(
        _ key: StructurePath.Component,
        at structurePath: StructurePath? = nil,
        sourceLocation: SourceLocation? = nil,
        message: String? = nil
    ) -> Self {
        Self(.keyNotFound(key), at: structurePath, sourceLocation: sourceLocation, message: message)
    }

    public static func valueNotFound(
        expected: String,
        at structurePath: StructurePath? = nil,
        sourceLocation: SourceLocation? = nil,
        message: String? = nil
    ) -> Self {
        Self(.valueNotFound(expected: expected), at: structurePath, sourceLocation: sourceLocation, message: message)
    }

    /// Convenience for the common case of an unexpected key read from input.
    public static func unknownKey(
        _ key: UTF8Span,
        at structurePath: StructurePath? = nil,
        sourceLocation: SourceLocation? = nil,
        message: String? = nil
    ) -> Self {
        Self(
            .unknownKey(.stringKey(String(copying: key))),
            at: structurePath,
            sourceLocation: sourceLocation,
            message: message
        )
    }

    public static func dataCorrupted(
        at structurePath: StructurePath? = nil,
        sourceLocation: SourceLocation? = nil,
        message: String? = nil
    ) -> Self {
        Self(.dataCorrupted, at: structurePath, sourceLocation: sourceLocation, message: message)
    }

    public static func unsupportedType(
        _ description: String,
        at structurePath: StructurePath? = nil,
        sourceLocation: SourceLocation? = nil,
        message: String? = nil
    ) -> Self {
        Self(.unsupportedType(description), at: structurePath, sourceLocation: sourceLocation, message: message)
    }

    public static func custom(
        _ description: String,
        at structurePath: StructurePath? = nil,
        sourceLocation: SourceLocation? = nil,
        message: String? = nil
    ) -> Self {
        Self(.custom(description), at: structurePath, sourceLocation: sourceLocation, message: message)
    }
}

extension DeserializationError.SourceLocation {
    /// Returns the location of `byteOffset` in a text-based `source`, with line and column resolved.
    /// Complexity: O(n)
    public static func countingLinesAndColumns(upTo byteOffset: Int, in source: borrowing RawSpan) -> Self {
        precondition(0 <= byteOffset && byteOffset <= source.byteCount)
        var line = 1
        var column = 1
        var index = 0
        while index < byteOffset {
            switch source._loadByteUnchecked(index) {
            case ._return:
                // Treat CRLF as a single line break.
                if index + 1 < byteOffset,
                   source._loadByteUnchecked(index + 1) == ._newline {
                    index += 1
                }
                line += 1
                column = 1
            case ._newline:
                line += 1
                column = 1
            default:
                column += 1
            }
            index += 1
        }
        return Self(byteOffset: byteOffset, line: line, column: column)
    }
}

// MARK: - SerializationError

@frozen
public struct SerializationError: Error, Sendable {
    public enum Kind: Sendable {
        case invalidValue(String)
        case unsupportedType(String)
        /// Any other kind of failure, as a human-readable message.
        case custom(String)
    }

    @usableFromInline
    let storage: _ErrorStorage<Kind>

    public init(
        _ kind: Kind,
        at structurePath: StructurePath? = nil,
        message: String? = nil
    ) {
        self.storage = _ErrorStorage(
            kind: kind,
            structurePath: structurePath,
            sourceLocation: nil,
            message: message
        )
    }

    public var kind: Kind { storage.kind }
    public var structurePath: StructurePath? { storage.structurePath }
    /// Extra human-readable context.
    public var message: String? { storage.message }

    /// Returns this error with `path` attached, unless it already has a path.
    public func settingStructurePathIfAbsent(_ path: StructurePath) -> Self {
        if structurePath != nil { return self }
        return Self(kind, at: path, message: message)
    }
}

// MARK: - SerializationError conveniences

extension SerializationError {
    /// A value that can't be represented in the target format. Describe the kind of value, not the value itself.
    public static func invalidValue(
        _ description: String,
        at structurePath: StructurePath? = nil,
        message: String? = nil
    ) -> Self {
        Self(.invalidValue(description), at: structurePath, message: message)
    }

    public static func unsupportedType(
        _ description: String,
        at structurePath: StructurePath? = nil,
        message: String? = nil
    ) -> Self {
        Self(.unsupportedType(description), at: structurePath, message: message)
    }

    public static func custom(
        _ description: String,
        at structurePath: StructurePath? = nil,
        message: String? = nil
    ) -> Self {
        Self(.custom(description), at: structurePath, message: message)
    }
}

// MARK: - Descriptions

extension DeserializationError.Kind: CustomStringConvertible {
    public var description: String {
        switch self {
        case .typeMismatch(let expected, let found):
            "type mismatch: expected \(expected), found \(found)"
        case .keyNotFound(let key):
            "key not found: \(key)"
        case .valueNotFound(let expected):
            "value not found: expected \(expected)"
        case .unknownKey(let key):
            "unknown key: \(key)"
        case .unsupportedType(let type):
            "unsupported type: \(type)"
        case .dataCorrupted:
            "data corrupted"
        case .custom(let message):
            message
        }
    }
}

extension SerializationError.Kind: CustomStringConvertible {
    public var description: String {
        switch self {
        case .invalidValue(let value):
            "invalid value: \(value)"
        case .unsupportedType(let type):
            "unsupported type: \(type)"
        case .custom(let message):
            message
        }
    }
}

extension DeserializationError.SourceLocation: CustomStringConvertible {
    public var description: String {
        var result = ""
        if let line {
            result += "line \(line)"
        }
        if let column {
            result += result.isEmpty ? "column \(column)" : ", column \(column)"
        }
        result += result.isEmpty ? "offset \(byteOffset)" : ", offset \(byteOffset)"
        return result
    }
}

extension DeserializationError: CustomStringConvertible, CustomDebugStringConvertible {
    public var description: String {
        var result = "DeserializationError: \(kind)"
        if let structurePath {
            result += " at \(structurePath)"
        }
        if let sourceLocation {
            result += " (\(sourceLocation))"
        }
        if let message, !message.isEmpty {
            result += ": \(message)"
        }
        return result
    }

    public var debugDescription: String { description }
}

extension SerializationError: CustomStringConvertible, CustomDebugStringConvertible {
    public var description: String {
        var result = "SerializationError: \(kind)"
        if let structurePath {
            result += " at \(structurePath)"
        }
        if let message, !message.isEmpty {
            result += ": \(message)"
        }
        return result
    }

    public var debugDescription: String { description }
}
