"""Debt Payoff Dashboard — reads from Actual Budget SQLite + config JSON."""

import json
import math
from datetime import datetime, timedelta
from pathlib import Path
from copy import deepcopy

from flask import Flask, jsonify, render_template, request

app = Flask(__name__)

CONFIG_PATH = Path(__file__).parent / "debt_config.json"


def load_config():
    with open(CONFIG_PATH) as f:
        return json.load(f)


def get_active_debts(config):
    """Return debts not excluded from payoff strategy."""
    return [d for d in config["debts"] if not d.get("excluded", False)]


def get_excluded_debts(config):
    return [d for d in config["debts"] if d.get("excluded", False)]


def monthly_interest(balance, apr):
    """Calculate one month's interest."""
    return balance * (apr / 100.0) / 12.0


def calculate_payoff_schedule(debts, monthly_surplus, strategy="avalanche",
                              custom_order=None):
    """
    Simulate month-by-month payoff.

    strategy: "avalanche" (highest APR first), "snowball" (lowest balance first),
              or "custom" (user-defined order via custom_order list of debt IDs)

    Returns:
        schedule: list of monthly snapshots
        summary: dict with totals
    """
    # Deep copy so we don't mutate
    working = []
    for d in debts:
        working.append({
            "id": d["id"],
            "creditor": d["creditor"],
            "balance": d["balance"],
            "apr": d["apr"],
            "min_payment": d["min_payment"],
            "original_balance": d["balance"],
            "paid_off_month": None,
            "total_interest": 0.0,
            "total_paid": 0.0,
        })

    # Pre-build index for custom ordering
    id_to_working = {d["id"]: d for d in working}

    schedule = []  # month-by-month snapshots
    waterfall = []  # where extra money goes each month
    month = 0
    max_months = 600  # safety cap (50 years)

    while any(d["balance"] > 0.01 for d in working) and month < max_months:
        month += 1
        month_snapshot = {"month": month, "debts": {}, "total_balance": 0}
        month_waterfall = {"month": month, "allocations": []}
        extra_pool = monthly_surplus

        # Sort for priority targeting
        active = [d for d in working if d["balance"] > 0.01]
        if strategy == "custom" and custom_order:
            # Order active debts by the user's custom priority list
            order_index = {did: i for i, did in enumerate(custom_order)}
            active.sort(key=lambda d: order_index.get(d["id"], 999))
        elif strategy == "avalanche":
            active.sort(key=lambda d: -d["apr"])
        else:  # snowball
            active.sort(key=lambda d: d["balance"])

        # Phase 1: Apply interest and minimum payments
        freed_minimums = 0.0
        for d in working:
            if d["balance"] <= 0.01:
                continue

            # Accrue interest
            interest = monthly_interest(d["balance"], d["apr"])
            d["balance"] += interest
            d["total_interest"] += interest

            # Apply minimum payment
            payment = min(d["min_payment"], d["balance"])
            d["balance"] -= payment
            d["total_paid"] += payment

            if d["balance"] <= 0.01:
                d["balance"] = 0
                d["paid_off_month"] = month
                # This debt's minimum is now freed up
                freed_minimums += d["min_payment"] - payment

        # Phase 2: Distribute extra money (surplus + freed minimums) to priority target
        extra_pool += freed_minimums
        for d in active:
            if d["balance"] <= 0.01:
                continue
            if extra_pool <= 0:
                break

            extra_payment = min(extra_pool, d["balance"])
            d["balance"] -= extra_payment
            d["total_paid"] += extra_payment
            extra_pool -= extra_payment

            if extra_payment > 0.01:
                month_waterfall["allocations"].append({
                    "creditor": d["creditor"],
                    "amount": round(extra_payment, 2),
                })

            if d["balance"] <= 0.01:
                d["balance"] = 0
                if d["paid_off_month"] is None:
                    d["paid_off_month"] = month
                freed_minimums += d["min_payment"]
                extra_pool += d["min_payment"]

        # Record snapshot
        for d in working:
            month_snapshot["debts"][d["id"]] = round(d["balance"], 2)
        month_snapshot["total_balance"] = round(
            sum(d["balance"] for d in working), 2
        )
        schedule.append(month_snapshot)
        waterfall.append(month_waterfall)

    # Build summary
    total_interest = sum(d["total_interest"] for d in working)
    total_paid = sum(d["total_paid"] for d in working)

    # Payoff order
    payoff_order = sorted(
        [d for d in working if d["paid_off_month"] is not None],
        key=lambda d: d["paid_off_month"],
    )

    today = datetime.now()
    debt_free_date = today + timedelta(days=month * 30.44)

    summary = {
        "total_months": month,
        "total_interest": round(total_interest, 2),
        "total_paid": round(total_paid, 2),
        "debt_free_date": debt_free_date.strftime("%B %Y"),
        "payoff_order": [
            {
                "creditor": d["creditor"],
                "month": d["paid_off_month"],
                "payoff_date": (
                    today + timedelta(days=d["paid_off_month"] * 30.44)
                ).strftime("%B %Y"),
                "total_interest": round(d["total_interest"], 2),
                "original_balance": round(d["original_balance"], 2),
            }
            for d in payoff_order
        ],
    }

    return schedule, waterfall, summary


