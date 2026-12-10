"""Synthetic Master Sales helper checks, without app imports or database access."""
from __future__ import annotations

import ast
from datetime import date, timedelta
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "dashboards/master_sales/metrics.py"


class ViewError(Exception):
    pass


def split(raw):
    return [part.strip() for part in (raw or "").split("|") if part.strip()]


names = {"_day", "_month", "_quarters", "_year_back", "_last_year", "_week_json", "_filters"}
constants = {"UNITS", "LEVELS", "DIMENSIONS", "WEEK_NO_SQL"}
tree = ast.parse(SOURCE.read_text())
nodes = [node for node in tree.body if
         (isinstance(node, ast.FunctionDef) and node.name in names) or
         (isinstance(node, ast.Assign) and any(isinstance(t, ast.Name) and t.id in constants
                                              for t in node.targets))]
assert {node.name for node in nodes if isinstance(node, ast.FunctionDef)} == names
future = ast.ImportFrom(module="__future__", names=[ast.alias(name="annotations")], level=0)
helpers = {"date": date, "timedelta": timedelta, "ViewError": ViewError, "split": split}
exec(compile(ast.fix_missing_locations(ast.Module(body=[future, *nodes], type_ignores=[])),
             str(SOURCE), "exec"), helpers)


class MemoryContext:
    def __init__(self, twin):
        self.twin = twin
        self.calls = []

    def one(self, query, params):
        self.calls.append((query, params))
        return self.twin


class MasterSalesChecks(unittest.TestCase):
    def test_default_all_time_and_reversed_ranges(self):
        anchor = date(2026, 10, 28)
        week = {"starts": date(2026, 10, 24)}
        default = helpers["_filters"]({}, anchor, week)
        self.assertEqual((default["from"], default["to"]), (week["starts"], anchor))
        self.assertEqual(default["level"], "academic")
        self.assertTrue(default["default_range"])
        self.assertEqual(helpers["_filters"]({}, anchor, None)["from"], week["starts"])
        all_time = helpers["_filters"]({"from": "all"}, anchor, week)
        self.assertIsNone(all_time["from"])
        self.assertIsNone(all_time["to"])
        reversed_range = helpers["_filters"]({"from": "2026-10-28", "to": "2026-10-01",
            "intake_from": "2027-03", "intake_to": "2026-07", "unit": "students"}, anchor, week)
        self.assertEqual((reversed_range["from"], reversed_range["to"]),
                         (date(2026, 10, 1), anchor))
        self.assertEqual(reversed_range["intake"], (202607, 202703))
        self.assertEqual(reversed_range["unit"], "unique")

    def test_invalid_filters_and_quarter_order(self):
        invalid = [{"unit": "x"}, {"from": "2026-01-01"}, {"level": "masters"},
            {"from": "bad", "to": "2026-01-01"}, {"intake_from": "2026-01"},
            {"intake_from": "2026-13", "intake_to": "2026-12"},
            {"intake_q": "2026-Q1|2027-Q1"}, {"intake_q": "2026-Q5"},
            {"intake_q": "2026-Q1", "intake_from": "2026-01", "intake_to": "2026-03"}]
        for params in invalid:
            with self.subTest(params=params), self.assertRaises(ViewError):
                helpers["_filters"](params, date(2026, 10, 28), None)
        self.assertEqual(helpers["_quarters"]("2026-Q3|2026-Q1|2026-Q3"), (2026, [1, 3]))

    def test_week_partial_full_and_missing_twin(self):
        week = {"year": 2026, "week": 44, "starts": date(2026, 10, 24), "ends": date(2026, 10, 30)}
        twin = {"year": 2025, "week": 44, "starts": date(2025, 10, 25), "ends": date(2025, 10, 31)}
        ctx = MemoryContext(twin)
        result = helpers["_last_year"](ctx, week["starts"], date(2026, 10, 28), week)
        self.assertEqual((result["basis"], result["from"], result["to"]),
                         ("week", twin["starts"], date(2025, 10, 29)))
        self.assertEqual(ctx.calls[0][1], {"year": 2025, "week": 44})
        self.assertEqual(helpers["_last_year"](ctx, week["starts"], week["ends"], week)["to"], twin["ends"])
        missing = helpers["_last_year"](MemoryContext(None), week["starts"], week["ends"], week)
        self.assertEqual((missing["basis"], missing["from"], missing["to"]),
                         ("dates", date(2025, 10, 24), date(2025, 10, 30)))

    def test_leap_date_comparison(self):
        ctx = MemoryContext(None)
        result = helpers["_last_year"](ctx, date(2024, 2, 1), date(2024, 2, 29), None)
        self.assertEqual((result["from"], result["to"]), (date(2023, 2, 1), date(2023, 2, 28)))
        self.assertEqual(ctx.calls, [])


if __name__ == "__main__":
    unittest.main(verbosity=2)
