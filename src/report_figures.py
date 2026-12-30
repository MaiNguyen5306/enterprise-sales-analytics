"""Render six local management figures from a reconciled reporting batch."""

import argparse
from datetime import timedelta
from decimal import Decimal
from pathlib import Path

import matplotlib

matplotlib.use("Agg")

import matplotlib.dates as mdates
import matplotlib.pyplot as plt
from matplotlib.patches import Rectangle
from matplotlib.ticker import FuncFormatter, PercentFormatter

from src.excel_data import load_batch, reconcile

OUTPUT = Path(__file__).resolve().parents[1] / "figures"
NAVY, BLUE, MID, LIGHT = "#173650", "#235F96", "#5493C2", "#B7D6EB"
INK, MUTED, GRID, PALE = "#132B42", "#48627A", "#DCE7F0", "#F1F6FA"
MILLION = Decimal(1_000_000)


def axes(height, title):
    fig, ax = plt.subplots(figsize=(9.6, height), layout="constrained")
    ax.set_title(title, loc="left", color=NAVY, fontsize=16, fontweight="bold", pad=14)
    ax.spines[["top", "right", "left", "bottom"]].set_visible(False)
    ax.tick_params(length=0, pad=6)
    ax.set_axisbelow(True)
    return fig, ax


def executive(batch):
    kpi = batch.overall
    cards = (
        ("Net merchandise sales", f"{kpi['net_sales'] / MILLION:,.2f}M", "Source monetary units"),
        ("Distinct orders", f"{kpi['orders']:,}", ""),
        ("Units sold", f"{kpi['units']:,}", ""),
        ("Purchasing accounts", f"{kpi['purchasing_accounts']:,}", ""),
        ("Average order value", f"{kpi['average_order_value']:,.2f}", "Source monetary units"),
        ("Estimated gross margin", f"{kpi['estimated_gross_margin_pct']:.2f}%", "On cost-covered sales"),
    )
    fig, ax = axes(3.25, "Sales performance at a glance")
    ax.set_axis_off()
    for idx, (label, value, qualifier) in enumerate(cards):
        row, column = divmod(idx, 3)
        x, y = column / 3 + .009, .505 - .48 * row
        ax.add_patch(Rectangle((x, y), .315, .45, transform=ax.transAxes, color=PALE, lw=0))
        ax.add_patch(Rectangle((x, y), .005, .45, transform=ax.transAxes, color=BLUE, lw=0))
        ax.text(x + .025, y + .335, label, transform=ax.transAxes, fontweight="bold", color=NAVY)
        ax.text(x + .025, y + .16, value, transform=ax.transAxes, fontsize=25, fontweight="bold")
        if qualifier:
            ax.text(x + .025, y + .065, qualifier, transform=ax.transAxes, fontsize=9, color=MUTED)
    return fig


def sales_trends(batch):
    monthly = batch.rows["monthly_performance"]
    dates = [row["report_period"] for row in monthly]
    values = [float(row["net_sales"] / MILLION) for row in monthly]
    fig, ax = axes(4.15, "Monthly net merchandise sales")
    ax.grid(axis="y", color=GRID)
    ax.plot(dates, values, color=BLUE, lw=2.2)
    ax.fill_between(dates, values, color=LIGHT, alpha=.28)
    for day, value, row in zip(dates, values, monthly):
        if not row["is_complete"]:
            ax.scatter(day, value, facecolors="white", edgecolors=BLUE, zorder=3, s=48)
            ax.annotate(f"{day:%b %Y} partial month", (day, value), xytext=(8, 79),
                        textcoords="offset points", fontsize=9, color=MUTED,
                        arrowprops={"arrowstyle": "-", "color": MID})
    month_sales = {row["report_period"]: row["net_sales"] for row in monthly}
    june = dates[-1]
    may = june.replace(month=5)
    if june.month == 6 and month_sales.get(may):
        change = 100 * (month_sales[june] / month_sales[may] - 1)
        ax.annotate(f"{june:%b %Y}  {change:+.2f}% vs May", (june, values[-1]),
                    xytext=(-19, 26), textcoords="offset points", ha="right",
                    fontsize=9, color=NAVY, arrowprops={"arrowstyle": "-", "color": MID})
    ax.set_ylim(0, max(values) * 1.26)
    ax.set_xlim(dates[0] - timedelta(days=12), dates[-1] + timedelta(days=12))
    ax.set_ylabel("Net sales (millions of source units)")
    ax.xaxis.set_major_locator(mdates.MonthLocator(bymonth=(1, 4, 7, 10)))
    ax.xaxis.set_major_formatter(mdates.DateFormatter("%b ’%y"))
    ax.tick_params(axis="x", labelsize=9)
    growth = [r for r in batch.rows["comparable_period_growth"] if r["yoy_growth_pct"] is not None]
    notes = []
    for row in growth:
        year = row["sales_year"]
        window = "Calendar year" if row["period_kind"] == "calendar_year" else "Jan–Jun"
        notes.append(f"{window} {year} vs {year - 1}   {row['yoy_growth_pct']:+.2f}%")
    ax.text(.025, .96, "\n".join(notes), transform=ax.transAxes, va="top", linespacing=1.5,
            fontsize=9.5, color=NAVY, bbox={"facecolor": PALE, "edgecolor": "none", "pad": 7})
    ax.set_xlabel("2011 and 2014 have partial calendar-year coverage")
    return fig


