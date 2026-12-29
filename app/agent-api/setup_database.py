# ==============================================================================
# File       : setup_database.py
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : Prepare the database for the refund agent: tables, sample orders,
#              searchable shop policy, agent memory and a limited login.
# Tech Stack : Python 3.10, psycopg 3, pgvector, LangGraph, boto3, Amazon Bedrock
# Needs      : an empty PostgreSQL database with pgvector available; policy text
#              in a local file or in S3; AWS credentials allowed to call Bedrock
# Run        : python setup_database.py
#              python setup_database.py --reset   (delete refunds, reload samples)
# ==============================================================================
import os
import re
import sys
from pathlib import Path

import boto3
from langgraph.checkpoint.postgres import PostgresSaver
from pgvector.psycopg import register_vector
from psycopg import sql
from psycopg.rows import dict_row

from common import DB_NAME, VECTOR_SIZE, connect, db_password, embed

HERE = Path(__file__).parent
# a local file name, or an S3 address like s3://bucket/shop_policy.txt
POLICY_SOURCE = os.getenv("POLICY_SOURCE", str(HERE / "shop_policy.txt"))
APP_DB_USER = os.getenv("APP_DB_USER", "refund_app")
APP_DB_PASSWORD = os.getenv("APP_DB_PASSWORD")
CHECK_QUESTION = "My mixer is broken, can I get a refund?"
MEMORY_TABLES = sql.SQL("checkpoints, checkpoint_blobs, checkpoint_writes")


def run_sql_file(conn, name):
    # run every statement of one file from the sql folder
    conn.execute((HERE / "sql" / name).read_text(encoding="utf-8"))


def load_samples(conn, reset):
    # sample orders go in once; --reset clears them and starts with fresh dates
    if reset:
        conn.execute("TRUNCATE refunds, orders, customers")
    if conn.execute("SELECT EXISTS (SELECT FROM customers)").fetchone()[0]:
        print("[samples] already there, left as they are")
        return
    run_sql_file(conn, "02_sample_data.sql")
    print("[samples] loaded")


def read_policy(source):
    # read the policy text from S3 or from disk
    if source.startswith("s3://"):
        bucket, key = source[5:].split("/", 1)
        return boto3.client("s3").get_object(Bucket=bucket, Key=key)["Body"].read().decode("utf-8")
    return Path(source).read_text(encoding="utf-8")


def split_sections(text):
    # one section per paragraph, numbered S1, S2, ...
    parts = [p.strip() for p in text.replace("\r\n", "\n").split("\n\n") if p.strip()]
    return [(f"S{i}", part) for i, part in enumerate(parts, start=1)]


def load_policy(conn, text):
    # embed every section first, then swap old rows for new ones
    rows = [(sid, part, embed(part)) for sid, part in split_sections(text)]
    if not rows:
        raise SystemExit(f"No text found in {POLICY_SOURCE}, nothing changed")
    conn.execute("DELETE FROM policy_chunks")
    with conn.cursor() as cur:
        cur.executemany(
            "INSERT INTO policy_chunks (section_id, content, embedding) VALUES (%s, %s, %s)", rows)
    print(f"[policy]  {len(rows)} sections saved, {VECTOR_SIZE} numbers each")


def check_limits(conn, text):
    # the customer reads the policy, the code reads the table; both must agree
    days, limit = conn.execute("SELECT return_days, auto_approve_limit FROM refund_settings").fetchone()
    in_text = (re.search(r"within (\d+) days of delivery", text),
               re.search(r"up to (\d+) rupees are approved", text))
    if not all(in_text) or (int(in_text[0][1]), int(in_text[1][1])) != (days, limit):
        raise SystemExit("The limits in refund_settings and in the policy text differ, nothing changed")
    print(f"[limits]  {days} days, {limit:.0f} rupees, same in table and policy")


def create_app_user(conn):
    # a login that can read orders and write refunds, and nothing more
    if not APP_DB_PASSWORD:
        print("[login]   skipped, APP_DB_PASSWORD is not set")
        return
    user = sql.Identifier(APP_DB_USER)
    # send only the hash, so the password can't end up in the server log
    hashed = conn.pgconn.encrypt_password(APP_DB_PASSWORD.encode(), APP_DB_USER.encode()).decode()
    if not conn.execute("SELECT EXISTS (SELECT FROM pg_roles WHERE rolname = %s)", (APP_DB_USER,)).fetchone()[0]:
        conn.execute(sql.SQL("CREATE ROLE {}").format(user))
    conn.execute(sql.SQL("ALTER ROLE {} LOGIN PASSWORD {}").format(user, sql.Literal(hashed)))
    conn.execute(sql.SQL("GRANT CONNECT ON DATABASE {} TO {}").format(sql.Identifier(DB_NAME), user))
    conn.execute(sql.SQL("GRANT USAGE ON SCHEMA public TO {}").format(user))
    conn.execute(sql.SQL("GRANT SELECT ON customers, orders, policy_chunks, refund_settings TO {}").format(user))
    conn.execute(sql.SQL("GRANT SELECT, INSERT, UPDATE ON refunds TO {}").format(user))
    print(f"[login]   {APP_DB_USER} can read orders and write refunds only")


def create_memory(password, reset):
    # tables where LangGraph keeps stopped requests; its setup needs autocommit
    with connect(password, autocommit=True, row_factory=dict_row) as conn:
        PostgresSaver(conn).setup()
        if reset:
            conn.execute(sql.SQL("TRUNCATE {}").format(MEMORY_TABLES))
        if APP_DB_PASSWORD:
            conn.execute(sql.SQL("GRANT SELECT, INSERT, UPDATE, DELETE ON {} TO {}").format(
                MEMORY_TABLES, sql.Identifier(APP_DB_USER)))
    print("[memory]  ready")


def show_result(conn):
    # print the sample orders and try one policy search
    print("\norder  customer      product      rupees  status      days since delivery  refund")
    for row in conn.execute("""
            SELECT o.order_id, c.name, o.product, o.amount, o.status,
                   current_date - o.delivered_on, r.status
            FROM orders o
            JOIN customers c USING (customer_id)
            LEFT JOIN refunds r ON r.order_id = o.order_id AND r.status IN ('waiting', 'approved')
            ORDER BY o.order_id"""):
        oid, name, product, amount, status, days, refund = row
        print(f"{oid:<6} {name:<13} {product:<12} {amount:>6.0f}  {status:<11} "
              f"{'-' if days is None else days:<20} {refund or '-'}")

    print(f"\n[search]  {CHECK_QUESTION}")
    vec = embed(CHECK_QUESTION)
    for sid, content, score in conn.execute("""
            SELECT section_id, content, 1 - (embedding <=> %s)
            FROM policy_chunks ORDER BY embedding <=> %s LIMIT 3""", (vec, vec)):
        print(f"          {sid}  score {score:.2f}  {content.split(':')[0]}")


def main():
    # the shop data goes in as one transaction: all of it is saved, or none of it
    if sys.argv[1:] not in ([], ["--reset"]):
        raise SystemExit("Usage: python setup_database.py [--reset]")
    reset = "--reset" in sys.argv
    policy = read_policy(POLICY_SOURCE)
    password = db_password()
    with connect(password) as conn:
        run_sql_file(conn, "01_tables.sql")
        register_vector(conn)
        print("[tables]  ready")
        check_limits(conn, policy)
        load_samples(conn, reset)
        load_policy(conn, policy)
        create_app_user(conn)
        show_result(conn)
    create_memory(password, reset)


if __name__ == "__main__":
    main()
