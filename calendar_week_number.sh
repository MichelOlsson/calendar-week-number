#!/usr/bin/env bash
# calendar_week_number.sh -- ISO 8601 week number and week-year calculator.
#
# Why this exists: GNU date's %V and %G are convenient but not portable to
# BSD/macOS, and shell arithmetic on dates is error-prone around year
# boundaries. This library implements the ISO 8601 week algorithm directly
# using only bash builtins and coreutils, so it works anywhere bash does.
#
# Exported functions (source this file, do not execute it):
#   week_number  YYYY-MM-DD  -> prints week number (1..53)
#   week_year    YYYY-MM-DD  -> prints the ISO week-year
#   week_info    YYYY-MM-DD  -> prints "WEEK_NUMBER WEEK_YEAR"
#   is_valid_date YYYY-MM-DD -> exit 0 if valid, 1 otherwise
#
# All functions return 0 on success and non-zero on invalid input.

set -euo pipefail

# Days in month for a given year/month. Month is 1..12.
_days_in_month() {
  local y="$1" m="$2"
  case "$m" in
    1|3|5|7|8|10|12) echo 31 ;;
    4|6|9|11)       echo 30 ;;
    2)
      # Gregorian leap year rule.
      if (( (y % 4 == 0 && y % 100 != 0) || y % 400 == 0 )); then
        echo 29
      else
        echo 28
      fi
      ;;
    *) return 1 ;;
  esac
}