def categories(batch, metric):
    return sorted(batch.rows["category_performance"], key=lambda r: (-r[metric], r["dimension_name"]))


def category_sales(batch):
    rows = categories(batch, "net_sales")
    colors = (NAVY, BLUE, MID, LIGHT)
    shares = [float(r["sales_contribution_pct"] / 100) for r in rows]
    fig, ax = axes(3.7, "Net sales contribution by category")
    ax.set_axis_off()
    ax.set_xlim(0, 1.38)
    ax.set_ylim(0, 1)
    width = shares[0]
    ax.add_patch(Rectangle((0, 0), width, 1, facecolor=colors[0], edgecolor="white"))
    ax.text(.035, .57, rows[0]["dimension_name"], color="white", fontsize=19, fontweight="bold")
    ax.text(.035, .41, f"{rows[0]['sales_contribution_pct']:.2f}% of net sales", color="white", fontsize=13)
    bottom = 0
    for share, color in zip(shares[1:], colors[1:]):
        height = share / (1 - width)
        ax.add_patch(Rectangle((width, bottom), 1 - width, height, facecolor=color, edgecolor="white"))
        bottom += height
    for i, (row, color) in enumerate(zip(rows, colors)):
        y = .82 - .20 * i
        ax.add_patch(Rectangle((1.035, y - .017), .024, .045, facecolor=color))
        ax.text(1.074, y, row["dimension_name"], va="center", fontweight="bold")
        ax.text(1.36, y, f"{row['sales_contribution_pct']:.2f}%", va="center", ha="right", color=NAVY)
    return fig


def territory(batch):
    fig, ax = axes(4.1, "Order volume and average order value by territory")
    offsets = {
        "Central": (8, 5), "Northeast": (10, -12), "Southeast": (9, 4),
        "France": (-11, 17), "Germany": (-10, -16), "United Kingdom": (7, -12),
        "Canada": (-9, 14), "Northwest": (8, -12), "Southwest": (-9, 14), "Australia": (-9, -13),
    }
    emphasized = {"Central", "Southwest", "Australia"}
    for row in batch.rows["territory_performance"]:
        name = row["dimension_name"]
        point = row["orders"], float(row["average_order_value"])
        color = NAVY if name in emphasized else BLUE
        dx, dy = offsets.get(name, (7, 5))
        ax.scatter(*point, color=color, s=65 if name in emphasized else 40, zorder=3)
        ax.annotate(name, point, xytext=(dx, dy), textcoords="offset points",
                    ha="right" if dx < 0 else "left", va="center", color=color, fontsize=9,
                    fontweight="bold" if name in emphasized else "normal",
                    arrowprops={"arrowstyle": "-", "color": MID, "lw": .65})
    ax.set_xlim(0, 7350)
    ax.set_ylim(0, 23000)
    ax.set_xlabel("Distinct orders")
    ax.set_ylabel("Average order value (source units)")
    for axis in (ax.xaxis, ax.yaxis):
        axis.set_major_formatter(FuncFormatter(lambda value, _: f"{value:,.0f}"))
    ax.grid(color=GRID)
    return fig


