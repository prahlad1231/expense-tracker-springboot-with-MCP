-- Transactions: EXPENSE (spending in a category) or TRANSFER (moves that month's budget between two categories).
CREATE TABLE transactions
(
    id             uuid           NOT NULL DEFAULT uuidv7(),
    user_id        uuid           NOT NULL,
    type           varchar(20)    NOT NULL,
    amount         numeric(12, 2) NOT NULL, -- always positive; type gives the meaning
    occurred_on    date           NOT NULL,
    description    varchar(255),
    category_id    uuid           NOT NULL, -- EXPENSE: where it was spent; TRANSFER: source
    to_category_id uuid,                    -- TRANSFER only: target
    created_at     timestamptz    NOT NULL DEFAULT now(),
    updated_at     timestamptz    NOT NULL DEFAULT now(),
    deleted_at     timestamptz,

    CONSTRAINT pk_transactions PRIMARY KEY (id),
    CONSTRAINT fk_transactions_user FOREIGN KEY (user_id) REFERENCES users (id),
    -- Composite FKs: the categories must belong to the same user as the transaction
    CONSTRAINT fk_transactions_category
        FOREIGN KEY (category_id, user_id) REFERENCES categories (id, user_id),
    CONSTRAINT fk_transactions_to_category
        FOREIGN KEY (to_category_id, user_id) REFERENCES categories (id, user_id),
    CONSTRAINT ck_transactions_type CHECK (type IN ('EXPENSE', 'TRANSFER')),
    -- 'NaN' compares greater than every number in Postgres, so "> 0" alone lets it through
    CONSTRAINT ck_transactions_amount_positive CHECK (amount > 0 AND amount <> 'NaN'),
    -- Sane range: also rejects 'infinity' and dates Java's LocalDate/month logic can't handle well
    CONSTRAINT ck_transactions_occurred_on_range CHECK (occurred_on BETWEEN DATE '1900-01-01' AND DATE '2999-12-31'),
    CONSTRAINT ck_transactions_description_not_blank
        CHECK (description IS NULL OR (description = btrim(description) AND description <> '')),
    CONSTRAINT ck_transactions_timestamps_finite
        CHECK (isfinite(created_at) AND isfinite(updated_at) AND (deleted_at IS NULL OR isfinite(deleted_at))),
    -- Only transfers have a target category, and every transfer has one
    CONSTRAINT ck_transactions_transfer_target CHECK ((type = 'TRANSFER') = (to_category_id IS NOT NULL)),
    CONSTRAINT ck_transactions_transfer_distinct CHECK (to_category_id <> category_id)
);

-- Monthly summary for a user (all categories); also the FK index for user_id
CREATE INDEX ix_transactions_user_occurred
    ON transactions (user_id, occurred_on)
    WHERE deleted_at IS NULL;

-- Budget check / filter for one category in a period; also covers the (category_id, user_id) FK
CREATE INDEX ix_transactions_user_category_occurred
    ON transactions (user_id, category_id, occurred_on)
    WHERE deleted_at IS NULL;

-- Transfers into a category; FK index for to_category_id (only rows that have one)
CREATE INDEX ix_transactions_to_category
    ON transactions (to_category_id)
    WHERE to_category_id IS NOT NULL AND deleted_at IS NULL;
