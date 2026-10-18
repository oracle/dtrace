#!/bin/bash
#
# Oracle Linux DTrace.
# Copyright (c) 2026, Oracle and/or its affiliates. All rights reserved.
# Licensed under the Universal Permissive License v 1.0 as shown at
# http://oss.oracle.com/licenses/upl.
#
# This test links its programs with $CC's default linker.

if ! echo 'int main(void) { return 0; }' |
    ${CC:-gcc} -x c -o /dev/null - > /dev/null 2>&1; then
	echo "${CC:-gcc} cannot link"
	exit 2
fi
exit 0
