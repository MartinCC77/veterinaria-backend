#!/usr/bin/env bash
# Borra y vuelve a crear la base de datos vacía. Los datos de demostración se cargan solos
# la próxima vez que arranque la API. Después corre ./scripts/desplegar.sh
set -e
sudo systemctl stop veterinaria-backend || true
sudo mysql -e "DROP DATABASE IF EXISTS veterinaria_db; CREATE DATABASE veterinaria_db CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
echo "Base de datos reiniciada. Ahora corre: ./scripts/desplegar.sh"
