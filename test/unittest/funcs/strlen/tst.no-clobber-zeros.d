/*
 * Oracle Linux DTrace.
 * Copyright (c) 2026, Oracle and/or its affiliates. All rights reserved.
 * Licensed under the Universal Permissive License v 1.0 as shown at
 * http://oss.oracle.com/licenses/upl.
 */

/*
 * ASSERTION: strlen() does not overwrite the block of zeros that tuple
 *	      keys and new aggregations are initialized from.
 *
 * SECTION: Actions and Subroutines/strlen()
 */

#pragma D option quiet
#pragma D option strsize=32

BEGIN
{
	a["k"] = 1;
	@s["k"] = sum(1);

	/* Longer than strsize: strlen() copies as much as it can. */
	printf("%d\n", strlen("0123456789012345678901234567890123456789"));

	/* The same keys must find the same elements as before. */
	printf("%d\n", a["k"]);
	@s["k"] = sum(1);

	/* A new aggregation must start from zero. */
	@c = count();

	exit(0);
}

END
{
	printa("%s %@d\n", @s);
	printa("%@d\n", @c);
}

ERROR
{
	exit(1);
}
