#!/bin/bash
#
# Oracle Linux DTrace.
# Copyright (c) 2026, Oracle and/or its affiliates. All rights reserved.
# Licensed under the Universal Permissive License v 1.0 as shown at
# http://oss.oracle.com/licenses/upl.
#
# Check that pid entry and return probes fire in executables linked by GNU
# ld and by lld.
#
# Uprobes are placed by file offset.  lld's text segment has p_vaddr =
# p_offset + 0x1000 (x86_64), so an offset computed as the function's
# distance from the first segment misses the function by 0x1000.
# The GNU ld build, where the two agree, rejects fixes that subtract 0x1000
# unconditionally.  Linkers that are not installed are left out; the .x
# file skips the test if lld is one of them.
#

dtrace=$1
utils=$PWD/test/utils
ncalls=3

DIRNAME=$tmpdir/pid-lld-offset.$$.$RANDOM
mkdir -p $DIRNAME
cd $DIRNAME

cat > main.c <<EOF
volatile int sink;

__attribute__((noinline)) int target(int x) { return x * 2 + 1; }

int main(void)
{
	int i;

	for (i = 0; i < $ncalls; i++)
		sink = target(i);
	return 0;
}
EOF

status=0
for ld in $($utils/linkers.sh); do
	$CC -O0 -fuse-ld=$ld -o main-$ld main.c || exit 1

	got=$($dtrace $dt_flags -qn '
	pid$target:a.out:target:entry, pid$target:a.out:target:return
	{
		@[probename] = count();
	}' -c ./main-$ld 2>&1 | awk 'NF { print $1, $2 }' | sort | paste -sd " ")
	want="entry $ncalls return $ncalls"
	if [ "$got" != "$want" ]; then
		echo "ERROR: main-$ld: got '$got', want '$want'"
		status=1
	fi
done

[ $status -eq 0 ] && echo success
exit $status
