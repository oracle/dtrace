#!/bin/bash
#
# Oracle Linux DTrace.
# Copyright (c) 2026, d-Matrix Corporation. All rights reserved.
# Licensed under the Universal Permissive License v 1.0 as shown at
# http://oss.oracle.com/licenses/upl.
#
# Check that USDT probes are created and fire in shared libraries linked at
# 0 and at 0x200000, by GNU ld and by lld.
#
# dtprobed turns each probe's link-time address into a runtime address by
# adding the library's load bias.  The load address of its first segment is
# the bias only if the library is linked at 0; otherwise the probe address
# is too high by the link address and no probe is created.  Linkers that are
# not installed are left out; the .x file skips the test if neither is.
#

dtrace=$1
utils=$PWD/test/utils
ncalls=3
CFLAGS="$test_cppflags"
LDFLAGS="$test_ldflags"
declare -A base=([bfd]=-Wl,-Ttext-segment=0x200000
		 [lld]=-Wl,--image-base=0x200000)

DIRNAME=$tmpdir/usdt-lib-loadbias.$$.$RANDOM
mkdir -p $DIRNAME
cd $DIRNAME

cat > prov.d <<EOF
provider test_prov {
	probe tick(int);
};
EOF

cat > work.c <<EOF
#include "prov.h"

__attribute__((noinline)) void work(int i)
{
	TEST_PROV_TICK(i);
}
EOF

cat > main.c <<EOF
void work(int i);

int main(void)
{
	int i;

	for (i = 0; i < $ncalls; i++)
		work(i);
	return 0;
}
EOF

$dtrace $dt_flags -h -s prov.d || exit 1

# build NAME LD LDFLAGS...: libNAME.so linked by LD with LDFLAGS, and NAME
# linked against it.  dtrace -G uses the same linker.
build() {
	local name=$1 ld=$2
	shift 2

	$CC $CFLAGS -fPIC -c -o $name.o work.c &&
	$dtrace $dt_flags -x ldpath=ld.$ld -G -s prov.d -o prov-$name.o $name.o &&
	$CC $LDFLAGS -fuse-ld=$ld -shared "$@" -o lib$name.so $name.o prov-$name.o &&
	$CC $CFLAGS $LDFLAGS -fuse-ld=$ld -o $name main.c -L. -l$name \
	    -Wl,-rpath,$DIRNAME
}

# fired BIN PROBE: how often PROBE fired in a run of ./BIN, or dtrace's error
fired() {
	$dtrace $dt_flags -qn "$2 { n++; } dtrace:::END { printf(\"%d\\n\", n); }" \
	    -c ./$1 2>&1 | awk 'NF { last = $0 } END {
		sub(/^dtrace: (invalid probe specifier .*: )?/, "", last)
		print last
	    }'
}

status=0
for ld in $($utils/linkers.sh); do
	build $ld $ld && build $ld-base $ld ${base[$ld]} || exit 1

	for name in $ld $ld-base; do
		n=$(fired $name 'test_prov$target:::tick')
		if [ "$n" != $ncalls ]; then
			echo "ERROR: lib$name.so: got '$n', want $ncalls firings"
			status=1
		fi
	done
done

[ $status -eq 0 ] && echo success
exit $status
