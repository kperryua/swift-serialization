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

// The only file that imports the platform's C library for byte comparison. The rest of the package calls `Platform` instead of
// importing libc itself, so a platform whose C library is exposed differently only needs handling here. The wrappers are
// `@inlinable`, so callers in other modules compile to the same direct libc call as before.

#if canImport(Darwin)
import Darwin
#elseif canImport(Bionic)
import Bionic
#elseif canImport(Glibc)
import Glibc
#elseif canImport(Musl)
import Musl
#elseif canImport(ucrt)
import ucrt
#elseif canImport(WASILibc)
import WASILibc
#elseif canImport(string_h) && canImport(stdlib_h)
import string_h
import stdlib_h
#endif

@usableFromInline
package enum Platform {
    /// Compares `count` bytes, like C `memcmp`.
    @inlinable @inline(__always)
    package static func bytesCompare(_ lhs: UnsafeRawPointer, _ rhs: UnsafeRawPointer, _ count: Int) -> Int32 {
        memcmp(lhs, rhs, count)
    }
}
