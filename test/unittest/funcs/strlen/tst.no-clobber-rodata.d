/*
 * Oracle Linux DTrace.
 * Copyright (c) 2026, Oracle and/or its affiliates. All rights reserved.
 * Licensed under the Universal Permissive License v 1.0 as shown at
 * http://oss.oracle.com/licenses/upl.
 */

/*
 * ASSERTION: strlen() does not overwrite the read-only data.
 *
 * SECTION: Actions and Subroutines/strlen()
 */

#pragma D option quiet
#pragma D option strsize=32

BEGIN
{
	this->ip6 = (struct in6_addr *)alloca(sizeof(struct in6_addr));
	this->ip6->in6_u.u6_addr32[0] = 0;
	this->ip6->in6_u.u6_addr32[1] = 0;
	this->ip6->in6_u.u6_addr32[2] = 0;
	this->ip6->in6_u.u6_addr32[3] = 0;
	this->ip6->in6_u.u6_addr8[15] = 1;

	/* Longer than strsize: strlen() copies as much as it can. */
	printf("%d\n", strlen("0123456789012345678901234567890123456789"));

	/* inet_ntoa6() uses a table in the read-only data. */
	printf("%s\n", inet_ntoa6(this->ip6));
	exit(0);
}

ERROR
{
	exit(1);
}
