-- =============================================================================
-- File       : 02_sample_data.sql
-- Author     : Ali Naveed
-- Date       : 2026-12-29
-- UseCase    : Sample customers and orders, one order for each path a refund
--              request can take. Dates are counted back from today.
-- Tech Stack : PostgreSQL 17
-- Needs      : 01_tables.sql run first; empty customers and orders tables
-- Run        : python setup_database.py (add --reset to start fresh)
-- =============================================================================

INSERT INTO customers (customer_id, name, email) VALUES
    (1, 'Asha Rao',     'asha@example.com'),
    (2, 'Imran Khan',   'imran@example.com'),
    (3, 'Meena Joseph', 'meena@example.com');

INSERT INTO orders (order_id, customer_id, product, category, amount, status, ordered_on, delivered_on) VALUES
    -- over the limit, the owner decides
    (1042, 1, 'Mixer',        'appliance',     3500, 'delivered',  current_date - 11, current_date - 6),
    -- small and in time, approved at once
    (1043, 1, 'Kettle',       'appliance',     1200, 'delivered',  current_date - 9,  current_date - 4),
    -- delivered too long ago
    (1044, 2, 'Table fan',    'appliance',     1800, 'delivered',  current_date - 30, current_date - 25),
    -- personal care, not accepted once opened
    (1045, 2, 'Face cream',   'personal care',  450, 'delivered',  current_date - 8,  current_date - 3),
    -- last allowed day and exactly on the limit
    (1046, 3, 'Toaster',      'appliance',     2000, 'delivered',  current_date - 20, current_date - 15),
    -- still on the way, nothing to return yet
    (1047, 3, 'Ceiling fan',  'appliance',     2800, 'dispatched', current_date - 2,  NULL),
    -- already refunded once
    (1048, 3, 'Rice cooker',  'appliance',     1600, 'delivered',  current_date - 10, current_date - 5);

INSERT INTO refunds (order_id, amount, reason, status, decided_by, note, decided_at) VALUES
    (1048, 1600, 'faulty', 'approved', 'system', 'Within 15 days and within the limit', now());
