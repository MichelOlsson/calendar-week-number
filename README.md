# calendar-week-number

Computes ISO 8601 week numbers and week-years from a date, using only bash builtins and coreutils.

## Usage

Source the script and call the exported functions:

```bash
source calendar_week_number.sh

week_number 2024-01-01   # prints: 1
week_year   2024-01-01   # prints: 2024
week_info   2024-12-30   # prints: 1 2025

is_valid_date 2023-02-29 # returns non-zero (invalid)
```

All functions return 0 on success and non-zero on invalid input, printing an error to stderr.

## Why

GNU `date` can print `%V` and `%G`, but BSD/macOS `date` cannot, and shell arithmetic on dates is easy to get wrong around year boundaries. This library implements the ISO 8601 week algorithm directly so the result is the same on any system with bash and coreutils.

The trade-off: we accept only `YYYY-MM-DD` and reject everything else. Accepting slashes or two-digit years would require guessing the user's intent, and the ISO algorithm has no room for that ambiguity.

## The awkward edge

The ISO week-year is not always the calendar year. `2024-12-30` is in ISO week 1 of 2025; `2023-01-01` is in ISO week 52 of 2022. If you are grouping by week, group by `week_year`, not by the date's calendar year, or you will split weeks across year buckets.
