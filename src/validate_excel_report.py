"""Validate workbook structure and reconcile source values, without calculating Excel formulas."""

import argparse
from datetime import date, datetime
from decimal import Decimal, InvalidOperation
from pathlib import Path
from xml.etree import ElementTree
from zipfile import BadZipFile, ZipFile

from openpyxl import load_workbook

from src.excel_data import DATASETS, load_batch, reconcile, require


def equivalent(actual, expected):
    if isinstance(expected, bool):
        return type(actual) is bool and actual == expected
    if isinstance(expected, date) and isinstance(actual, datetime):
        return actual.date() == expected and actual.time() == datetime.min.time()
    if isinstance(expected, (Decimal, float)):
        if type(actual) not in (int, float):
            return False
        target = Decimal(str(expected))
        # Excel stores roughly 15 significant digits, even for exact source decimals.
        tolerance = max(Decimal("0.000000000001"), abs(target) * Decimal("0.000000000000001"))
        return abs(Decimal(str(actual)) - target) <= tolerance
    return type(expected) is type(actual) and expected == actual


def chart_series(chart):
    return [(s.val.numRef.f, (s.cat.numRef or s.cat.strRef).f, s.tx.strRef.f) for s in chart.series]


def dropdowns(sheet):
    return [(rule.type, rule.formula1, str(rule.sqref), rule.showErrorMessage)
            for rule in sheet.data_validations.dataValidation]


def conditional_formats(sheet):
    return [(str(key.sqref), [(rule.type, tuple(rule.formula)) for rule in sheet.conditional_formatting[key]])
            for key in sheet.conditional_formatting]


def validate_workbook(path, batch, expected=None):
    from src.generate_excel_report import build_workbook

    expected = build_workbook(batch) if expected is None else expected
    with ZipFile(path) as archive:
        require(not any("externallink" in name.lower() for name in archive.namelist()),
                "Unexpected external workbook link parts.")
        for name in archive.namelist():
            if name.endswith(".rels"):
                require(not any(rel.get("TargetMode") == "External"
                                for rel in ElementTree.fromstring(archive.read(name))),
                        f"Unexpected external package relationship: {name}.")

    workbook = load_workbook(path, data_only=False)
    try:
        require(workbook.sheetnames == expected.sheetnames, "Unexpected sheet inventory or order.")
        settings = workbook.calculation
        require(settings.calcMode == "auto" and settings.fullCalcOnLoad and settings.forceFullCalc,
                "Workbook must recalculate when opened in Excel.")
        require(len(workbook.defined_names) == 1 and
                workbook.defined_names["TerritoryNames"].attr_text ==
                expected.defined_names["TerritoryNames"].attr_text,
                "Territory selector range is incorrect.")
        source_sheets = {spec[0] for spec in DATASETS.values()}
        formula_count = chart_count = table_count = 0
        for sheet in workbook:
            reference = expected[sheet.title]
            require(sheet.freeze_panes == reference.freeze_panes, f"{sheet.title}: incorrect frozen panes.")
            require(set(sheet.tables) == set(reference.tables), f"{sheet.title}: incorrect structured tables.")
            for name in sheet.tables:
                actual = sheet.tables[name]
                require(actual.ref == reference.tables[name].ref and actual.autoFilter is not None
                        and actual.autoFilter.ref == actual.ref, f"{name}: invalid table range or filters.")
                table_count += 1
            require(dropdowns(sheet) == dropdowns(reference), f"{sheet.title}: dropdown differs.")
            require(conditional_formats(sheet) == conditional_formats(reference),
                    f"{sheet.title}: conditional formatting differs.")
            require(len(sheet._charts) == len(reference._charts), f"{sheet.title}: incorrect chart count.")
            for actual, wanted in zip(sheet._charts, reference._charts):
                require(type(actual) is type(wanted) and chart_series(actual) == chart_series(wanted),
                        f"{sheet.title}: incorrect chart series or references.")
                chart_count += 1
            require(sheet.max_row == reference.max_row and sheet.max_column == reference.max_column,
                    f"{sheet.title}: unexpected cell range.")
            for row in sheet.iter_rows():
                for cell in row:
                    wanted = reference[cell.coordinate]
                    require(equivalent(cell.value, wanted.value),
                            f"{sheet.title}!{cell.coordinate}: invalid value or formula.")
                    if cell.data_type == "f":
                        require(sheet.title not in source_sheets and "#REF!" not in cell.value,
                                f"{sheet.title}!{cell.coordinate}: invalid formula reference.")
                        formula_count += 1
                    elif wanted.data_type == "f":
                        raise ValueError(f"{sheet.title}!{cell.coordinate}: formula stored as text.")
                    if cell.value is not None:
                        require(cell.number_format == wanted.number_format,
                                f"{sheet.title}!{cell.coordinate}: wrong number or date format.")
        qa = workbook["KPI Validation"]
        review_count = qa.max_row - 5
        require(all(qa.cell(row, 10).value == "Pending" for row in range(6, qa.max_row + 1)),
                "Manual review statuses must initially be Pending.")
        return (f"Structure passed: {len(workbook.sheetnames)} sheets, {table_count} tables, "
                f"{formula_count} formulas, {chart_count} charts, {review_count} Pending reviewer rows. "
                "Excel formula evaluation remains pending.")
    finally:
        workbook.close()


def main():
    from src.generate_excel_report import FILENAME

    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--batch", type=Path, help="Source reporting batch. Defaults to the latest.")
    parser.add_argument("--workbook", type=Path, help=f"Workbook path. Defaults to <batch>/{FILENAME}.")
    args = parser.parse_args()
    try:
        batch = load_batch(args.batch)
        checks = reconcile(batch)
        result = validate_workbook(args.workbook or batch.path / FILENAME, batch)
        print(f"{checks} source comparisons passed. {result}")
    except (OSError, ValueError, KeyError, TypeError, InvalidOperation, BadZipFile) as error:
        parser.exit(1, f"Excel validation failed: {error}\n")


if __name__ == "__main__":
    main()
