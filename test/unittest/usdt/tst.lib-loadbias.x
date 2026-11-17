#!/bin/bash
#
# Oracle Linux DTrace.
# Copyright (c) 2026, d-Matrix Corporation. All rights reserved.
# Licensed under the Universal Permissive License v 1.0 as shown at
# http://oss.oracle.com/licenses/upl.
#
# This test needs GNU ld or lld.

if ! test/utils/linkers.sh > /dev/null; then
	echo "neither GNU ld nor ld.lld is available"
	exit 2
fi
exit 0
