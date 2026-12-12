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

#include <stdlib.h>

#if defined(__FreeBSD__)
// FreeBSD declares strtod_l and strtof_l only in <xlocale.h>, which Swift's Glibc module doesn't include, so Swift can't see them.
#include <locale.h>
#include <xlocale.h>

#ifdef __cplusplus
extern "C" {
#endif

inline static double _serialization_strtod_l(const char *nptr, char **endptr, locale_t locale) {
    return strtod_l(nptr, endptr, locale);
}

inline static float _serialization_strtof_l(const char *nptr, char **endptr, locale_t locale) {
    return strtof_l(nptr, endptr, locale);
}

#ifdef __cplusplus
}
#endif
#endif /* __FreeBSD__ */

#endif /* SERIALIZATION_SHIMS_H */
