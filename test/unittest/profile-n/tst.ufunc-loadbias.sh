#!/bin/bash
#
# Oracle Linux DTrace.
# Copyright (c) 2026, d-Matrix Corporation. All rights reserved.
# Licensed under the Universal Permissive License v 1.0 as shown at
# http://oss.oracle.com/licenses/upl.
#
# Check that ufunc() names the function running in a shared library of a
# process that dtrace neither started nor attached to, for libraries linked
# at 0 and at 0x200000 by GNU ld and by lld.
#
# Without the dynamic linker's link map, libproc computes a library's load
# bias from its first mapping.  The bias is the mapping's start minus the
# first PT_LOAD's page-aligned p_vaddr; subtracting only the part of p_vaddr
# below p_align leaves it too high by the link address, and the samples are
# shown as bare addresses.  Linkers that are not installed are left out; the
# .x file skips the test if neither is.
#

dtrace=$1
utils=$PWD/test/utils
declare -A base=([bfd]=-Wl,-Ttext-segment=0x200000
		 [lld]=-Wl,--image-base=0x200000)

DIRNAME=$tmpdir/ufunc-loadbias.$$.$RANDOM
mkdir -p $DIRNAME
cd $DIRNAME

cat > work.c <<EOF
volatile unsigned long spin;

__attribute__((noinline)) void work(void)
{
	unsigned long i;

	for (i = 0; i < 20000000UL; i++)
		spin += i;
}
EOF

cat > main.c <<EOF
#include <unistd.h>

extern void work(void);

int main(void)
{
	int i;

	for (i = 0; i < 1000; i++) {
		work();
		usleep(1000);
	}
	return 0;
}
EOF

status=0
for ld in $($utils/linkers.sh); do
	$CC -O0 -fuse-ld=$ld -fPIC -shared -o libwork-$ld.so work.c &&
	$CC -O0 -fuse-ld=$ld -fPIC -shared ${base[$ld]} \
	    -o libwork-$ld-base.so work.c || exit 1

	for l in $ld $ld-base; do
		$CC -fuse-ld=$ld -o main-$l main.c -L. -lwork-$l \
		    -Wl,-rpath,$DIRNAME || exit 1
		./main-$l &
		pid=$!
		$dtrace $dt_flags -qn '
		profile-997 /pid == '$pid' && arg1 != 0/ { @[ufunc(arg1)] = count(); }
		tick-1s { exit(0); }' > out-$l 2>&1
		kill $pid
		wait $pid 2> /dev/null

		if ! awk -v f="libwork-$l.so\`work" '$1 == f { found = 1 }
		    END { exit !found }' out-$l; then
			echo "ERROR: libwork-$l.so: no sample in work():"
			cat out-$l
			status=1
		fi
	done
done

[ $status -eq 0 ] && echo success
exit $status
