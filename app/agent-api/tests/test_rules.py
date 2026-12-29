# ==============================================================================
# File       : test_rules.py
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : Check the refund decision for every kind of order, without a
#              database or a model.
# Tech Stack : Python 3.10, pytest
# Needs      : pip install pytest
# Run        : python -m pytest tests   (from the agent-api folder)
# ==============================================================================
import pytest

from rules import decide

LIMITS = {"return_days": 15, "auto_approve_limit": 2000.0}
MIXER = {"order_id": 1042, "product": "Mixer", "category": "appliance", "status": "delivered",
         "amount": 3500.0, "days_since_delivery": 6, "refund_status": None}


@pytest.mark.parametrize("change, reason, opened, expected", [
    ({}, "faulty", None, "ask_owner"),
    ({"amount": 2000.0}, "faulty", None, "approve"),
    ({"amount": 2000.01}, "faulty", None, "ask_owner"),
    ({"amount": 1200.0}, "unused", None, "approve"),
    ({"amount": 1200.0, "days_since_delivery": 15}, "faulty", None, "approve"),
    ({"amount": 1200.0, "days_since_delivery": 16}, "faulty", None, "refuse"),
    ({"status": "dispatched", "days_since_delivery": None}, "faulty", None, "refuse"),
    ({"status": "cancelled", "days_since_delivery": None}, "faulty", None, "refuse"),
    ({"refund_status": "approved"}, "faulty", None, "refuse"),
    ({"refund_status": "waiting"}, "faulty", None, "refuse"),
    ({}, "other", None, "refuse"),
    ({}, None, None, "need_details"),
    ({"category": "personal care", "amount": 450.0}, "unused", None, "need_details"),
    ({"category": "personal care", "amount": 450.0}, "unused", False, "approve"),
    ({"category": "personal care", "amount": 450.0}, "faulty", True, "refuse"),
])
def test_decision(change, reason, opened, expected):
    # one line per situation in the list above
    assert decide(1042, {**MIXER, **change}, reason, opened, LIMITS)["decision"] == expected


def test_someone_elses_order():
    # an order that is not found under this email is refused without details
    result = decide(1042, None, "faulty", None, LIMITS)
    assert result["decision"] == "refuse" and "Mixer" not in result["why"]
