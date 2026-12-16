#!/usr/bin/env bats
# Copyright (c) 2026 Joseph Hale
# SPDX-License-Identifier: MPL-2.0

setup() {
	REPO="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"

	cd "${BATS_TEST_TMPDIR:?}"
	cat >script <<-'SCRIPT'
		#!/usr/bin/env bash

		main() {
			first
			second
		}

		second() {
			:
		}

		first() {
			:
		}

		main "$@"
	SCRIPT
}

run_on_terminal() {
	run script --quiet --return --command "$1" /dev/null </dev/null
}

@test "points a terminal to bashful and leaves stdout as it was" {
	run_on_terminal "'$REPO/src/bashorder' callgraph script >stdout"

	[ "$status" -eq 0 ]
	[[ "$output" == *'bashorder is retired. Use `bashful order` from https://github.com/thehale/bashful instead.'* ]]
	[ "$(cat stdout)" = "$(printf 'main\nfirst\nsecond')" ]
}

@test "points a terminal to bashful and leaves the exit status as it was" {
	run_on_terminal "printf 'script\n' | '$REPO/src/bashorder' check >stdout"

	[ "$status" -eq 1 ]
	[[ "$output" == *'bashorder is retired.'* ]]
	[ "$(cat stdout)" = '' ]
}

@test "says nothing of bashful when stderr is not a terminal" {
	run "$REPO/src/bashorder" callgraph script

	[ "$status" -eq 0 ]
	[ "$output" = "$(printf 'main\nfirst\nsecond')" ]
}
