# ==============================================================================
# File       : graph.py
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : The refund steps as a LangGraph graph: read the request, find the
#              order and the rule, decide, and stop for the customer or the shop
#              owner when an answer is needed.
# Tech Stack : Python 3.10, LangGraph, LangChain
# Needs      : a checkpointer, so a stopped request can continue later
# Run        : imported by agent_api.py
# ==============================================================================
import operator
from typing import Annotated, Optional, TypedDict

from langgraph.graph import END, START, StateGraph
from langgraph.types import interrupt

import notify
import store
import tools
from rules import decide


class Refund(TypedDict, total=False):
    # everything the agent remembers about one request
    thread_id: str
    email: str
    messages: Annotated[list, operator.add]
    order_id: Optional[int]
    reason: Optional[str]
    opened: Optional[bool]
    order: Optional[dict]
    rules: list
    decision: str
    why: str
    photo_key: Optional[str]
    owner: Optional[dict]
    reply: str


def understand(state):
    # the model reads the messages and fills in the form
    form = tools.read_request(state["messages"])
    result = {"order_id": form.order_id, "reason": form.reason, "opened": form.opened}
    if form.order_id is None:
        result.update(decision="need_details", why="What is your order number?")
    return result


def find_order(state):
    # the order, or None if it is not this customer's
    return {"order": tools.find_order.invoke({"order_id": state["order_id"], "email": state["email"]})}


def find_rule(state):
    # the shop rules that fit the request, best one first
    return {"rules": tools.find_rules.invoke({"text": " ".join(state["messages"])})}


def make_decision(state):
    # plain code compares the order with the limits, no model here
    return decide(state["order_id"], state["order"], state["reason"], state["opened"], store.get_limits())


def ask_details(state):
    # stop until the customer answers the question
    return {"messages": [interrupt({"kind": "details", "question": state["why"]})]}


def ask_photo(state):
    # stop until the customer sends a photo of the item
    return {"photo_key": interrupt({"kind": "photo"})}


def tell_owner(state):
    # put the request on the owner's page and email him once
    saved = store.add_refund(state, "waiting", state["why"])
    if saved is None:
        return {"decision": "refuse", "why": f"Order {state['order_id']} already has another refund request."}
    if saved == "new":
        notify.email_owner(state["order"])
    return {}


def wait_for_owner(state):
    # stop until the owner answers, minutes or days later
    return {"owner": interrupt({"kind": "owner"})}


def save_decision(state):
    # write the result to the database; the database has the last word
    if state.get("owner"):
        final = store.close_refund(state["thread_id"], state["owner"]["approved"], state["owner"]["note"])
        yes = final["status"] == "approved"
        why = f"The shop owner {'approved' if yes else 'did not approve'} the refund for order {state['order_id']}."
        if final["note"]:
            why += f" Note from the owner: {final['note']}"
        return {"decision": "approve" if yes else "refuse", "why": why}

    if state["decision"] == "approve" and store.add_refund(state, "approved", state["why"]) is None:
        return {"decision": "refuse", "why": f"Order {state['order_id']} already has another refund request."}
    if state["decision"] == "refuse" and state["order"]:
        store.add_refund(state, "refused", state["why"])
    return {}


def write_reply(state):
    # the final message to the customer
    return {"reply": tools.write_reply(state["decision"], state["why"], state["rules"], state["messages"][-1])}


def build(checkpointer):
    # connect the steps and return the runnable graph
    g = StateGraph(Refund)
    for step in (understand, find_order, find_rule, make_decision, ask_details, ask_photo,
                 tell_owner, wait_for_owner, save_decision, write_reply):
        g.add_node(step.__name__, step)

    g.add_edge(START, "understand")
    g.add_conditional_edges("understand", lambda s: "ask_details" if s["order_id"] is None else "find_order",
                            ["ask_details", "find_order"])
    g.add_edge("ask_details", "understand")
    g.add_edge("find_order", "find_rule")
    g.add_edge("find_rule", "make_decision")
    g.add_conditional_edges("make_decision", lambda s: s["decision"], {
        "need_details": "ask_details",
        "refuse": "save_decision",
        "approve": "save_decision",
        "ask_owner": "ask_photo",
    })
    g.add_edge("ask_photo", "tell_owner")
    g.add_conditional_edges("tell_owner", lambda s: "save_decision" if s["decision"] == "refuse" else "wait_for_owner",
                            ["save_decision", "wait_for_owner"])
    g.add_edge("wait_for_owner", "save_decision")
    g.add_edge("save_decision", "write_reply")
    g.add_edge("write_reply", END)
    return g.compile(checkpointer=checkpointer)
