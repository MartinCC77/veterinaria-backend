-- Crea la base de datos y el usuario de la API (se ejecuta una sola vez).
-- Uso:  sudo mysql < docs/bd/crear-bd.sql
-- Cambia <clave-del-usuario-mysql> por la clave real ANTES de ejecutarlo y no la subas a Git.
--
-- Las tablas las crea solo la API al arrancar (spring.jpa.hibernate.ddl-auto=update) y,
-- si están vacías, carga los datos de demostración. El archivo schema.sql es una referencia
-- del modelo y sirve para crear las tablas a mano si se prefiere.

CREATE DATABASE IF NOT EXISTS veterinaria_db
  CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

CREATE USER IF NOT EXISTS 'veterinaria_app'@'localhost' IDENTIFIED BY '<clave-del-usuario-mysql>';
GRANT ALL PRIVILEGES ON veterinaria_db.* TO 'veterinaria_app'@'localhost';
FLUSH PRIVILEGES;
