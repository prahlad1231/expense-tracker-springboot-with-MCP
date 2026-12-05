CREATE TABLE permissions
(
    name        varchar(50)  NOT NULL,
    description varchar(255) NOT NULL,

    CONSTRAINT pk_permissions PRIMARY KEY (name),
    CONSTRAINT ck_permissions_name_format CHECK (name ~ '^[A-Z][A-Z0-9_]*$'),
    CONSTRAINT ck_permissions_description_not_blank CHECK (description = btrim(description) AND description <> '')
);

-- Roles: managed by admins at runtime.
CREATE TABLE roles
(
    id          uuid         NOT NULL DEFAULT uuidv7(),
    name        varchar(50)  NOT NULL,
    description varchar(255),
    system_role boolean      NOT NULL DEFAULT false, -- USER/ADMIN: cannot be deleted/renamed
    created_at  timestamptz  NOT NULL DEFAULT now(),
    updated_at  timestamptz  NOT NULL DEFAULT now(),
    deleted_at  timestamptz,

    CONSTRAINT pk_roles PRIMARY KEY (id),
    CONSTRAINT ck_roles_name_format CHECK (name ~ '^[A-Z][A-Z0-9_]*$'), -- e.g. AUDITOR, SUPPORT_AGENT
    CONSTRAINT ck_roles_description_not_blank
        CHECK (description IS NULL OR (description = btrim(description) AND description <> '')),
    CONSTRAINT ck_roles_timestamps_finite
        CHECK (isfinite(created_at) AND isfinite(updated_at) AND (deleted_at IS NULL OR isfinite(deleted_at)))
);

CREATE UNIQUE INDEX ux_roles_name ON roles (name) WHERE deleted_at IS NULL;

-- Join table: which permissions each role has (@ManyToMany Role <-> Permission)
CREATE TABLE role_permissions
(
    role_id         uuid        NOT NULL,
    permission_code varchar(50) NOT NULL,

    CONSTRAINT pk_role_permissions PRIMARY KEY (role_id, permission_code),
    CONSTRAINT fk_role_permissions_role
        FOREIGN KEY (role_id) REFERENCES roles (id),
    CONSTRAINT fk_role_permissions_permission
        FOREIGN KEY (permission_code) REFERENCES permissions (name)
);

-- Reference data: the app can't work without these rows, so they live in the migration.
INSERT INTO permissions (name, description)
VALUES ('CATEGORY_READ', 'View own categories'),
       ('CATEGORY_WRITE', 'Create, update and delete own categories'),
       ('TRANSACTION_READ', 'View own transactions'),
       ('TRANSACTION_WRITE', 'Create, update and delete own transactions'),
       ('REPORT_READ', 'View own reports and budget status'),
       ('USER_MANAGE', 'List users, enable/disable them and assign roles'),
       ('ROLE_MANAGE', 'Create and edit roles and their permissions');

INSERT INTO roles (name, description, system_role)
VALUES ('USER', 'Regular user', true),
       ('ADMIN', 'Administrator', true);

-- USER gets the data permissions; ADMIN gets everything
INSERT INTO role_permissions (role_id, permission_code)
SELECT r.id, p.name
FROM roles r
         CROSS JOIN permissions p
WHERE (r.name = 'USER' AND p.name IN ('CATEGORY_READ', 'CATEGORY_WRITE',
                                      'TRANSACTION_READ', 'TRANSACTION_WRITE', 'REPORT_READ'))
   OR r.name = 'ADMIN';