def customer_frequency(batch):
    fig, ax = axes(2.85, "Purchase frequency by account and order share")
    groups = {row["purchase_frequency"]: row for row in batch.rows["customer_segments"]}
    styles = (("One-time", "1 order", NAVY, "white"), ("Repeat", "2–4 orders", BLUE, "white"),
              ("Frequent", "5+ orders", LIGHT, INK))
    for y, metric in enumerate(("orders", "purchasing_accounts")):
        total = sum(row[metric] for row in groups.values())
        left = 0
        for label, definition, color, foreground in styles:
            share = groups[label][metric] * 100 / total
            legend_label = f"{label} ({definition})" if y == 0 else None
            ax.barh(y, share, left=left, height=.55, color=color, label=legend_label)
            if share >= 7:
                ax.text(left + share / 2, y, f"{share:.1f}%", ha="center", va="center", color=foreground)
            else:
                ax.annotate(f"{share:.1f}%", (left + share / 2, y), xytext=(15, 0),
                            textcoords="offset points", va="center", color=NAVY,
                            arrowprops={"arrowstyle": "-", "color": MID})
            left += share
    ax.set_yticks([0, 1], ["Distinct orders", "Purchasing accounts"])
    ax.set_xticks(range(0, 101, 20))
    ax.xaxis.set_major_formatter(PercentFormatter(xmax=100, decimals=0))
    ax.set_xlim(0, 109)
    ax.set_ylim(-.6, 1.6)
    ax.legend(loc="upper center", bbox_to_anchor=(.46, -.18), ncols=3, frameon=False, fontsize=9)
    return fig


def profitability(batch):
    rows = categories(batch, "estimated_gross_margin_pct")
    values = [float(row["estimated_gross_margin_pct"]) for row in rows]
    fig, ax = axes(3.1, "Estimated gross margin by category")
    ax.barh([row["dimension_name"] for row in rows], values, color=[NAVY, BLUE, BLUE, BLUE], height=.58)
    overall = batch.overall["estimated_gross_margin_pct"]
    ax.axvline(float(overall), color="#2879A6", linestyle="--", linewidth=1.8,
               label=f"Overall {overall:.2f}%")
    ax.legend(loc="lower right", bbox_to_anchor=(1, 1), frameon=False, fontsize=9)
    ax.invert_yaxis()
    ax.set_xlim(0, max(values) * 1.18)
    ax.xaxis.set_major_formatter(PercentFormatter(xmax=100, decimals=0))
    ax.grid(axis="x", color=GRID)
    ax.set_xlabel("Estimated gross margin on cost-covered sales")
    for i, row in enumerate(rows):
        inside = 0 < float(overall) - values[i] < 4 and values[i] >= 5
        x = values[i] - 1 if inside else values[i] + 1
        ax.text(x, i, f"{row['estimated_gross_margin_pct']:.2f}%", va="center", fontweight="bold",
                ha="right" if inside else "left", color="white" if inside else INK)
    return fig


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--batch", type=Path, help="Validated reporting batch. Defaults to latest.")
    args = parser.parse_args()
    try:
        batch = load_batch(args.batch)
        checks = reconcile(batch)
        OUTPUT.mkdir(exist_ok=True)
        figures = {
            "01_executive_overview": executive, "02_sales_trends": sales_trends,
            "03_category_sales": category_sales, "04_territory_performance": territory,
            "05_customer_frequency": customer_frequency, "06_estimated_profitability": profitability,
        }
        with plt.rc_context({"font.family": "DejaVu Sans", "font.size": 11, "text.color": INK,
                             "axes.labelcolor": MUTED, "xtick.color": MUTED, "ytick.color": INK}):
            for name, draw in figures.items():
                figure = draw(batch)
                figure.savefig(OUTPUT / f"{name}.png", dpi=160, facecolor="white")
                plt.close(figure)
        print(f"{checks:,} source comparisons passed. Rendered {len(figures)} local figures from {batch.path.name}.")
    except (ValueError, KeyError, OSError) as error:
        parser.exit(1, f"Figure generation failed: {error}\n")


if __name__ == "__main__":
    main()
