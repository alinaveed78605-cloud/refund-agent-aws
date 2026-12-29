# ==============================================================================
# File       : rules.py
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : The refund decision. Plain checks on dates and amounts, so the
#              same order always gets the same answer and no model is involved.
# Tech Stack : Python 3.10
# Needs      : nothing, it does not touch the database or the network
# Run        : imported by graph.py; tests: python -m pytest tests
# ==============================================================================


def rupees(amount):
    # 3500.0 -> "3,500 rupees"
    return f"{amount:,.0f} rupees" if amount == int(amount) else f"{amount:,.2f} rupees"


def answer(decision, why):
    # one shape for every result
    return {"decision": decision, "why": why}


def decide(order_id, order, reason, opened, limits):
    # go through the shop rules in order, the first one that applies wins
    if order is None:
        return answer("refuse", f"There is no order {order_id} under this email address.")

    name = f"Order {order['order_id']} ({order['product']})"
    days, window = order["days_since_delivery"], limits["return_days"]

    if order["refund_status"] == "approved":
        return answer("refuse", f"{name} has already been refunded, and an order can be refunded only once.")
    if order["refund_status"] == "waiting":
        return answer("refuse", f"{name} already has a refund request waiting for the shop owner.")
    if order["status"] == "cancelled":
        return answer("refuse", f"{name} was cancelled, so there is nothing to return.")
    if order["status"] != "delivered":
        return answer("refuse", f"{name} has not been delivered yet, so it cannot be returned.")
    if days > window:
        return answer("refuse", f"{name} was delivered {days} days ago, and returns are accepted "
                                f"within {window} days of delivery.")

    if order["category"] == "personal care":
        if opened is None:
            return answer("need_details", "Has the pack been opened?")
        if opened:
            return answer("refuse", f"{name} is a personal care product, and those cannot be returned once opened.")
    if reason is None:
        return answer("need_details", "What is wrong with the item? Is it faulty, or is it still unused?")
    if reason == "other":
        return answer("refuse", f"{name} can be returned only if it is unused or faulty.")

    fits = f"{name} was delivered {days} days ago, within the {window} days allowed, and it is {reason}."
    if order["amount"] <= limits["auto_approve_limit"]:
        return answer("approve", f"{fits} The refund of {rupees(order['amount'])} is approved.")
    return answer("ask_owner", f"{fits} A refund of {rupees(order['amount'])} is over the limit of "
                               f"{rupees(limits['auto_approve_limit'])}, so the shop owner has to approve it.")
