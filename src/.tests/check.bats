#!/usr/bin/env bats
# Copyright (c) Joseph Hale, 2026
# SPDX-License-Identifier: MPL-2.0

setup() {
	REPO="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"

	cd "${BATS_TEST_TMPDIR:?}"
}

check() {
	cat >script
	run bash -c "printf 'script\n' | '$REPO/src/bashorder' check"
}

@test "accepts functions defined in the order they are called" {
	check <<-'EOF'
		#!/usr/bin/env bash

		main() {
			first
			second
		}

		first() {
			:
		}

		second() {
			:
		}

		main "$@"
	EOF

	[ "$status" -eq 0 ]
	[ "$output" = '' ]
}

@test "rejects a function defined before one called ahead of it" {
	check <<-'EOF'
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
	EOF

	[ "$status" -eq 1 ]
	[ "$output" = "$(printf -- '--- script: definition order\n+++ script: call graph order (expected)\n@@ -1,3 +1,3 @@\n main\n-second\n first\n+second')" ]
}

@test "accepts a graph followed depth first" {
	check <<-'EOF'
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

	[ "$status" -eq 0 ]
}

@test "orders a trap handler last among its caller's calls" {
	check <<-'EOF'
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

	[ "$status" -eq 0 ]
}

@test "rejects a trap handler defined ahead of the work it cleans up after" {
	check <<-'EOF'
		#!/usr/bin/env bash

		main() {
			trap cleanup EXIT
			work
		}

		cleanup() {
			:
		}

		work() {
			:
		}

		main "$@"
	EOF

	[ "$status" -eq 1 ]
	[ "$output" = "$(printf -- '--- script: definition order\n+++ script: call graph order (expected)\n@@ -1,3 +1,3 @@\n main\n-cleanup\n work\n+cleanup')" ]
}

@test "counts a quoted trap handler as a call" {
	check <<-'EOF'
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

	[ "$status" -eq 0 ]
}

@test "takes the entry point from the call at the bottom, not the first definition" {
	check <<-'EOF'
		#!/usr/bin/env bash

		start() {
			helper
		}

		helper() {
			:
		}

		start "$@"
	EOF

	[ "$status" -eq 0 ]
}

@test "reports a function nothing calls as dead code" {
	check <<-'EOF'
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

	[ "$status" -eq 1 ]
	[ "$output" = "$(printf -- '--- script: definition order\n+++ script: call graph order (expected)\n@@ -1,3 +1,2 @@\n main\n work\n-orphan')" ]
}

@test "does not mistake a name in a comment or a string for a call" {
	check <<-'EOF'
		#!/usr/bin/env bash

		main() {
			# work is not called here
			echo "work"
		}

		main "$@"
	EOF

	[ "$status" -eq 0 ]
}

@test "reads the function keyword form" {
	check <<-'EOF'
		#!/usr/bin/env bash

		function main() {
			work
		}

		function work() {
			:
		}

		main "$@"
	EOF

	[ "$status" -eq 0 ]
}

@test "accepts a file that defines no functions" {
	check <<-'EOF'
		#!/usr/bin/env bash

		echo hello
	EOF

	[ "$status" -eq 0 ]
	[ "$output" = '' ]
}

@test "reports every file it is given" {
	cat >first <<-'EOF'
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
	cp first second

	run bash -c "printf 'first\nsecond\n' | '$REPO/src/bashorder' check"

	[ "$status" -eq 1 ]
	[ "$output" = "$(printf -- '--- first: definition order\n+++ first: call graph order (expected)\n@@ -1,3 +1,3 @@\n main\n-first\n second\n+first\n--- second: definition order\n+++ second: call graph order (expected)\n@@ -1,3 +1,3 @@\n main\n-first\n second\n+first')" ]
}

@test "accepts empty stdin" {
	run bash -c "printf '' | '$REPO/src/bashorder' check"

	[ "$status" -eq 0 ]
	[ "$output" = '' ]
}

@test "accepts a sourced library, whose functions its callers reach" {
	check <<-'EOF'
		#!/usr/bin/env bash

		green() {
			:
		}

		red() {
			:
		}
	EOF

	[ "$status" -eq 0 ]
	[ "$output" = '' ]
}

@test "--fix reorders the definitions to match the call graph" {
	cat >script <<-'EOF'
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
	EOF

	run bash -c "printf 'script\n' | '$REPO/src/bashorder' check --fix"

	[ "$status" -eq 0 ]
	[ "$output" = 'script: reordered' ]
	[ "$(cat script)" = "$(
		cat <<-'EOF'
			#!/usr/bin/env bash

			main() {
				first
				second
			}

			first() {
				:
			}

			second() {
				:
			}

			main "$@"
		EOF
	)" ]
}

@test "--fix carries a function's doc comment along with it" {
	cat >script <<-'EOF'
		#!/usr/bin/env bash

		main() {
			first
			second
		}

		# Second does the second thing.
		second() {
			:
		}

		first() {
			:
		}

		main "$@"
	EOF

	run bash -c "printf 'script\n' | '$REPO/src/bashorder' check --fix"

	[ "$status" -eq 0 ]
	[ "$(cat script)" = "$(
		cat <<-'EOF'
			#!/usr/bin/env bash

			main() {
				first
				second
			}

			first() {
				:
			}

			# Second does the second thing.
			second() {
				:
			}

			main "$@"
		EOF
	)" ]
}

@test "--fix leaves the shebang where it is" {
	cat >script <<-'EOF'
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
	EOF

	run bash -c "printf 'script\n' | '$REPO/src/bashorder' check --fix"

	[ "$(head -1 script)" = '#!/usr/bin/env bash' ]
}

@test "--fix keeps the file executable" {
	cat >script <<-'EOF'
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
	EOF
	chmod +x script

	run bash -c "printf 'script\n' | '$REPO/src/bashorder' check --fix"

	[ -x script ]
}

@test "--fix refuses a file with a function nothing reaches" {
	cat >script <<-'EOF'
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
	cp script expected

	run bash -c "printf 'script\n' | '$REPO/src/bashorder' check --fix"

	[ "$status" -eq 1 ]
	[ "$output" = 'script: not reordered, the call graph does not reach every function' ]
	run diff script expected
	[ "$status" -eq 0 ]
}

@test "--fix refuses a file with a statement between the functions" {
	cat >script <<-'EOF'
		#!/usr/bin/env bash

		main() {
			first
			second
		}

		second() {
			:
		}

		readonly LIMIT=5

		first() {
			:
		}

		main "$@"
	EOF
	cp script expected

	run bash -c "printf 'script\n' | '$REPO/src/bashorder' check --fix"

	[ "$status" -eq 1 ]
	[ "$output" = 'script: not reordered, a statement sits between the functions' ]
	run diff script expected
	[ "$status" -eq 0 ]
}

@test "--fix leaves an already ordered file alone" {
	cat >script <<-'EOF'
		#!/usr/bin/env bash

		main() {
			work
		}

		work() {
			:
		}

		main "$@"
	EOF
	cp script expected

	run bash -c "printf 'script\n' | '$REPO/src/bashorder' check --fix"

	[ "$status" -eq 0 ]
	[ "$output" = '' ]
	run diff script expected
	[ "$status" -eq 0 ]
}
