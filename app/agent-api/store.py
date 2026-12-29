# ==============================================================================
# File       : store.py
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : Every database query of the refund agent in one place: orders,
#              shop rules, refund decisions and the list for the shop owner.
# Tech Stack : Python 3.10, psycopg 3, psycopg_pool, pgvector
# Needs      : database filled by setup_database.py; refund_app login
# Run        : imported by tools.py, graph.py and agent_api.py
# ==============================================================================
from pgvector.psycopg import register_vector
from psycopg.rows import dict_row
from psycopg_pool import ConnectionPool

from common import DB_SETTINGS, db_password, embed

TOP_RULES = 3

# opened when the API starts; autocommit and dict rows are what LangGraph expects
pool = ConnectionPool(
    kwargs={**DB_SETTINGS, "autocommit": True, "prepare_threshold": 0, "row_factory": dict_row},
    min_size=1,
    max_size=10,
    timeout=10,
    configure=register_vector,
    check=ConnectionPool.check_connection,
    open=False,
)


def open_pool():
    # ask for the password only now, so tests can import this file without one
    pool.kwargs["password"] = db_password()
    pool.open(wait=True, timeout=30)


def one(query, params=()):
    # run a query and return the first row, or None
    with pool.connection() as conn:
        return conn.execute(query, params).fetchone()


def many(query, params=()):
    # run a query and return all rows
    with pool.connection() as conn:
        return conn.execute(query, params).fetchall()


def get_order(order_id, email):
    # one order, only if it belongs to this customer
    return one("""
        SELECT o.order_id, c.name AS customer, o.product, o.category, o.status,
               o.amount::float8 AS amount,
               current_date - o.delivered_on AS days_since_delivery,
               (SELECT r.status FROM refunds r
                WHERE r.order_id = o.order_id AND r.status IN ('waiting', 'approved')) AS refund_status
        FROM orders o
        JOIN customers c USING (customer_id)
        WHERE o.order_id = %s AND c.email = %s""", (order_id, email))


def get_limits():
    # return window and the amount the agent may approve by itself
    return one("SELECT return_days, auto_approve_limit::float8 AS auto_approve_limit FROM refund_settings")


def closest_rules(text):
    # the shop rules nearest in meaning to the customer's words
    vec = embed(text)
    return many("""
        SELECT section_id AS id, content AS text
        FROM policy_chunks ORDER BY embedding <=> %s LIMIT %s""", (vec, TOP_RULES))


def add_refund(state, status, note):
    # save one decision: "new", "mine" on a retry, None if another request has this order
    decided = status != "waiting"
    row = one("""
        INSERT INTO refunds (order_id, amount, reason, status, decided_by, decided_at,
                             note, rule_id, photo_key, thread_id)
        VALUES (%s, %s, %s, %s, %s, CASE WHEN %s THEN now() END, %s, %s, %s, %s)
        ON CONFLICT DO NOTHING
        RETURNING refund_id""",
              (state["order"]["order_id"], state["order"]["amount"], state.get("reason") or "not given",
               status, "system" if decided else None, decided, note,
               state["rules"][0]["id"] if state.get("rules") else None,
               state.get("photo_key"), state["thread_id"]))
    if row:
        return "new"
    # a retry after a crash finds its own row again, and that is fine
    mine = one("SELECT 1 AS found FROM refunds WHERE thread_id = %s", (state["thread_id"],))
    return "mine" if mine else None


def close_refund(thread_id, approved, note):
    # store the owner's answer; if he clicked twice, the first answer stays
    one("""
        UPDATE refunds
        SET status = %s, decided_by = 'owner', decided_at = now(), note = %s
        WHERE thread_id = %s AND status = 'waiting'
        RETURNING refund_id""", ("approved" if approved else "refused", note or None, thread_id))
    return one("SELECT status, note FROM refunds WHERE thread_id = %s", (thread_id,))


def waiting_refunds():
    # everything the shop owner still has to answer, oldest first
    return many("""
        SELECT r.refund_id, r.order_id, c.name AS customer, c.email, o.product,
               r.amount::float8 AS amount, r.reason, r.created_at,
               current_date - o.delivered_on AS days_since_delivery,
               r.note AS why
        FROM refunds r
        JOIN orders o USING (order_id)
        JOIN customers c USING (customer_id)
        WHERE r.status = 'waiting'
        ORDER BY r.created_at""")


def get_refund(refund_id):
    # status, request id and photo of one refund
    return one("SELECT status, thread_id, photo_key FROM refunds WHERE refund_id = %s", (refund_id,))
