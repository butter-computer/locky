#!/bin/zsh
set -eu
cd "${0:A:h}"
mkdir -p .build
xcrun clang -Wall -Wextra -Werror Tests/WatchdogTiming.c -o .build/WatchdogTiming
.build/WatchdogTiming
flags=()
if [[ "${1:-}" == --profile ]]; then flags+=(-O); fi
xcrun swiftc "${flags[@]}" -warnings-as-errors -j4 -D TESTS -target "$(uname -m)-apple-macosx14.0" Sources/*.swift Tests/*.swift -o .build/WittyTests
.build/WittyTests --test "$@"