# Validate a YYYY-MM-DD string. We deliberately do not accept other formats:
# the brief asks for a date, and accepting ambiguity (slashes, two-digit
# years) would make the library's behaviour hard to reason about.
is_valid_date() {
  local d="$1"
  if [[ ! "$d" =~ ^([0-9]{4})-([0-9]{2})-([0-9]{2})$ ]]; then
    return 1
  fi
  local y="${BASH_REMATCH[1]}" m="${BASH_REMATCH[2]}" day="${BASH_REMATCH[3]}"
  # Strip leading zeros so arithmetic works and so "00" is rejected.
  local y_i=$((10#$y)) m_i=$((10#$m)) d_i=$((10#$day))
  if (( m_i < 1 || m_i > 12 )); then return 1; fi
  local max
  max=$(_days_in_month "$y_i" "$m_i") || return 1
  if (( d_i < 1 || d_i > max )); then return 1; fi
  return 0
}

# Zeller's congruence, Gregorian. Returns 0=Sunday .. 6=Saturday.
# We use this instead of calling `date` because BSD and GNU `date` disagree
# about -d and about %u, and we need a deterministic, portable result.
_day_of_week() {
  local y="$1" m="$2" d="$3"
  if (( m < 3 )); then
    m=$((m + 12))
    y=$((y - 1))
  fi
  local k=$((y % 100))
  local j=$((y / 100))
  # h = (q + 13(m+1)/5 + K + K/4 + J/4 + 5J) mod 7, with 0=Saturday.
  local h=$(( (d + (13 * (m + 1)) / 5 + k + k / 4 + j / 4 + 5 * j) % 7 ))
  # Convert to 0=Sunday.
  echo $(( (h + 6) % 7 ))
}

# Day of year, 1-based.
_day_of_year() {
  local y="$1" m="$2" d="$3"
  local total=0 i=1 dim
  while (( i < m )); do
    dim=$(_days_in_month "$y" "$i")
    total=$((total + dim))
    i=$((i + 1))
  done
  echo $((total + d))
}

# ISO week-numbering year: the year that contains the Thursday of the
# week containing the given date. This is the definition in ISO 8601.
_iso_week_year() {
  local y="$1" m="$2" d="$3"
  local dow doy
  dow=$(_day_of_week "$y" "$m" "$d")
  doy=$(_day_of_year "$y" "$m" "$d")
  # Weekday index with Monday=1..Sunday=7.
  local iso_dow=$(( dow == 0 ? 7 : dow ))
  # Thursday of this week is doy - iso_dow + 4.
  local thursday_doy=$(( doy - iso_dow + 4 ))
  if (( thursday_doy < 1 )); then
    echo $((y - 1))
  elif (( thursday_doy > 365 )); then
    # Only December 31 of a leap year can push us to 366; but any doy > 365
    # means the Thursday is in the next year.
    local leap=0
    if (( (y % 4 == 0 && y % 100 != 0) || y % 400 == 0 )); then leap=1; fi
    if (( thursday_doy > 365 + leap )); then
      echo $((y + 1))
    else
      echo "$y"
    fi
  else
    echo "$y"
  fi
}

# ISO week number, 1..53.
week_number() {
  local d="$1"
  if ! is_valid_date "$d"; then
    echo "week_number: invalid date: $d" >&2
    return 1
  fi
  local y m day
  y=$((10#${d:0:4}))
  m=$((10#${d:5:2}))
  day=$((10#${d:8:2}))
  local wy
  wy=$(_iso_week_year "$y" "$m" "$day")
  # The week number is the number of Thursdays in the year up to and
  # including the Thursday of the given week.
  local jan1_dow jan1_iso
  jan1_dow=$(_day_of_week "$wy" 1 1)
  jan1_iso=$(( jan1_dow == 0 ? 7 : jan1_dow ))
  # Day-of-year of the Thursday of the week containing Jan 1 of wy.
  local first_thursday_doy=$(( 1 - jan1_iso + 4 ))
  if (( first_thursday_doy < 1 )); then
    first_thursday_doy=$((first_thursday_doy + 7))
  fi
  local doy
  doy=$(_day_of_year "$y" "$m" "$day")
  local dow iso_dow thursday_doy
  dow=$(_day_of_week "$y" "$m" "$day")
  iso_dow=$(( dow == 0 ? 7 : dow ))
  thursday_doy=$(( doy - iso_dow + 4 ))
  # If the Thursday of this week belongs to the previous year, it is week 52
  # or 53 of the previous year. We handle that by using wy's Jan 1.
  if (( wy != y )); then
    # Recompute doy relative to wy.
    if (( wy < y )); then
      # Date is in early January of y, Thursday is in December of wy.
      # The week number is the last week of wy.
      local dec31_dow dec31_iso last_thursday_doy
      dec31_dow=$(_day_of_week "$wy" 12 31)
      dec31_iso=$(( dec31_dow == 0 ? 7 : dec31_dow ))
      last_thursday_doy=$(( 365 - dec31_iso + 4 ))
      # Adjust for leap year: 366 days.
      local leap=0
      if (( (wy % 4 == 0 && wy % 100 != 0) || wy % 400 == 0 )); then leap=1; fi
      if (( leap )); then
        last_thursday_doy=$(( 366 - dec31_iso + 4 ))
      fi
      # Number of Thursdays in wy.
      local jan1_wy_dow jan1_wy_iso first_thu_wy
      jan1_wy_dow=$(_day_of_week "$wy" 1 1)
      jan1_wy_iso=$(( jan1_wy_dow == 0 ? 7 : jan1_wy_dow ))
      first_thu_wy=$(( 1 - jan1_wy_iso + 4 ))
      if (( first_thu_wy < 1 )); then first_thu_wy=$((first_thu_wy + 7)); fi
      echo $(( (last_thursday_doy - first_thu_wy) / 7 + 1 ))
    else
      # Date is in late December of y, Thursday is in January of wy.
      # That is always week 1 of wy.
      echo 1
    fi
  else
    echo $(( (thursday_doy - first_thursday_doy) / 7 + 1 ))
  fi
}

# ISO week-year. This is the year that contains the Thursday of the week.
week_year() {
  local d="$1"
  if ! is_valid_date "$d"; then
    echo "week_year: invalid date: $d" >&2
    return 1
  fi
  local y m day
  y=$((10#${d:0:4}))
  m=$((10#${d:5:2}))
  day=$((10#${d:8:2}))
  _iso_week_year "$y" "$m" "$day"
}

# Convenience: prints "WEEK_NUMBER WEEK_YEAR" on one line.
week_info() {
  local d="$1"
  if ! is_valid_date "$d"; then
    echo "week_info: invalid date: $d" >&2
    return 1
  fi
  local wn wy
  wn=$(week_number "$d")
  wy=$(week_year "$d")
  echo "$wn $wy"
}
