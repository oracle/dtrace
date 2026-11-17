#!/bin/bash
#
# Oracle Linux DTrace.
# Copyright (c) 2026, d-Matrix Corporation. All rights reserved.
# Licensed under the Universal Permissive License v 1.0 as shown at
# http://oss.oracle.com/licenses/upl.
#
# Check that pid$target:a.out:-:ADDR fires when ADDR is a function's
# link-time address, in non-PIE executables and PIEs linked by GNU ld and by
# lld, and in a PIE linked at 0x200000 by lld, both for a process dtrace
# starts (-c) and for one it attaches to (-p).
#
# ADDR must be relocated by the executable's load bias.  The load address of
# its first segment is the bias only if it is linked at 0; with -p, libproc
# does not yet know the executable is ET_DYN when the probe is created.
# Linkers that are not installed are left out (GNU ld cannot link a PIE at a
# non-zero address); the .x file skips the test if neither is.
#

dtrace=$1
utils=$PWD/test/utils
ncalls=3

DIRNAME=$tmpdir/pid-dash-loadbias.$$.$RANDOM
mkdir -p $DIRNAME
cd $DIRNAME

cat > main.c <<EOF
#include <unistd.h>

volatile int sink;

__attribute__((noinline)) int target(int x) { return x * 2 + 1; }

/* With an argument, run long enough for dtrace -p to attach. */
int main(int argc, char **argv)
{
	int i;

	for (i = 0; i < (argc > 1 ? 100 : $ncalls); i++) {
		sink = target(i);
		if (argc > 1)
			usleep(100000);
	}
	return 0;
}
EOF

bins=
for ld in $($utils/linkers.sh); do
	$CC -O0 -fuse-ld=$ld -o pie-$ld main.c &&
	$CC -O0 -fuse-ld=$ld -no-pie -o nopie-$ld main.c || exit 1
	bins="$bins pie-$ld nopie-$ld"
	if [ $ld = lld ]; then
		$CC -O0 -fuse-ld=lld -Wl,--image-base=0x200000 \
		    -o pie-lld-base main.c || exit 1
		bins="$bins pie-lld-base"
	fi
done

# last OPTION...: run dtrace and print the last line of its output (a count,
# or an error)
last() {
	$dtrace $dt_flags "$@" 2>&1 | awk 'NF { last = $0 } END {
		sub(/^dtrace: (invalid probe specifier .*: )?/, "", last)
		print last
	    }'
}

status=0
for bin in $bins; do
	addr=$(nm $bin | awk '$3 == "target" { sub(/^0*/, "", $1); print $1 }')
	probe=pid\$target:a.out:-:$addr

	n=$(last -qn "$probe { n++; } dtrace:::END { printf(\"%d\\n\", n); }" -c ./$bin)
	if [ "$n" != $ncalls ]; then
		echo "ERROR: $bin -c: $probe: got '$n', want $ncalls firings"
		status=1
	fi

	./$bin wait &
	pid=$!
	sleep 0.5
	n=$(last -p $pid -qn "$probe { n++; }
	    tick-1s { printf(\"%d\\n\", n); exit(0); }")
	kill $pid
	wait $pid 2> /dev/null
	if ! [ "$n" -gt 0 ] 2> /dev/null; then
		echo "ERROR: $bin -p: $probe: got '$n', want at least 1 firing"
		status=1
	fi
done

[ $status -eq 0 ] && echo success
exit $status
