#!/bin/bash
#
# Oracle Linux DTrace.
# Copyright (c) 2026, Oracle and/or its affiliates. All rights reserved.
# Licensed under the Universal Permissive License v 1.0 as shown at
# http://oss.oracle.com/licenses/upl.
#
# Check that USDT probes and their is-enabled probes work in PIEs, non-PIE
# executables and shared libraries linked by GNU ld and by lld.
#
# Uprobes are placed by file offset.  lld's text segment has p_vaddr =
# p_offset + 0x1000 (x86_64), so an offset computed as the probe site's
# distance from the first segment misses the site by 0x1000: the
# probe does not fire and the is-enabled test stays false.  The GNU ld
# builds reject fixes that only work for lld, the shared libraries fixes
# that only handle the main executable.  Linkers that are not installed are
# left out; the .x file skips the test if lld is one of them.
#

dtrace=$1
utils=$PWD/test/utils
ncalls=3
CFLAGS="$test_cppflags"
LDFLAGS="$test_ldflags"

DIRNAME=$tmpdir/usdt-lld-offset.$$.$RANDOM
mkdir -p $DIRNAME
cd $DIRNAME

cat > prov.d <<EOF
provider test_prov {
	probe tick(int);
};
EOF

cat > work.c <<EOF
#include "prov.h"

int enabled;

__attribute__((noinline)) void work(int i)
{
	if (TEST_PROV_TICK_ENABLED())
		enabled++;
	TEST_PROV_TICK(i);
}
EOF

cat > main.c <<EOF
#include <stdio.h>

extern int enabled;
void work(int i);

int main(void)
{
	int i;

	for (i = 0; i < $ncalls; i++)
		work(i);
	printf("enabled %d\n", enabled);
	return 0;
}
EOF

$dtrace $dt_flags -h -s prov.d || exit 1

# build NAME LD KIND: link NAME with LD.  KIND is pie, nopie, or shlib (work
# in libNAME.so).  dtrace -G uses the same linker.
build() {
	local name=$1 ld=$2 kind=$3 cflags= link="$name.o prov-$name.o"

	case $kind in
	nopie)	cflags="-fno-pie -no-pie";;
	shlib)	cflags=-fPIC;;
	esac
	$CC $CFLAGS $cflags -c -o $name.o work.c &&
	$dtrace $dt_flags -x ldpath=ld.$ld -G -s prov.d -o prov-$name.o $name.o ||
	    return 1
	if [ $kind = shlib ]; then
		$CC $LDFLAGS -fuse-ld=$ld -shared -o lib$name.so $link || return 1
		link="-L. -l$name -Wl,-rpath,$DIRNAME"
	fi
	$CC $CFLAGS $LDFLAGS $cflags -fuse-ld=$ld -o $name main.c $link
}

status=0
for ld in $($utils/linkers.sh); do
	for kind in pie nopie shlib; do
		name=$kind-$ld
		build $name $ld $kind || exit 1

		got=$($dtrace $dt_flags -qn 'test_prov$target:::tick { n++; }
		    END { printf("fired %d\n", n); }' -c ./$name 2>&1 | awk NF | sort | paste -sd " ")
		want="enabled $ncalls fired $ncalls"
		if [ "$got" != "$want" ]; then
			echo "ERROR: $name: got '$got', want '$want'"
			status=1
		fi
	done
done

[ $status -eq 0 ] && echo success
exit $status
