#!/usr/bin/env bats
# Copyright (c) Joseph Hale, 2026
# SPDX-License-Identifier: MPL-2.0

setup() {
	REPO="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
	# Resolved from the repository, where mise.toml pins it. The tests run in a
	# directory mise knows nothing about, so the shim on PATH cannot resolve.
	MINISERVE="$(cd "$REPO" && mise which miniserve)"

	cd "${BATS_TEST_TMPDIR:?}"
}

teardown() {
	if [[ -n "${SERVER:-}" ]]; then
		kill "$SERVER" 2>/dev/null || true
	fi
}

# ubi and the http backend both fetch over http, so a release has to be served
# rather than handed over as a file. Port 0 lets the kernel pick a free one,
# which miniserve then reports.
serve() {
	"$MINISERVE" --port 0 --interfaces 127.0.0.1 "$PWD" >miniserve.log 2>&1 &
	SERVER=$!

	local waited=0
	while ! grep --quiet "Bound to" miniserve.log 2>/dev/null && ((waited < 100)); do
		sleep 0.1
		waited=$((waited + 1))
	done

	PORT="$(sed --quiet 's/^Bound to 127\.0\.0\.1:\([0-9]*\)$/\1/p' miniserve.log)"
}

@test "packages the command, and nothing else" {
	run "$REPO/bin/package" "$PWD"
	[ "$status" -eq 0 ]

	run tar --list --file bashorder.tar.gz
	[ "$output" = 'bashorder' ]
}

@test "mise installs the package, and the installed command works" {
	[[ -x "$MINISERVE" ]] || skip "needs miniserve to serve the package"

	"$REPO/bin/package" "$PWD" >/dev/null
	serve

	: >empty.toml
	cat >mise.toml <<-EOF
		[tools]
		"http:bashorder" = { version = "0.0.1", url = "http://127.0.0.1:$PORT/bashorder.tar.gz" }
	EOF

	export MISE_GLOBAL_CONFIG_FILE="$PWD/empty.toml"
	export MISE_DATA_DIR="$PWD/data"
	export MISE_STATE_DIR="$PWD/state"
	mise trust --quiet .
	mise install

	local installed
	installed="$(mise where 'http:bashorder@0.0.1')"

	[ -x "$installed/bashorder" ]

	cat >fixture <<-'EOF'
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

	run bash -c "printf 'fixture\n' | '$installed/bashorder' check"

	[ "$status" -eq 1 ]
	[ "$output" = "$(printf -- '--- fixture: definition order\n+++ fixture: call graph order (expected)\n@@ -1,3 +1,3 @@\n main\n-first\n second\n+first')" ]
}
