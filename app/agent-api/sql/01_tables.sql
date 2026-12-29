-- =============================================================================
-- File       : 01_tables.sql
-- Author     : Ali Naveed
-- Date       : 2026-12-29
-- UseCase    : Tables for the refund agent: who bought what, every refund
--              decision, the refund limits and the searchable shop policy.
-- Tech Stack : PostgreSQL 17, pgvector
-- Needs      : pgvector installed on the server
-- Run        : python setup_database.py (safe to run again)
-- =============================================================================

CREATE EXTENSION IF NOT EXISTS vector;

CREATE TABLE IF NOT EXISTS customers (
    customer_id  int  PRIMARY KEY,
    name         text NOT NULL,
    email        text NOT NULL UNIQUE CHECK (email = lower(email))
);

CREATE TABLE IF NOT EXISTS orders (
    order_id      int           PRIMARY KEY,
    customer_id   int           NOT NULL REFERENCES customers,
    product       text          NOT NULL,
    category      text          NOT NULL,
    amount        numeric(10,2) NOT NULL CHECK (amount > 0),
    status        text          NOT NULL CHECK (status IN ('processing', 'dispatched', 'delivered', 'cancelled')),
    ordered_on    date          NOT NULL,
    delivered_on  date,
    -- a delivered order must have a delivery date, any other order must not
    CHECK ((status = 'delivered') = (delivered_on IS NOT NULL))
);

CREATE INDEX IF NOT EXISTS orders_customer_idx ON orders (customer_id);

CREATE TABLE IF NOT EXISTS refunds (
    refund_id   bigint        GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    order_id    int           NOT NULL REFERENCES orders,
    amount      numeric(10,2) NOT NULL CHECK (amount > 0),
    reason      text          NOT NULL,
    status      text          NOT NULL CHECK (status IN ('waiting', 'approved', 'refused')),
    decided_by  text          CHECK (decided_by IN ('system', 'owner')),
    note        text,
    rule_id     text,
    photo_key   text,
    thread_id   text,
    created_at  timestamptz   NOT NULL DEFAULT now(),
    decided_at  timestamptz,
    -- a waiting refund has no decision yet, a finished one always has
    CHECK ((status = 'waiting') = (decided_by IS NULL)),
    CHECK ((status = 'waiting') = (decided_at IS NULL)),
    -- the owner never gets a request without a photo of the item
    CHECK (status <> 'waiting' OR photo_key IS NOT NULL)
);

-- one order can be refunded only once, even if two requests arrive together
CREATE UNIQUE INDEX IF NOT EXISTS refunds_one_per_order_idx
    ON refunds (order_id) WHERE status IN ('waiting', 'approved');

-- one chat request leads to one decision, also when a step is tried again
CREATE UNIQUE INDEX IF NOT EXISTS refunds_one_per_request_idx ON refunds (thread_id);

-- the limits the code checks; always exactly one row
CREATE TABLE IF NOT EXISTS refund_settings (
    only_row            boolean       PRIMARY KEY DEFAULT true CHECK (only_row),
    return_days         int           NOT NULL CHECK (return_days > 0),
    auto_approve_limit  numeric(10,2) NOT NULL CHECK (auto_approve_limit >= 0)
);

INSERT INTO refund_settings (return_days, auto_approve_limit)
VALUES (15, 2000)
ON CONFLICT DO NOTHING;

CREATE TABLE IF NOT EXISTS policy_chunks (
    section_id  text         PRIMARY KEY,
    content     text         NOT NULL,
    embedding   vector(1024) NOT NULL,
    loaded_at   timestamptz  NOT NULL DEFAULT now()
);
