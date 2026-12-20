#!/bin/zsh
set -eu
cd "${0:A:h}"
mkdir -p .build
xcrun swiftc -warnings-as-errors -j4 -D TESTS -target "$(uname -m)-apple-macosx14.0" Sources/*.swift Tests/*.swift -o .build/LockyTests
.build/LockyTests --test "$@"
