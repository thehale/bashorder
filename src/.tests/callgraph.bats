#!/usr/bin/env bats
# Copyright (c) Joseph Hale, 2026
# SPDX-License-Identifier: MPL-2.0

setup() {
	REPO="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
	BASH_BIN="$(command -v bash)"

	cd "${BATS_TEST_TMPDIR:?}"
}

callgraph() {
	cat >script
	run "$REPO/src/bashorder" callgraph script
}

# Run with nothing on PATH, so the dependency check has nothing to find. bash
# itself is called by absolute path, since PATH can no longer resolve it.
without_tools() {
	mkdir empty
	run env PATH="$PWD/empty" "$BASH_BIN" "$REPO/src/bashorder" callgraph "$@"
}

@test "starts at the entry point and follows what it calls" {
	callgraph <<-'EOF'
		#!/usr/bin/env bash

		main() {
			work
		}

		work() {
			:
		}

		main "$@"
	EOF

	[ "$status" -eq 0 ]
	[ "$output" = "$(printf 'main\nwork')" ]
}

@test "reaches a caller's calls in the order it makes them" {
	callgraph <<-'EOF'
		#!/usr/bin/env bash

		main() {
			second
			first
		}

		first() {
			:
		}

		second() {
			:
		}

		main "$@"
	EOF

	[ "$output" = "$(printf 'main\nsecond\nfirst')" ]
}

@test "follows the graph depth first" {
	callgraph <<-'EOF'
		#!/usr/bin/env bash

		main() {
			outer
			last
		}

		outer() {
			inner
		}

		inner() {
			:
		}

		last() {
			:
		}

		main "$@"
	EOF

	[ "$output" = "$(printf 'main\nouter\ninner\nlast')" ]
}

@test "puts a trap handler last among its caller's calls" {
	callgraph <<-'EOF'
		#!/usr/bin/env bash

		main() {
			trap cleanup EXIT
			work
		}

		work() {
			:
		}

		cleanup() {
			:
		}

		main "$@"
	EOF

	[ "$output" = "$(printf 'main\nwork\ncleanup')" ]
}

@test "counts a quoted trap handler as a call" {
	callgraph <<-'EOF'
		#!/usr/bin/env bash

		main() {
			trap 'cleanup "$temp"' EXIT
			work
		}

		work() {
			:
		}

		cleanup() {
			:
		}

		main "$@"
	EOF

	[ "$output" = "$(printf 'main\nwork\ncleanup')" ]
}

@test "finds a call nested inside a conditional" {
	callgraph <<-'EOF'
		#!/usr/bin/env bash

		main() {
			if true; then
				work
			fi
		}

		work() {
			:
		}

		main "$@"
	EOF

	[ "$output" = "$(printf 'main\nwork')" ]
}

@test "counts a call to something the file does not define as no call at all" {
	callgraph <<-'EOF'
		#!/usr/bin/env bash

		main() {
			printf '%s\n' hello
			work
		}

		work() {
			:
		}

		main "$@"
	EOF

	[ "$output" = "$(printf 'main\nwork')" ]
}

@test "reports recursion as no call to itself" {
	callgraph <<-'EOF'
		#!/usr/bin/env bash

		main() {
			main
		}

		main "$@"
	EOF

	[ "$output" = "$(printf 'main')" ]
}

@test "takes the entry point from the call at the bottom, not the first definition" {
	callgraph <<-'EOF'
		#!/usr/bin/env bash

		helper() {
			:
		}

		start() {
			helper
		}

		start "$@"
	EOF

	[ "$output" = "$(printf 'start\nhelper')" ]
}

@test "does not mistake a name in a comment or a string for a call" {
	callgraph <<-'EOF'
		#!/usr/bin/env bash

		main() {
			# work is not called here
			echo "work"
		}

		work() {
			:
		}

		main "$@"
	EOF

	[ "$output" = "$(printf 'main')" ]
}

@test "reads the function keyword form" {
	callgraph <<-'EOF'
		#!/usr/bin/env bash

		function main() {
			work
		}

		function work() {
			:
		}

		main "$@"
	EOF

	[ "$output" = "$(printf 'main\nwork')" ]
}

@test "omits a function nothing reaches" {
	callgraph <<-'EOF'
		#!/usr/bin/env bash

		main() {
			work
		}

		work() {
			:
		}

		orphan() {
			:
		}

		main "$@"
	EOF

	[ "$output" = "$(printf 'main\nwork')" ]
}

@test "prints nothing for a file that defines no functions" {
	callgraph <<-'EOF'
		#!/usr/bin/env bash

		echo hello
	EOF

	[ "$status" -eq 0 ]
	[ "$output" = '' ]
}

@test "names the tool it needs when it is missing" {
	echo 'main() { :; }' >script
	without_tools script

	[ "$status" -eq 1 ]
	[ "$output" = 'bashorder needs shfmt on PATH' ]
}

@test "treats every function as a root when the file hands control to nothing" {
	callgraph <<-'EOF'
		#!/usr/bin/env bash

		green() {
			:
		}

		red() {
			:
		}
	EOF

	[ "$output" = "$(printf 'green\nred')" ]
}
