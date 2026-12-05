-- Users: log in with email OR username; one role per user (RBAC).
CREATE TABLE users
(
    id            uuid         NOT NULL DEFAULT uuidv7(),
    email         varchar(255) NOT NULL,
    username      varchar(50)  NOT NULL,
    password      varchar(255) NOT NULL,              -- stores the HASH, e.g. "{bcrypt}$2a$10$..." - never the raw password
    first_name    varchar(100) NOT NULL,
    last_name     varchar(100),
    role_id       uuid         NOT NULL,              -- set by the app (registration -> USER)
    enabled       boolean      NOT NULL DEFAULT true, -- admin can block login
    created_at    timestamptz  NOT NULL DEFAULT now(),
    updated_at    timestamptz  NOT NULL DEFAULT now(),
    deleted_at    timestamptz,                        -- NULL = active (soft delete)

    CONSTRAINT pk_users PRIMARY KEY (id),
    CONSTRAINT fk_users_role FOREIGN KEY (role_id) REFERENCES roles (id),
    -- Must contain exactly one '@' and no whitespace -> can never collide with a username
    CONSTRAINT ck_users_email_format CHECK (email ~ '^[^@\s]+@[^@\s]+$' AND email IS NFC NORMALIZED),
    -- Whitelist: no '@' (keeps email/username login unambiguous), no spaces, no unicode lookalikes
    CONSTRAINT ck_users_username_format CHECK (username ~ '^[A-Za-z0-9._-]{3,50}$'),
    CONSTRAINT ck_users_password_not_blank CHECK (password <> ''),
    CONSTRAINT ck_users_first_name_not_blank
        CHECK (first_name = btrim(first_name) AND first_name <> '' AND first_name IS NFC NORMALIZED),
    CONSTRAINT ck_users_last_name_not_blank
        CHECK (last_name IS NULL OR (last_name = btrim(last_name) AND last_name <> '' AND last_name IS NFC NORMALIZED)),
    CONSTRAINT ck_users_timestamps_finite
        CHECK (isfinite(created_at) AND isfinite(updated_at) AND (deleted_at IS NULL OR isfinite(deleted_at)))
);

-- Case-insensitive uniqueness among active users (a deleted account's email/username can be reused)
CREATE UNIQUE INDEX ux_users_email ON users (lower(email)) WHERE deleted_at IS NULL;
CREATE UNIQUE INDEX ux_users_username ON users (lower(username)) WHERE deleted_at IS NULL;

-- FK index; also serves "is this role still assigned to anyone?"
CREATE INDEX ix_users_role ON users (role_id);
