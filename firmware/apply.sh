#!/bin/sh
# Applies PhonePad on top of a clean pybricks-micropython checkout.
# Usage: firmware/apply.sh <path to pybricks-micropython>
set -eu
here=$(cd "$(dirname "$0")" && pwd)
target=${1:?usage: apply.sh <pybricks-micropython directory>}
git -C "$target" apply "$here/phonepad.patch"
cp -R "$here/overlay/." "$target/"