# ── Routes ──────────────────────────────────────────────────────────


@app.route("/")
def index():
    return render_template("index.html")


@app.route("/api/debts")
def api_debts():
    config = load_config()
    active = get_active_debts(config)
    excluded = get_excluded_debts(config)

    # Enrich with computed fields
    for d in active:
        d["monthly_interest"] = round(monthly_interest(d["balance"], d["apr"]), 2)

    total_balance = sum(d["balance"] for d in active)
    total_min_payments = sum(d["min_payment"] for d in active)
    total_monthly_interest = sum(d["monthly_interest"] for d in active)

    return jsonify({
        "active": active,
        "excluded": excluded,
        "totals": {
            "balance": round(total_balance, 2),
            "min_payments": round(total_min_payments, 2),
            "monthly_interest": round(total_monthly_interest, 2),
        },
        "monthly_surplus": config["monthly_surplus"],
    })


def get_default_custom_order(active_debts):
    """Alex Loan first, then avalanche (highest APR) for the rest."""
    rest = sorted(
        [d for d in active_debts if d["id"] != "alex_loan"],
        key=lambda d: -d["apr"],
    )
    alex = [d for d in active_debts if d["id"] == "alex_loan"]
    return [d["id"] for d in alex + rest]


@app.route("/api/strategies")
def api_strategies():
    config = load_config()
    active = get_active_debts(config)
    extra = request.args.get("extra", config["monthly_surplus"], type=float)

    # Custom order: comma-separated debt IDs from the frontend
    custom_order_param = request.args.get("custom_order", "")
    if custom_order_param:
        custom_order = custom_order_param.split(",")
    else:
        custom_order = get_default_custom_order(active)

    avalanche_schedule, avalanche_waterfall, avalanche_summary = (
        calculate_payoff_schedule(active, extra, "avalanche")
    )
    snowball_schedule, snowball_waterfall, snowball_summary = (
        calculate_payoff_schedule(active, extra, "snowball")
    )
    custom_schedule, custom_waterfall, custom_summary = (
        calculate_payoff_schedule(active, extra, "custom",
                                 custom_order=custom_order)
    )

    # First-in-line payoff info for the hero banner
    first_target = None
    if custom_order:
        first_id = custom_order[0]
        for d in custom_summary["payoff_order"]:
            # Match by ID — find the debt object from active list
            for ad in active:
                if ad["id"] == first_id and ad["creditor"] == d["creditor"]:
                    first_target = d
                    break
            if first_target:
                break

    return jsonify({
        "custom": {
            "schedule": custom_schedule,
            "waterfall": custom_waterfall,
            "summary": custom_summary,
            "first_target": first_target,
            "custom_order": custom_order,
        },
        "avalanche": {
            "schedule": avalanche_schedule,
            "waterfall": avalanche_waterfall,
            "summary": avalanche_summary,
        },
        "snowball": {
            "schedule": snowball_schedule,
            "waterfall": snowball_waterfall,
            "summary": snowball_summary,
        },
        "default_custom_order": get_default_custom_order(active),
        "extra_payment": extra,
    })


if __name__ == "__main__":
    print("Debt Payoff Dashboard starting...")
    print("Open http://localhost:5007")
    app.run(host="127.0.0.1", port=5007, debug=True)
