#!/usr/bin/env bash
# Tests du garde-fou : bash scripts/lib/guard_test.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib/guard.sh
source "${here}/guard.sh"

fail=0

expect_ok() {
  if assert_lab_target "$1" 2>/dev/null; then
    echo "ok   accepté : $1"
  else
    echo "FAIL devrait être accepté : $1"
    fail=1
  fi
}

expect_refused() {
  if assert_lab_target "$1" 2>/dev/null; then
    echo "FAIL devrait être refusé : $1"
    fail=1
  else
    echo "ok   refusé  : $1"
  fi
}

expect_ok localhost
expect_ok 127.0.0.1
expect_ok 10.0.0.5
expect_ok 192.168.56.10
expect_ok 172.16.0.1
expect_ok 172.31.255.254

expect_refused ""
expect_refused 8.8.8.8
expect_refused 172.15.0.1
expect_refused 172.32.0.1
expect_refused 192.169.1.1
expect_refused 192.0.2.10
expect_refused 256.1.1.1
expect_refused 10.0.0
expect_refused example.com
expect_refused "10.0.0.1; rm -rf /"

exit "$fail"
