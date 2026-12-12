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
#elseif canImport(Glibc)
import Glibc
#endif

import Serialization
import SerializationJSON

@Suite("Floating-point parsing")
struct FloatingPointParsingTests {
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
}
