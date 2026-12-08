-- =====================================================
-- QA Smart Generator AI - Esquema inicial (PostgreSQL)
-- Ejecutar con pgAdmin (Query Tool) o con: psql -f schema.sql
-- =====================================================

-- Tipos fijos (evitan valores inválidos)
CREATE TYPE user_role    AS ENUM ('admin', 'qa_lead', 'qa_analyst', 'viewer');
CREATE TYPE test_type    AS ENUM ('functional', 'regression');
CREATE TYPE test_status  AS ENUM ('draft', 'approved', 'obsolete');
CREATE TYPE priority_lvl AS ENUM ('low', 'medium', 'high', 'critical');

-- -----------------------------------------------------
-- USUARIOS (alimenta el login)
-- La contraseña NUNCA se guarda en texto plano: solo el hash (bcrypt/argon2)
-- -----------------------------------------------------
CREATE TABLE users (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    email           VARCHAR(255) NOT NULL UNIQUE,
    full_name       VARCHAR(150) NOT NULL,
    password_hash   TEXT NOT NULL,
    role            user_role NOT NULL DEFAULT 'qa_analyst',
    is_active       BOOLEAN NOT NULL DEFAULT TRUE,
    failed_attempts INT NOT NULL DEFAULT 0,       -- bloqueo por intentos fallidos
    locked_until    TIMESTAMPTZ,
    last_login_at   TIMESTAMPTZ,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT email_corporativo CHECK (email ~* '^[^@\s]+@mapfre\.com$')
);

-- -----------------------------------------------------
-- PROYECTOS / APLICACIONES a probar
-- -----------------------------------------------------
CREATE TABLE projects (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name        VARCHAR(150) NOT NULL UNIQUE,
    description TEXT,
    owner_id    UUID NOT NULL REFERENCES users(id),
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- -----------------------------------------------------
-- REQUERIMIENTOS / HISTORIAS DE USUARIO (insumo de la IA)
-- -----------------------------------------------------
CREATE TABLE requirements (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    project_id  UUID NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
    code        VARCHAR(50),                      -- ej. HU-123 o ticket de Jira
    title       VARCHAR(255) NOT NULL,
    description TEXT NOT NULL,
    acceptance_criteria TEXT,
    created_by  UUID NOT NULL REFERENCES users(id),
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- -----------------------------------------------------
-- SOLICITUDES DE GENERACIÓN CON IA (trazabilidad)
-- -----------------------------------------------------
CREATE TABLE ai_generations (
    id             UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    requirement_id UUID NOT NULL REFERENCES requirements(id) ON DELETE CASCADE,
    requested_by   UUID NOT NULL REFERENCES users(id),
    test_type      test_type NOT NULL,
    model_name     VARCHAR(100),
    prompt_used    TEXT,
    raw_response   JSONB,                         -- respuesta completa de la IA
    created_at     TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- -----------------------------------------------------
-- CASOS DE PRUEBA
-- -----------------------------------------------------
CREATE TABLE test_cases (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    requirement_id  UUID NOT NULL REFERENCES requirements(id) ON DELETE CASCADE,
    generation_id   UUID REFERENCES ai_generations(id) ON DELETE SET NULL,
    code            VARCHAR(50),                  -- ej. CP-001
    title           VARCHAR(255) NOT NULL,
    type            test_type NOT NULL,
    priority        priority_lvl NOT NULL DEFAULT 'medium',
    status          test_status NOT NULL DEFAULT 'draft',  -- la IA propone, una persona aprueba
    preconditions   TEXT,
    expected_result TEXT NOT NULL,
    generated_by_ai BOOLEAN NOT NULL DEFAULT TRUE,
    reviewed_by     UUID REFERENCES users(id),
    created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- -----------------------------------------------------
-- PASOS de cada caso de prueba
-- -----------------------------------------------------
CREATE TABLE test_steps (
    id             UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    test_case_id   UUID NOT NULL REFERENCES test_cases(id) ON DELETE CASCADE,
    step_number    INT NOT NULL,
    action         TEXT NOT NULL,
    expected_result TEXT,
    UNIQUE (test_case_id, step_number)
);

-- -----------------------------------------------------
-- AUDITORÍA (quién hizo qué y cuándo)
-- -----------------------------------------------------
CREATE TABLE audit_log (
    id         BIGSERIAL PRIMARY KEY,
    user_id    UUID REFERENCES users(id),
    action     VARCHAR(100) NOT NULL,             -- ej. 'login', 'approve_test_case'
    entity     VARCHAR(50),
    entity_id  UUID,
    ip_address INET,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Índices para consultas frecuentes
CREATE INDEX idx_requirements_project ON requirements(project_id);
CREATE INDEX idx_test_cases_req       ON test_cases(requirement_id);
CREATE INDEX idx_test_cases_type      ON test_cases(type, status);
CREATE INDEX idx_audit_user_date      ON audit_log(user_id, created_at DESC);


-- Crear un usuario para la aplicación

--El usuario postgres es el administrador total. Tu backend no debe usarlo, sino uno con permisos limitados.


CREATE ROLE qa_app LOGIN PASSWORD 'Crema123';

GRANT CONNECT ON DATABASE qa_smart_generator TO qa_app;
GRANT USAGE ON SCHEMA public TO qa_app;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO qa_app;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO qa_app;

ALTER ROLE qa_app PASSWORD 'Crema123';


-- Crear primer usuario

CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- Insertar el usuario con tu correo, tu nombre, la contraseña encriptada y el rol de admin
INSERT INTO users (email, full_name, password_hash, role)
VALUES (
  'extkgjc@mapfre.com',
  'Kevin',
  crypt('Crema123', gen_salt('bf', 12)),
  'admin'
);

-- MODIFICAR DATOS DE USUARIO

UPDATE users
SET full_name = 'Kevin Jimenez Chacon'
WHERE email = 'extkgjc@mapfre.com';


SELECT id, email, full_name, role, is_active, created_at FROM users;
