#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
clang++ -target wasm32-unknown-unknown -nostdlib -O3 -mbulk-memory -ffreestanding -fno-exceptions -fno-rtti -std=c++17 -Wno-c++11-narrowing -c winter.cpp -o "$tmp/scene.o"
zig wasm-ld --no-entry --export=build --export=camera --strip-all --allow-undefined "$tmp/scene.o" -o ../scene.wasm
