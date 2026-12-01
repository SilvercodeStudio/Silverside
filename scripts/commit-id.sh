#!/bin/sh
# Prints the Git commit that the working tree is at, abbreviated, with "-dirty" when the tree
# has changes that are not committed (new files too). Prints nothing outside a Git checkout.
# The app's build (a script phase) and the Makefile's CLI builds record it; see SilversideVersion.
# make dist uses it to refuse a tree with changes.
#
# SilversideKit/Package.resolved does not count: Xcode adds the app's Sparkle pin to it when it
# resolves the workspace's packages, as an archive does, and swift build and swift test take
# it out again. Counted, it made a clean archive "-dirty" (0.9.10's test build).
cd "$(dirname "$0")/.." || exit 0
commit=$(git rev-parse --short HEAD 2>/dev/null) || exit 0
[ -z "$(git status --porcelain -- . ':(exclude)SilversideKit/Package.resolved' 2>/dev/null)" ] ||
    commit="$commit-dirty"
printf '%s\n' "$commit"
