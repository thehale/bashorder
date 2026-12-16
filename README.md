<!--
Copyright (c) 2026 Joseph Hale
SPDX-License-Identifier: MPL-2.0
-->

<div align="center">

# bashorder

Check that Bash files define their functions in call graph order.

<!-- BADGES -->
[![License: MPL-2.0](https://badgen.net/github/license/thehale/bashorder)](https://github.com/thehale/bashorder/blob/main/LICENSE)
[![Sponsor thehale on GitHub](https://badgen.net/badge/icon/Sponsor/pink?icon=github&label)](https://github.com/sponsors/thehale)
[![Joseph Hale's software engineering blog](https://jhale.dev/badges/website.svg)](https://jhale.dev)
[![Follow Joseph Hale on LinkedIn](https://jhale.dev/badges/follow.svg)](https://www.linkedin.com/comm/mynetwork/discovery-see-all?usecase=PEOPLE_FOLLOWS&followMember=thehale)
</div>

> [!IMPORTANT]
> bashorder is retired. [bashful](https://github.com/thehale/bashful)
> replaces it as a single binary that needs neither `shfmt` nor `jq`, and
> adds the `shebang` and `portable` checks. Existing releases stay
> available.
>
> - `bashorder check` is `bashful order`, which also reads paths on stdin.
> - `bashorder check --fix` is `bashful order --fix`.
> - `bashorder callgraph <file>` is `bashful order callgraph <file>`.
> - `bashorder definitions <file>` is `bashful order definitions <file>`.
>
> bashful prints the diff on stdout rather than stderr, and exits 5 rather
> than 1 when it cannot read a file or `--fix` refuses one.

```bash
main() {
  greet
  farewell
}

farewell() { echo "bye"; }  # error: `main` calls `greet` first
greet() { echo "hi"; }
```

## Quickstart

### Installation

Use mise

```bash
mise use github:thehale/bashorder
```

Or drop it somewhere on your `PATH`:

```bash
curl -o ~/.local/bin/bashorder \
  https://raw.githubusercontent.com/thehale/bashorder/main/src/bashorder

chmod +x ~/.local/bin/bashorder
```

### Usage

Just pipe over a list of bash files.

```bash
git ls-files '*.sh' | bashorder check
```

<sub>Requires `shfmt` and `jq`.</sub>

`check --fix` rewrites the files instead of reporting on them, moving each
function to where the graph reaches it and carrying its doc comment along. It
refuses a file the graph does not reach every function of, and one with a
statement sitting between the functions.

```bash
git ls-files '*.sh' | bashorder check --fix
```

`callgraph` and `definitions` print one function name per line, and are worth
reading on their own when a diff is surprising:

```console
$ bashorder callgraph example.sh
main
greet
farewell

$ bashorder definitions example.sh
main
farewell
greet
```

## Development

```bash
bin/setup  # Install the tools
bin/ci     # Run the checks
bin/ci --fix  # Fix what can be fixed automatically
```

`bin/package` builds the release archive.

## License

Copyright (c) 2026 Joseph Hale, All Rights Reserved

Provided under the terms of the [Mozilla Public License, version 2.0](./LICENSE)

<details>

<summary><b>What does the MPL-2.0 license allow/require?</b></summary>

### TL;DR

You can use files from this project in both open source and proprietary
applications, provided you include the above attribution. However, if
you modify any code in this project, or copy blocks of it into your own
code, you must publicly share the resulting files (note, not your whole
program) under the MPL-2.0. The best way to do this is via a Pull
Request back into this project.

If you have any other questions, you may also find Mozilla's [official
FAQ](https://www.mozilla.org/en-US/MPL/2.0/FAQ/) for the MPL-2.0 license
insightful.

If you dislike this license, you can contact me about negotiating a paid
contract with different terms.

**Disclaimer:** This TL;DR is just a summary. All legal questions
regarding usage of this project must be handled according to the
official terms specified in the `LICENSE` file.

### Why the MPL-2.0 license?

I believe that an open-source software license should ensure that code
can be used everywhere.

Strict copyleft licenses, like the GPL family of licenses, fail to
fulfill that vision because they only permit code to be used in other
GPL-licensed projects. Permissive licenses, like the MIT and Apache
licenses, allow code to be used everywhere but fail to prevent
proprietary or GPL-licensed projects from limiting access to any
improvements they make.

In contrast, the MPL-2.0 license allows code to be used in any software
project, while ensuring that any improvements remain available for
everyone.

</details>
