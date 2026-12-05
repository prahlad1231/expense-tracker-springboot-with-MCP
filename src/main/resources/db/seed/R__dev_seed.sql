-- =====================================================================================
-- DEV DEMO DATA - loaded ONLY with the 'dev' profile (application-dev.properties adds
-- classpath:db/seed to spring.flyway.locations). Never runs in prod or tests.
--
-- R__ = repeatable migration: no version; runs after all V migrations and re-runs
-- whenever this file's content changes. So every INSERT must be idempotent:
-- fixed UUIDs + ON CONFLICT (id) DO NOTHING (existing rows are left untouched).
--
-- Logins (both): password = "password"
--   admin / admin@spendwise.local  (ADMIN)
--   demo  / demo@spendwise.local   (USER)  <- owns all the demo data
--
-- Hash generated once with pgcrypto:  SELECT crypt('password', gen_salt('bf', 10));
-- The {bcrypt} prefix tells Spring's DelegatingPasswordEncoder which algorithm to use.
--
-- Dates are relative to the run date: M1 = last complete month, M2 = the one before, M3 = before that.
-- (Complete months, so the budget statuses below are the same whenever the seed runs.)
-- =====================================================================================

-- ---------- Users ----------
INSERT INTO users (id, email, username, password, first_name, last_name, role_id)
SELECT 'a0000000-0000-7000-8000-000000000001', 'admin@spendwise.local', 'admin',
       '{bcrypt}$2a$10$js9X3TExoLFIEyug4aer.O1XRODsXRT44jGvLkdVOIY4ROD2mMYnS',
       'Admin', NULL, r.id
FROM roles r
WHERE r.name = 'ADMIN' AND r.deleted_at IS NULL
ON CONFLICT (id) DO NOTHING;

INSERT INTO users (id, email, username, password, first_name, last_name, role_id)
SELECT 'a0000000-0000-7000-8000-000000000002', 'demo@spendwise.local', 'demo',
       '{bcrypt}$2a$10$js9X3TExoLFIEyug4aer.O1XRODsXRT44jGvLkdVOIY4ROD2mMYnS',
       'Demo', 'User', r.id
FROM roles r
WHERE r.name = 'USER' AND r.deleted_at IS NULL
ON CONFLICT (id) DO NOTHING;

-- ---------- Categories (demo user) ----------
-- Top-level first: the sub-categories' FK needs their parent to exist.
INSERT INTO categories (id, user_id, parent_id, name, monthly_budget)
VALUES ('c0000000-0000-7000-8000-000000000001', 'a0000000-0000-7000-8000-000000000002', NULL, 'Household',     300.00),
       ('c0000000-0000-7000-8000-000000000002', 'a0000000-0000-7000-8000-000000000002', NULL, 'Groceries',     600.00),
       ('c0000000-0000-7000-8000-000000000003', 'a0000000-0000-7000-8000-000000000002', NULL, 'Transport',     150.00),
       ('c0000000-0000-7000-8000-000000000004', 'a0000000-0000-7000-8000-000000000002', NULL, 'Entertainment', 100.00),
       ('c0000000-0000-7000-8000-000000000005', 'a0000000-0000-7000-8000-000000000002', NULL, 'Health',        NULL)   -- no budget
ON CONFLICT (id) DO NOTHING;

INSERT INTO categories (id, user_id, parent_id, name, monthly_budget)
VALUES ('c0000000-0000-7000-8000-000000000011', 'a0000000-0000-7000-8000-000000000002', 'c0000000-0000-7000-8000-000000000001', 'Electricity', 120.00),
       ('c0000000-0000-7000-8000-000000000012', 'a0000000-0000-7000-8000-000000000002', 'c0000000-0000-7000-8000-000000000001', 'Water',       NULL),   -- no budget
       ('c0000000-0000-7000-8000-000000000013', 'a0000000-0000-7000-8000-000000000002', 'c0000000-0000-7000-8000-000000000001', 'Internet',     80.00)
ON CONFLICT (id) DO NOTHING;

