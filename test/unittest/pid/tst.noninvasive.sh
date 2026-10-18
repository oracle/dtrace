#!/bin/bash
#
# Oracle Linux DTrace.
# Copyright (c) 2026, Oracle and/or its affiliates. All rights reserved.
# Licensed under the Universal Permissive License v 1.0 as shown at
# http://oss.oracle.com/licenses/upl.
#
# Check that pid$PID probes named by module and function fire in a process
# that dtrace can only grab noninvasively: here, the ptrace() child of
# another process.
#
# A noninvasive grab has no rtld_db, hence no link map, which is where
# libproc otherwise gets each object's name.  The objects must be found by
# the files they are mapped from: the executable as a.out, a library by its
# base name, and every object for an empty module.
#

dtrace=$1

DIRNAME=$tmpdir/pid-noninvasive.$$.$RANDOM
mkdir -p $DIRNAME
cd $DIRNAME

cat > work.c <<EOT
__attribute__((noinline)) int work(int i)
{
	return i * 3 + 1;
}
EOT

cat > main.c <<EOT
#include <unistd.h>

extern int work(int);
volatile int sink;

__attribute__((noinline)) int target(int i)
{
	return i * 2 + 1;
}

int main(void)
{
	int i;

	for (i = 0; i < 600; i++) {
		sink = target(i) + work(i);
		usleep(100000);
	}
	return 0;
}
EOT

# tracer PROG: run PROG as a ptrace()d child, print its pid, and resume it
# at every stop until it exits
cat > tracer.c <<EOT
#include <signal.h>
#include <stdio.h>
#include <sys/ptrace.h>
#include <sys/wait.h>
#include <unistd.h>

int main(int argc, char **argv)
{
	pid_t pid;
	int status, sig;

	if ((pid = fork()) == 0) {
		ptrace(PTRACE_TRACEME, 0, NULL, NULL);
		execv(argv[1], &argv[1]);
		_exit(127);
	}
	printf("%d\n", pid);
	fflush(stdout);
	while (waitpid(pid, &status, 0) == pid && WIFSTOPPED(status)) {
		sig = WSTOPSIG(status) == SIGTRAP ? 0 : WSTOPSIG(status);
		ptrace(PTRACE_CONT, pid, NULL, (void *)(long)sig);
	}
	return 0;
}
EOT

$CC -O0 -fPIC -shared -o libwork.so work.c &&
$CC -O0 -o main main.c -L. -lwork -Wl,-rpath,$DIRNAME &&
$CC -o tracer tracer.c || exit 1

./tracer ./main > pid &
tracer=$!
for i in $(seq 50); do
	pid=$(cat pid)
	[ -n "$pid" ] && grep -q libwork.so /proc/$pid/maps && break
	sleep 0.1
done 2> /dev/null

# fired PROBE: how often PROBE fired in a second, or dtrace's error
fired() {
	$dtrace $dt_flags -qn "$1 { n++; }" \
	    -n 'tick-1s { printf("%d\n", n); exit(0); }' 2>&1 |
	    awk 'NF { last = $0 } END {
		sub(/^dtrace: (invalid probe specifier .*: )?/, "", last)
		print last
	    }'
}

status=0
for spec in a.out:target libwork.so:work :target; do
	n=$(fired "pid$pid:$spec:entry")
	case "$n" in
	''|*[!0-9]*|0)
		echo "ERROR: pid\$pid:$spec:entry: got '$n', want firings"
		status=1;;
	esac
done

kill $pid
wait $tracer 2> /dev/null

[ $status -eq 0 ] && echo success
exit $status
