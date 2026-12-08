#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
python3 tests/test_phonepad.py
out=$(mktemp)
cc -Wall -Wno-unused-variable -Wno-unused-function -Wno-unused-const-variable \
    -DPYBRICKS_PY_IODEVICES=1 -DPYBRICKS_PY_IODEVICES_PHONEPAD=1 \
    -Itests/stubs -o "$out" tests/test_protocol.c
"$out"
rm -f "$out"