-- ---------- Transactions (demo user) ----------
-- Expected budget status for M1 (effective budget = budget + transfers in - transfers out):
--   Groceries      600 + 50 in  = 650, spent 620 -> 95%  NEAR
--   Entertainment  100 - 50 out =  50, spent  30 -> 60%  UNDER
--   Transport      150,                spent 190 -> 127% OVER
--   Electricity    120,                spent 110 -> 92%  NEAR
--   Internet        80,                spent  80 -> 100% NEAR (boundary)
--   Household      300, roll-up 110 + 45 + 80 + own 25 = 260 -> 87% NEAR
--   Health / Water: no budget -> no status
WITH m AS (SELECT (date_trunc('month', current_date) - interval '1 month')::date AS m1,
                  (date_trunc('month', current_date) - interval '2 month')::date AS m2,
                  (date_trunc('month', current_date) - interval '3 month')::date AS m3),
     t (id, type, amount, month, day, description, category_id, to_category_id) AS (
         VALUES
             -- M1 (last month)
             ('e0000000-0000-7000-8000-000000000101', 'EXPENSE',  180.00, 1,  3, 'Weekly shop',          'c0000000-0000-7000-8000-000000000002', NULL),
             ('e0000000-0000-7000-8000-000000000102', 'EXPENSE',  150.00, 1, 10, 'Weekly shop',          'c0000000-0000-7000-8000-000000000002', NULL),
             ('e0000000-0000-7000-8000-000000000103', 'EXPENSE',  140.00, 1, 17, 'Weekly shop',          'c0000000-0000-7000-8000-000000000002', NULL),
             ('e0000000-0000-7000-8000-000000000104', 'EXPENSE',  150.00, 1, 24, 'Weekly shop',          'c0000000-0000-7000-8000-000000000002', NULL),
             ('e0000000-0000-7000-8000-000000000105', 'EXPENSE',  110.00, 1,  5, 'Electricity bill',     'c0000000-0000-7000-8000-000000000011', NULL),
             ('e0000000-0000-7000-8000-000000000106', 'EXPENSE',   45.00, 1,  8, 'Water bill',           'c0000000-0000-7000-8000-000000000012', NULL),
             ('e0000000-0000-7000-8000-000000000107', 'EXPENSE',   80.00, 1,  1, 'Internet plan',        'c0000000-0000-7000-8000-000000000013', NULL),
             ('e0000000-0000-7000-8000-000000000108', 'EXPENSE',   25.00, 1, 12, 'Cleaning supplies',    'c0000000-0000-7000-8000-000000000001', NULL), -- on the parent itself
             ('e0000000-0000-7000-8000-000000000109', 'EXPENSE',  120.00, 1,  2, 'Monthly transit pass', 'c0000000-0000-7000-8000-000000000003', NULL),
             ('e0000000-0000-7000-8000-000000000110', 'EXPENSE',   70.00, 1, 20, 'Taxi',                 'c0000000-0000-7000-8000-000000000003', NULL),
             ('e0000000-0000-7000-8000-000000000111', 'EXPENSE',   30.00, 1, 14, 'Cinema',               'c0000000-0000-7000-8000-000000000004', NULL),
             ('e0000000-0000-7000-8000-000000000112', 'EXPENSE',   60.00, 1, 22, 'Pharmacy',             'c0000000-0000-7000-8000-000000000005', NULL),
             ('e0000000-0000-7000-8000-000000000113', 'TRANSFER',  50.00, 1, 15, 'Less fun, more food',  'c0000000-0000-7000-8000-000000000004', 'c0000000-0000-7000-8000-000000000002'),
             -- M2
             ('e0000000-0000-7000-8000-000000000201', 'EXPENSE',  260.00, 2,  6, 'Big shop',             'c0000000-0000-7000-8000-000000000002', NULL),
             ('e0000000-0000-7000-8000-000000000202', 'EXPENSE',  260.00, 2, 20, 'Big shop',             'c0000000-0000-7000-8000-000000000002', NULL),
             ('e0000000-0000-7000-8000-000000000203', 'EXPENSE',  140.00, 2,  5, 'Electricity bill',     'c0000000-0000-7000-8000-000000000011', NULL),
             ('e0000000-0000-7000-8000-000000000204', 'EXPENSE',   40.00, 2,  8, 'Water bill',           'c0000000-0000-7000-8000-000000000012', NULL),
             ('e0000000-0000-7000-8000-000000000205', 'EXPENSE',   80.00, 2,  1, 'Internet plan',        'c0000000-0000-7000-8000-000000000013', NULL),
             ('e0000000-0000-7000-8000-000000000206', 'EXPENSE',   90.00, 2,  2, 'Monthly transit pass', 'c0000000-0000-7000-8000-000000000003', NULL),
             ('e0000000-0000-7000-8000-000000000207', 'EXPENSE',   85.00, 2, 18, 'Concert',              'c0000000-0000-7000-8000-000000000004', NULL),
             ('e0000000-0000-7000-8000-000000000208', 'TRANSFER',  30.00, 2, 25, 'Cover the heating',    'c0000000-0000-7000-8000-000000000003', 'c0000000-0000-7000-8000-000000000011'),
             -- M3
             ('e0000000-0000-7000-8000-000000000301', 'EXPENSE',  410.00, 3, 10, 'Monthly shop',         'c0000000-0000-7000-8000-000000000002', NULL),
             ('e0000000-0000-7000-8000-000000000302', 'EXPENSE',   95.00, 3,  5, 'Electricity bill',     'c0000000-0000-7000-8000-000000000011', NULL),
             ('e0000000-0000-7000-8000-000000000303', 'EXPENSE',   80.00, 3,  1, 'Internet plan',        'c0000000-0000-7000-8000-000000000013', NULL),
             ('e0000000-0000-7000-8000-000000000304', 'EXPENSE',  110.00, 3,  2, 'Monthly transit pass', 'c0000000-0000-7000-8000-000000000003', NULL),
             ('e0000000-0000-7000-8000-000000000305', 'EXPENSE',   40.00, 3, 21, 'Dentist co-pay',       'c0000000-0000-7000-8000-000000000005', NULL))
INSERT INTO transactions (id, user_id, type, amount, occurred_on, description, category_id, to_category_id)
SELECT t.id::uuid,
       'a0000000-0000-7000-8000-000000000002',
       t.type,
       t.amount,
       CASE t.month WHEN 1 THEN m.m1 WHEN 2 THEN m.m2 ELSE m.m3 END + (t.day - 1),
       t.description,
       t.category_id::uuid,
       t.to_category_id::uuid
FROM t
         CROSS JOIN m
ON CONFLICT (id) DO NOTHING;

-- One soft-deleted transaction: handy for checking that @SoftDelete hides it from JPA queries.
INSERT INTO transactions (id, user_id, type, amount, occurred_on, description, category_id, deleted_at)
VALUES ('e0000000-0000-7000-8000-000000000999', 'a0000000-0000-7000-8000-000000000002', 'EXPENSE', 999.00,
        (date_trunc('month', current_date) - interval '1 month')::date + 9,
        'Entered by mistake (soft-deleted)', 'c0000000-0000-7000-8000-000000000002', now())
ON CONFLICT (id) DO NOTHING;
