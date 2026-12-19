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

#ifndef SERIALIZATION_SHIMS_H
#define SERIALIZATION_SHIMS_H

#ifdef __cplusplus
extern "C" {
#endif

// strtod_l and strtof_l, taking the locale_t as an opaque pointer so that no libc locale declarations are needed to
// import this header.
double _serialization_strtod_l(const char *nptr, char **endptr, void *locale);
float _serialization_strtof_l(const char *nptr, char **endptr, void *locale);

#ifdef __cplusplus
}
#endif

#endif /* SERIALIZATION_SHIMS_H */
