#!/usr/bin/env bats
# Copyright (c) Joseph Hale, 2026
# SPDX-License-Identifier: MPL-2.0
#
# Every test here drives bin/publish into one of its refusals. None of them may
# satisfy all of the guards at once, because the next thing the script does is
# cut a real release.

setup() {
	REPO="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"

	cd "${BATS_TEST_TMPDIR:?}"

	git init --quiet --initial-branch main .
	git config user.email publish@example.com
	git config user.name "Publish Test"
	git remote add origin "$PWD"
	echo hi >file
	git add file
	git commit --quiet --message "Add a file"
}

@test "refuses a branch other than main" {
	command -v gh >/dev/null || skip "needs gh on PATH"
	git switch --quiet -c topic

	run "$REPO/bin/publish"

	[ "$status" -eq 1 ]
	[ "$output" = 'publish needs main checked out, not topic' ]
}

@test "refuses a working tree with something to commit" {
	command -v gh >/dev/null || skip "needs gh on PATH"
	echo changed >file

	run "$REPO/bin/publish"

	[ "$status" -eq 1 ]
	[ "$output" = 'publish needs a working tree with nothing to commit' ]
}

@test "refuses a HEAD with no tag on it" {
	command -v gh >/dev/null || skip "needs gh on PATH"

	run "$REPO/bin/publish"

	[ "$status" -eq 1 ]
	[ "$output" = 'publish needs HEAD tagged with a version, like v1.2.3' ]
}

@test "refuses a tag that is not a version" {
	command -v gh >/dev/null || skip "needs gh on PATH"
	git tag release-candidate

	run "$REPO/bin/publish"

	[ "$status" -eq 1 ]
	[ "$output" = 'publish needs HEAD tagged with a version, like v1.2.3' ]
}

@test "refuses a version tag that is not on HEAD" {
	command -v gh >/dev/null || skip "needs gh on PATH"
	git tag v1.0.0
	echo more >second
	git add second
	git commit --quiet --message "Add another file"

	run "$REPO/bin/publish"

	[ "$status" -eq 1 ]
	[ "$output" = 'publish needs HEAD tagged with a version, like v1.2.3' ]
}

@test "refuses a main that origin does not have" {
	command -v gh >/dev/null || skip "needs gh on PATH"
	behind="$BATS_FILE_TMPDIR/behind.git"
	git init --quiet --bare "$behind"
	git -C "$behind" fetch --quiet "$PWD" main:main
	git remote set-url origin "$behind"

	echo more >second
	git add second
	git commit --quiet --message "Add another file"
	git tag v1.0.0

	run "$REPO/bin/publish"

	[ "$status" -eq 1 ]
	[ "$output" = 'publish needs main up to date with origin/main' ]
}

@test "refuses an origin it cannot reach" {
	command -v gh >/dev/null || skip "needs gh on PATH"
	git tag v1.0.0
	git remote set-url origin "$BATS_TEST_TMPDIR/absent.git"

	run "$REPO/bin/publish"

	[ "$status" -eq 1 ]
	[ "$output" = 'publish cannot reach origin' ]
}

@test "refuses an origin that is not on GitHub" {
	command -v gh >/dev/null || skip "needs gh on PATH"
	git tag v1.0.0

	run "$REPO/bin/publish"

	[ "$status" -eq 1 ]
	[ "$output" = "publish cannot read a GitHub repository out of $PWD" ]
}
