#!/usr/bin/env bash
# Compila el backend, reinicia el servicio y espera a que responda
set -e
cd "$(dirname "$0")/.."
./mvnw -q -DskipTests package
sudo systemctl restart veterinaria-backend
echo "Esperando a que la API arranque..."
for i in $(seq 1 40); do
  codigo=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:8080/api/v1/servicios || true)
  if [ "$codigo" = "200" ]; then
    echo "API lista (HTTP 200)"
    exit 0
  fi
  sleep 3
done
echo "La API no respondió. Revisa: sudo journalctl -u veterinaria-backend -n 40 --no-pager"
exit 1
