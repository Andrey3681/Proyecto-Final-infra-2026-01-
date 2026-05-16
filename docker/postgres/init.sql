-- ITAC — Inicialización de PostgreSQL (parte 1: esquema y datos)
-- La parte 2 (usuario exporter con env vars) está en 02-exporter-user.sh

CREATE SCHEMA IF NOT EXISTS itac;

CREATE TABLE IF NOT EXISTS itac.empleados (
    id        SERIAL PRIMARY KEY,
    nombre    VARCHAR(120) NOT NULL,
    rol       VARCHAR(60)  NOT NULL,
    correo    VARCHAR(160) UNIQUE,
    activo    BOOLEAN DEFAULT TRUE,
    creado_en TIMESTAMP DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS itac.activos (
    id           SERIAL PRIMARY KEY,
    nombre       VARCHAR(120) NOT NULL,
    tipo         VARCHAR(40),
    responsable  INTEGER REFERENCES itac.empleados(id),
    ubicacion    VARCHAR(60),
    creado_en    TIMESTAMP DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS itac.bitacora (
    id        SERIAL PRIMARY KEY,
    evento    VARCHAR(160) NOT NULL,
    severidad VARCHAR(20)  CHECK (severidad IN ('info','warn','error')),
    actor     VARCHAR(60),
    creado_en TIMESTAMP DEFAULT NOW()
);

INSERT INTO itac.empleados (nombre, rol, correo) VALUES
    ('Ana Rodríguez',  'Ingeniera Infra', 'ana.r@itac.local'),
    ('Carlos Pérez',   'DBA',             'carlos.p@itac.local'),
    ('Lina Gómez',     'Seguridad',       'lina.g@itac.local')
ON CONFLICT (correo) DO NOTHING;

INSERT INTO itac.activos (nombre, tipo, responsable, ubicacion) VALUES
    ('Servidor producción', 'VM',     1, 'Datacenter Bogotá'),
    ('Base de datos',       'DB',     2, 'ITACNET 172.20.0.20'),
    ('Firewall perimetral', 'NetSec', 3, 'DMZ')
ON CONFLICT DO NOTHING;

INSERT INTO itac.bitacora (evento, severidad, actor) VALUES
    ('Stack ITAC desplegado',       'info', 'sistema'),
    ('Backup nocturno completado',  'info', 'cron');
