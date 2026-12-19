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

// glibc, musl and wasi-libc declare strtod_l and strtof_l only under _GNU_SOURCE. Defining it here, rather than for the
// Swift module that calls these, keeps clients of that module from needing it: Embedded Swift serializes function
// bodies into the swiftmodule, and a client that can't see strtod_l can't load them.
#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif

#include "serialization_shims.h"

#include <locale.h>
#include <stdlib.h>

#if defined(__FreeBSD__)
// FreeBSD declares strtod_l and strtof_l only in <xlocale.h>.
#include <xlocale.h>
#endif

#if !defined(_WIN32) && !defined(__APPLE__) && !defined(__OpenBSD__) && !defined(NO_LOCALIZATION)

double _serialization_strtod_l(const char *nptr, char **endptr, void *locale) {
    return strtod_l(nptr, endptr, (locale_t)locale);
}

float _serialization_strtof_l(const char *nptr, char **endptr, void *locale) {
    return strtof_l(nptr, endptr, (locale_t)locale);
}

#endif
