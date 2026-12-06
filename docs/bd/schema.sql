-- Esquema de referencia de veterinaria_db (MySQL 8). Equivale a lo que genera la API
-- con Hibernate; el orden respeta las claves foráneas.
-- Uso (opcional):  sudo mysql veterinaria_db < docs/bd/schema.sql

CREATE TABLE IF NOT EXISTS usuarios (
  id          BIGINT AUTO_INCREMENT PRIMARY KEY,
  nombre      VARCHAR(100) NOT NULL,
  correo      VARCHAR(150) NOT NULL UNIQUE,
  contrasena  VARCHAR(100) NOT NULL,              -- hash BCrypt, nunca texto plano
  rol         VARCHAR(20)  NOT NULL,              -- administrador, recepcionista, veterinario o dueno
  telefono    VARCHAR(20),
  activo      BIT(1)       NOT NULL DEFAULT b'1'  -- una cuenta desactivada no puede iniciar sesión
);

CREATE TABLE IF NOT EXISTS categorias (
  id           BIGINT AUTO_INCREMENT PRIMARY KEY,
  nombre       VARCHAR(50) NOT NULL UNIQUE,
  descripcion  VARCHAR(200)
);

CREATE TABLE IF NOT EXISTS servicios (
  id             BIGINT AUTO_INCREMENT PRIMARY KEY,
  codigo         VARCHAR(20)  NOT NULL UNIQUE,
  categoria_id   BIGINT       NOT NULL,
  nombre         VARCHAR(100) NOT NULL,
  especie        VARCHAR(50)  NOT NULL,
  duracion       INT          NOT NULL,           -- minutos
  precio         INT          NOT NULL,
  oferta         BIT(1)       NOT NULL DEFAULT b'0',
  precio_oferta  INT,
  observaciones  VARCHAR(500),
  imagen         VARCHAR(200),
  FOREIGN KEY (categoria_id) REFERENCES categorias (id)
);

CREATE TABLE IF NOT EXISTS mascotas (
  id               BIGINT AUTO_INCREMENT PRIMARY KEY,
  dueno_id         BIGINT       NOT NULL,
  nombre           VARCHAR(100) NOT NULL,
  especie          VARCHAR(20)  NOT NULL,         -- perro, gato, conejo o ave
  raza             VARCHAR(60),
  sexo             VARCHAR(10),                   -- macho o hembra
  fecha_nacimiento DATE,
  observaciones    VARCHAR(300),
  creada_en        DATETIME(6)  NOT NULL,         -- sirve para contar pacientes nuevos
  FOREIGN KEY (dueno_id) REFERENCES usuarios (id)
);

CREATE TABLE IF NOT EXISTS citas (
  id           BIGINT AUTO_INCREMENT PRIMARY KEY,
  codigo       VARCHAR(20) UNIQUE,                -- VSM-000001
  usuario_id   BIGINT       NOT NULL,             -- el dueño
  mascota_id   BIGINT       NOT NULL,
  servicio_id  BIGINT       NOT NULL,
  fecha        DATE         NOT NULL,
  hora         VARCHAR(5)   NOT NULL,             -- HH:mm
  motivo       VARCHAR(500) NOT NULL,
  urgencia     BIT(1)       NOT NULL DEFAULT b'0',
  precio_final INT          NOT NULL,
  estado       VARCHAR(20)  NOT NULL,             -- pendiente, confirmada, reagendada o cancelada
  creada_en    DATETIME(6)  NOT NULL,
  FOREIGN KEY (usuario_id)  REFERENCES usuarios (id),
  FOREIGN KEY (mascota_id)  REFERENCES mascotas (id),
  FOREIGN KEY (servicio_id) REFERENCES servicios (id)
);

CREATE TABLE IF NOT EXISTS historial_citas (
  id        BIGINT AUTO_INCREMENT PRIMARY KEY,
  cita_id   BIGINT      NOT NULL,
  estado    VARCHAR(20) NOT NULL,
  nota      VARCHAR(200),
  actor_id  BIGINT,
  fecha     DATETIME(6) NOT NULL,
  FOREIGN KEY (cita_id)  REFERENCES citas (id),
  FOREIGN KEY (actor_id) REFERENCES usuarios (id)
);

CREATE TABLE IF NOT EXISTS atenciones (
  id               BIGINT AUTO_INCREMENT PRIMARY KEY,
  mascota_id       BIGINT        NOT NULL,
  cita_id          BIGINT        UNIQUE,          -- una cita se atiende una sola vez
  veterinario_id   BIGINT        NOT NULL,
  fecha            DATETIME(6)   NOT NULL,
  motivo           VARCHAR(500)  NOT NULL,
  diagnostico      VARCHAR(1000) NOT NULL,
  tratamiento      VARCHAR(1000),
  medicamentos     VARCHAR(500),
  proximo_control  DATE,
  peso_kg          DOUBLE,
  observaciones    VARCHAR(500),
  FOREIGN KEY (mascota_id)     REFERENCES mascotas (id),
  FOREIGN KEY (cita_id)        REFERENCES citas (id),
  FOREIGN KEY (veterinario_id) REFERENCES usuarios (id)
);

CREATE TABLE IF NOT EXISTS vacunas (
  id                 BIGINT AUTO_INCREMENT PRIMARY KEY,
  mascota_id         BIGINT       NOT NULL,
  atencion_id        BIGINT,
  nombre             VARCHAR(100) NOT NULL,
  fecha_aplicacion   DATE         NOT NULL,
  fecha_vencimiento  DATE,                        -- sin fecha, la vacuna no genera avisos
  registrada_por_id  BIGINT,
  FOREIGN KEY (mascota_id)        REFERENCES mascotas (id),
  FOREIGN KEY (atencion_id)       REFERENCES atenciones (id),
  FOREIGN KEY (registrada_por_id) REFERENCES usuarios (id)
);
