"""Guards the age of the bundled time zone data (it ships inside `pytz`).

British Columbia stops changing clocks in November 2026 and stays on UTC-7.
pytz releases that predate the change put births there an hour off, which moves
the Lagna. If this fails, raise the `pytz` pin in requirements.txt.
"""

from __future__ import annotations

from calculator import compute_chart


def _vancouver(year: int, month: int, day: int) -> dict:
    return compute_chart(year, month, day, 8, 55, 49.28, -123.12, "America/Vancouver")


def test_vancouver_winter_2026_stays_on_utc_minus_7():
    chart = _vancouver(2026, 12, 15)
    assert chart["birth"]["local_time"] == "2026-12-15T08:55:00-07:00"
    assert chart["birth"]["utc_time"] == "2026-12-15T15:55:00+00:00"
    assert chart["ascendant"]["sign"] == "Scorpio"


def test_vancouver_earlier_winters_keep_utc_minus_8():
    assert _vancouver(2025, 12, 15)["birth"]["local_time"].endswith("-08:00")
