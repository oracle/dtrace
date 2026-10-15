#!/bin/bash
#
# Oracle Linux DTrace.
# Copyright (c) 2026, Oracle and/or its affiliates. All rights reserved.
# Licensed under the Universal Permissive License v 1.0 as shown at
# http://oss.oracle.com/licenses/upl.
#
# linkers.sh [LINKER...]: print those of the given linkers (-fuse-ld names;
# default "bfd lld") that $CC can link a program with.  Fails if none can.
#

[ $# -eq 0 ] && set -- bfd lld

usable=
for ld; do
	echo 'int main(void) { return 0; }' |
	    ${CC:-gcc} -fuse-ld=$ld -x c -o /dev/null - > /dev/null 2>&1 &&
	    usable="$usable $ld"
done

[ -n "$usable" ] && echo $usable
