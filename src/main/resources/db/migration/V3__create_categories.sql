-- Categories: owned by a user; optional parent (sub-categories). Max 2 levels, enforced by the DB.
CREATE TABLE categories
(
    id             uuid           NOT NULL DEFAULT uuidv7(),
    user_id        uuid           NOT NULL,
    parent_id      uuid,                   -- NULL = top-level category
    name           varchar(100)   NOT NULL,
    monthly_budget numeric(12, 2),         -- NULL = no budget (no budget status)
    created_at     timestamptz    NOT NULL DEFAULT now(),
    updated_at     timestamptz    NOT NULL DEFAULT now(),
    deleted_at     timestamptz,

    -- Helper columns for the "parent must be top-level" rule. Computed by Postgres, NOT mapped in the entity.
    is_root        boolean GENERATED ALWAYS AS (parent_id IS NULL) STORED,
    parent_is_root boolean GENERATED ALWAYS AS (CASE WHEN parent_id IS NOT NULL THEN true END) STORED,

    CONSTRAINT pk_categories PRIMARY KEY (id),
    -- Target for transactions' composite FKs: "this category exists AND belongs to that user"
    CONSTRAINT uq_categories_id_user UNIQUE (id, user_id),
    -- Target for the parent FK: "... AND is top-level"
    CONSTRAINT uq_categories_id_user_root UNIQUE (id, user_id, is_root),
    CONSTRAINT fk_categories_user FOREIGN KEY (user_id) REFERENCES users (id),
    -- Parent must exist, belong to the same user, AND be top-level.
    -- => max 2 levels and no cycles (A->B->A is impossible). Not checked when parent_id is NULL.
    CONSTRAINT fk_categories_parent
        FOREIGN KEY (parent_id, user_id, parent_is_root) REFERENCES categories (id, user_id, is_root),
    CONSTRAINT ck_categories_not_own_parent CHECK (parent_id <> id),
    CONSTRAINT ck_categories_name_not_blank
        CHECK (name = btrim(name) AND name <> '' AND name IS NFC NORMALIZED),
    -- 'NaN' compares greater than every number in Postgres, so ">= 0" alone lets it through
    CONSTRAINT ck_categories_budget_valid CHECK (monthly_budget >= 0 AND monthly_budget <> 'NaN'),
    CONSTRAINT ck_categories_timestamps_finite
        CHECK (isfinite(created_at) AND isfinite(updated_at) AND (deleted_at IS NULL OR isfinite(deleted_at)))
);

-- Top-level names unique per user; sub-category names unique within their parent
CREATE UNIQUE INDEX ux_categories_top_name
    ON categories (user_id, lower(name))
    WHERE parent_id IS NULL AND deleted_at IS NULL;

CREATE UNIQUE INDEX ux_categories_sub_name
    ON categories (user_id, parent_id, lower(name))
    WHERE parent_id IS NOT NULL AND deleted_at IS NULL;

-- List a user's categories (top-level + sub); FK index for user_id
CREATE INDEX ix_categories_user ON categories (user_id) WHERE deleted_at IS NULL;

-- Children of a category; FK index for parent_id
CREATE INDEX ix_categories_parent ON categories (parent_id) WHERE deleted_at IS NULL;
