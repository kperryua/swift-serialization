//===----------------------------------------------------------------------===//
//
// This source file is part of the Swift.org open source project
//
// Copyright (c) 2014 - 2017 Apple Inc. and the Swift project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See https://swift.org/LICENSE.txt for license information
// See https://swift.org/CONTRIBUTORS.txt for the list of Swift project authors
//
//===----------------------------------------------------------------------===//
//
import Foundation

#if !canImport(Darwin)
// swift-corelibs-foundation doesn't declare #bundle yet (BundleMacro.swift is missing from its CMake build), so declare it here.
@freestanding(expression)
package macro bundle() -> Bundle = #externalMacro(module: "FoundationMacros", type: "BundleMacro")
#endif

/// Loads a test resource from this test target's resource bundle (`#bundle` resolves to the right bundle under SwiftPM and Xcode).
func testData(forResource resource: String, withExtension ext: String, subdirectory: String? = nil) -> Data? {
    guard let url = #bundle.url(forResource: resource, withExtension: ext, subdirectory: subdirectory) else {
        return nil
    }
    return try? Data(contentsOf: url)
}
