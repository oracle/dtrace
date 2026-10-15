#!/bin/bash
#
# Oracle Linux DTrace.
# Copyright (c) 2026, Oracle and/or its affiliates. All rights reserved.
# Licensed under the Universal Permissive License v 1.0 as shown at
# http://oss.oracle.com/licenses/upl.
#
# The layout this test is about is produced only by lld.

if ! test/utils/linkers.sh lld > /dev/null; then
	echo "ld.lld is not available"
	exit 2
fi
exit 0
