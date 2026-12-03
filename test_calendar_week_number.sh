#!/usr/bin/env bash
# Tests for calendar_week_number.sh. Run with: bash test_calendar_week_number.sh
#
# We source the library and call its functions directly. No external tools
# beyond coreutils+bash builtins are used.

set -euo pipefail

# shellcheck source=calendar_week_number.sh
source "$(dirname "$0")/calendar_week_number.sh"

failures=0
plan=0

assert_eq() {
  local expected="$1" actual="$2" msg="${3:-}"
  plan=$((plan + 1))
  if [[ "$expected" == "$actual" ]]; then
    echo "ok $plan - $msg"
  else
    echo "not ok $plan - $msg"
    echo "  expected: [$expected]"
    echo "  actual:   [$actual]"
    failures=$((failures + 1))
  fi
}

assert_fail() {
  local msg="${1:-}"
  shift
  plan=$((plan + 1))
  if "$@" >/dev/null 2>&1; then
    echo "not ok $plan - $msg"
    echo "  expected failure, got success"
    failures=$((failures + 1))
  else
    echo "ok $plan - $msg"
  fi
}

# --- validation ---
assert_eq 0 "$(is_valid_date 2024-02-29 && echo 0 || echo 1)" "2024-02-29 is valid (leap year)"
assert_eq 1 "$(is_valid_date 2023-02-29 && echo 0 || echo 1)" "2023-02-29 is invalid (non-leap)"
assert_eq 1 "$(is_valid_date 2024-13-01 && echo 0 || echo 1)" "month 13 invalid"
assert_eq 1 "$(is_valid_date 2024-00-01 && echo 0 || echo 1)" "month 00 invalid"
assert_eq 1 "$(is_valid_date 2024-01-00 && echo 0 || echo 1)" "day 00 invalid"
assert_eq 1 "$(is_valid_date 2024-04-31 && echo 0 || echo 1)" "April 31 invalid"
assert_eq 1 "$(is_valid_date "2024/01/01" && echo 0 || echo 1)" "slash format invalid"
assert_eq 1 "$(is_valid_date "2024-1-1" && echo 0 || echo 1)" "unpadded format invalid"

# --- basic week numbers ---
# 2024-01-01 is a Monday, so it is week 1 of 2024.
assert_eq 1 "$(week_number 2024-01-01)" "2024-01-01 is week 1"
assert_eq 2024 "$(week_year 2024-01-01)" "2024-01-01 is week-year 2024"

# 2024-12-30 is a Monday; ISO week 1 of 2025.
assert_eq 1 "$(week_number 2024-12-30)" "2024-12-30 is week 1 of 2025"
assert_eq 2025 "$(week_year 2024-12-30)" "2024-12-30 is week-year 2025"

# 2023-01-01 is a Sunday; ISO week 52 of 2022.
assert_eq 52 "$(week_number 2023-01-01)" "2023-01-01 is week 52 of 2022"
assert_eq 2022 "$(week_year 2023-01-01)" "2023-01-01 is week-year 2022"

# 2026-01-01 is a Thursday; ISO week 1 of 2026.
assert_eq 1 "$(week_number 2026-01-01)" "2026-01-01 is week 1 of 2026"
assert_eq 2026 "$(week_year 2026-01-01)" "2026-01-01 is week-year 2026"

# 2021-01-01 is a Friday; ISO week 53 of 2020.
assert_eq 53 "$(week_number 2021-01-01)" "2021-01-01 is week 53 of 2020"
assert_eq 2020 "$(week_year 2021-01-01)" "2021-01-01 is week-year 2020"

# 2020-12-31 is a Thursday; week 53 of 2020.
assert_eq 53 "$(week_number 2020-12-31)" "2020-12-31 is week 53"
assert_eq 2020 "$(week_year 2020-12-31)" "2020-12-31 is week-year 2020"

# 2019-12-30 is a Monday; week 1 of 2020.
assert_eq 1 "$(week_number 2019-12-30)" "2019-12-30 is week 1 of 2020"
assert_eq 2020 "$(week_year 2019-12-30)" "2019-12-30 is week-year 2020"

# --- mid-year sanity ---
assert_eq 26 "$(week_number 2024-06-27)" "2024-06-27 is week 26"
assert_eq 2024 "$(week_year 2024-06-27)" "2024-06-27 is week-year 2024"

# --- week_info ---
assert_eq "1 2024" "$(week_info 2024-01-01)" "week_info 2024-01-01"
assert_eq "1 2025" "$(week_info 2024-12-30)" "week_info 2024-12-30"
assert_eq "52 2022" "$(week_info 2023-01-01)" "week_info 2023-01-01"

# --- error handling ---
assert_fail "week_number rejects invalid" week_number 2023-02-29
assert_fail "week_year rejects invalid" week_year 2023-02-29
assert_fail "week_info rejects invalid" week_info 2023-02-29
assert_fail "week_number rejects malformed" week_number "not-a-date"

# --- century leap rule ---
assert_eq 0 "$(is_valid_date 2000-02-29 && echo 0 || echo 1)" "2000-02-29 valid (divisible by 400)"
assert_eq 1 "$(is_valid_date 1900-02-29 && echo 0 || echo 1)" "1900-02-29 invalid (divisible by 100 not 400)"

# --- edge: 2015-12-28 is Monday, week 53 of 2015 ---
assert_eq 53 "$(week_number 2015-12-28)" "2015-12-28 is week 53"
assert_eq 2015 "$(week_year 2015-12-28)" "2015-12-28 is week-year 2015"

# --- edge: 2016-01-03 is Sunday, week 53 of 2015 ---
assert_eq 53 "$(week_number 2016-01-03)" "2016-01-03 is week 53 of 2015"
assert_eq 2015 "$(week_year 2016-01-03)" "2016-01-03 is week-year 2015"

# --- edge: 2016-01-04 is Monday, week 1 of 2016 ---
assert_eq 1 "$(week_number 2016-01-04)" "2016-01-04 is week 1 of 2016"
assert_eq 2016 "$(week_year 2016-01-04)" "2016-01-04 is week-year 2016"

if (( failures > 0 )); then
  echo "# $failures of $plan tests failed"
  exit 1
fi
echo "# all $plan tests passed"
exit 0
