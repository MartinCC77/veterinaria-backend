#!/usr/bin/env bash
# Pruebas de integración de la API de Veterinaria San Marcos.
# Uso:  ./scripts/pruebas-integracion.sh [URL_BASE]
# Requiere curl y python3, y la API corriendo con los 4 usuarios de demostración
# (administrador, recepcionista, veterinario y dueño).
# Todo lo que crea lleva el prefijo "PRB-" o "prueba-" para poder limpiarlo después.

BASE="${1:-http://localhost:8080/api/v1}"
TMP=$(mktemp)
TOTAL=0
FALLAS=0
ID_PRUEBA=$(date +%s)

# ---------- utilidades ----------

# Saca un campo de un JSON que llega por la entrada estándar. Ej: extraer "['token']"
extraer() {
  python3 -c "import sys,json;d=json.load(sys.stdin);print(eval('d'+sys.argv[1]))" "$1"
}

# req METODO RUTA [TOKEN] [CUERPO]: llama a la API; deja el código HTTP en STATUS y el cuerpo en RESP
req() {
  local metodo="$1" ruta="$2" token="$3" cuerpo="$4"
  local args=(-s -o "$TMP" -w '%{http_code}' -X "$metodo" "$BASE$ruta" -H 'Content-Type: application/json')
  [ -n "$token" ] && args+=(-H "Authorization: Bearer $token")
  [ -n "$cuerpo" ] && args+=(-d "$cuerpo")
  STATUS=$(curl "${args[@]}")
  RESP=$(cat "$TMP")
}

# check "descripción" CODIGO_ESPERADO [TEXTO_QUE_DEBE_APARECER_EN_LA_RESPUESTA]
check() {
  TOTAL=$((TOTAL + 1))
  local ok=1
  [ "$STATUS" = "$2" ] || ok=0
  if [ -n "$3" ] && ! echo "$RESP" | grep -q -- "$3"; then ok=0; fi
  if [ "$ok" = 1 ]; then
    printf 'PASS   %02d  %-72s HTTP %s\n' "$TOTAL" "$1" "$STATUS"
  else
    FALLAS=$((FALLAS + 1))
    printf 'FALLA  %02d  %-72s esperado %s, obtenido %s\n' "$TOTAL" "$1" "$2" "$STATUS"
    echo "           respuesta: $RESP"
  fi
}

# verificar "descripción" 1|0: para comprobaciones que no son solo un código HTTP
verificar() {
  TOTAL=$((TOTAL + 1))
  if [ "$2" = "1" ]; then
    printf 'PASS   %02d  %s\n' "$TOTAL" "$1"
  else
    FALLAS=$((FALLAS + 1))
    printf 'FALLA  %02d  %s\n' "$TOTAL" "$1"
  fi
}

seccion() {
  echo
  echo "== $1"
}

# Devuelve el JSON del login
iniciar() {
  curl -s -X POST "$BASE/auth/login" -H 'Content-Type: application/json' \
    -d "{\"correo\":\"$1\",\"contrasena\":\"$2\"}"
}

# ---------- preparación ----------
echo "Pruebas de integración contra $BASE"
echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S')"

L=$(iniciar admin@sanmarcos.cl admin123)
ADMIN_T=$(echo "$L" | extraer "['token']" 2>/dev/null)
ADMIN_ID=$(echo "$L" | extraer "['usuario']['id']" 2>/dev/null)
L=$(iniciar recepcion@sanmarcos.cl recep123)
RECEP_T=$(echo "$L" | extraer "['token']" 2>/dev/null)
L=$(iniciar vet@sanmarcos.cl vet12345)
VET_T=$(echo "$L" | extraer "['token']" 2>/dev/null)
L=$(iniciar juan@correo.cl dueno123)
JUAN_T=$(echo "$L" | extraer "['token']" 2>/dev/null)
JUAN_ID=$(echo "$L" | extraer "['usuario']['id']" 2>/dev/null)

if [ -z "$ADMIN_T" ] || [ -z "$RECEP_T" ] || [ -z "$VET_T" ] || [ -z "$JUAN_T" ]; then
  echo "No se pudo iniciar sesión con los usuarios de demostración. ¿Está corriendo la API en $BASE?"
  exit 1
fi

CORREO_A="prueba-a-$ID_PRUEBA@test.cl"
CORREO_B="prueba-b-$ID_PRUEBA@test.cl"
CORREO_C="prueba-c-$ID_PRUEBA@test.cl"
CODIGO="PRB-$((ID_PRUEBA % 100000))"
CODIGO2="PRB2-$((ID_PRUEBA % 100000))"
# Fecha futura al azar para no chocar con citas confirmadas de otras ejecuciones
FECHA=$(printf '2027-%02d-%02d' $((RANDOM % 12 + 1)) $((RANDOM % 28 + 1)))

# ---------- A. Autenticación y JWT ----------
seccion "A. Autenticación y JWT"

req POST /auth/login "" '{"correo":"admin@sanmarcos.cl","contrasena":"admin123"}'
check "Login con credenciales correctas entrega el token" 200 '"token"'

req POST /auth/login "" '{"correo":"admin@sanmarcos.cl","contrasena":"incorrecta"}'
check "Login con clave incorrecta responde 401 con mensaje genérico" 401 'Correo o contraseña incorrectos'

req POST /auth/login "" '{"correo":"noexiste@correo.cl","contrasena":"admin123"}'
check "Login con correo inexistente responde el mismo mensaje genérico" 401 'Correo o contraseña incorrectos'

req POST /auth/login "" '{}'
check "Login sin datos responde 400 (validación)" 400

req POST /auth/registro "" "{\"nombre\":\"Prueba A\",\"correo\":\"$CORREO_A\",\"contrasena\":\"clave123\"}"
check "Registro de un dueño nuevo responde 201 con rol dueno" 201 '"rol":"dueno"'

req POST /auth/registro "" "{\"nombre\":\"Prueba B\",\"correo\":\"$CORREO_B\",\"contrasena\":\"clave123\",\"rol\":\"administrador\"}"
check "Registro que intenta asignarse el rol administrador: el servidor lo ignora" 201 '"rol":"dueno"'

req POST /auth/registro "" "{\"nombre\":\"Prueba A\",\"correo\":\"$CORREO_A\",\"contrasena\":\"clave123\"}"
check "Registro con correo repetido responde 409" 409

req POST /auth/registro "" "{\"nombre\":\"Prueba D\",\"correo\":\"prueba-d-$ID_PRUEBA@test.cl\",\"contrasena\":\"123\"}"
check "Registro con contraseña muy corta responde 400" 400

req GET /usuarios ""
check "Ruta protegida sin token responde 401" 401

ALTERADO="${ADMIN_T:0:${#ADMIN_T}-4}AAAA"
req GET /usuarios "$ALTERADO"
check "Token con la firma alterada responde 401" 401

L=$(iniciar "$CORREO_A" clave123)
A_T=$(echo "$L" | extraer "['token']" 2>/dev/null)
A_ID=$(echo "$L" | extraer "['usuario']['id']" 2>/dev/null)

# ---------- B. Roles y propiedad de los datos ----------
seccion "B. Roles y propiedad de los datos"

req GET /usuarios "$JUAN_T"
check "Un dueño no puede listar usuarios (403)" 403

req GET /usuarios "$RECEP_T"
check "La recepcionista no puede listar usuarios (403)" 403

req GET /usuarios "$ADMIN_T"
check "El administrador lista usuarios (200)" 200

req GET "/usuarios/$A_ID" "$A_T"
check "Un usuario consulta su propia cuenta (200)" 200

req GET "/usuarios/$ADMIN_ID" "$A_T"
check "Cambiar el id en la URL no permite ver la cuenta de otra persona (403)" 403

req PUT "/usuarios/$A_ID" "$A_T" "{\"nombre\":\"Prueba A\",\"correo\":\"$CORREO_A\",\"rol\":\"administrador\"}"
check "Un dueño no puede cambiarse el rol a administrador (403)" 403

req DELETE "/usuarios/$ADMIN_ID" "$JUAN_T"
check "Un dueño no puede eliminar usuarios (403)" 403

# ---------- C. CRUD de usuarios ----------
seccion "C. CRUD de usuarios (administrador)"

req POST /usuarios "$ADMIN_T" "{\"nombre\":\"Prueba C\",\"correo\":\"$CORREO_C\",\"contrasena\":\"clave123\",\"rol\":\"recepcionista\"}"
check "Crear usuario con rol recepcionista (201)" 201 '"rol":"recepcionista"'
C_ID=$(echo "$RESP" | extraer "['id']" 2>/dev/null)

req POST /usuarios "$ADMIN_T" "{\"nombre\":\"Prueba C\",\"correo\":\"$CORREO_C\",\"contrasena\":\"clave123\",\"rol\":\"dueno\"}"
check "Crear usuario con correo repetido (409)" 409

req POST /usuarios "$ADMIN_T" "{\"nombre\":\"Prueba E\",\"correo\":\"prueba-e-$ID_PRUEBA@test.cl\",\"contrasena\":\"clave123\",\"rol\":\"superman\"}"
check "Crear usuario con un rol inexistente (400)" 400

req PUT "/usuarios/$C_ID" "$ADMIN_T" "{\"nombre\":\"Prueba C editada\",\"correo\":\"$CORREO_C\",\"rol\":\"dueno\"}"
check "Modificar nombre y rol de un usuario (200)" 200 'Prueba C editada'

req GET /usuarios/999999 "$ADMIN_T"
check "Consultar un usuario inexistente (404)" 404

req DELETE "/usuarios/$ADMIN_ID" "$ADMIN_T"
check "El administrador no puede eliminar su propia cuenta (409)" 409

req DELETE "/usuarios/$C_ID" "$ADMIN_T"
check "Eliminar un usuario (204)" 204

# ---------- D. Catálogo de servicios ----------
seccion "D. Catálogo de servicios"

req GET /servicios ""
check "Listar servicios es público (200)" 200 '"codigo"'

req GET /servicios/1 ""
check "Ver el detalle de un servicio es público (200)" 200

req GET /servicios/999999 ""
check "Servicio inexistente (404)" 404

SERV="{\"codigo\":\"$CODIGO\",\"categoria\":\"Consulta\",\"nombre\":\"Servicio de prueba\",\"especie\":\"Todas\",\"duracion\":30,\"precio\":20000,\"oferta\":false,\"observaciones\":\"Prueba\",\"imagen\":\"/Imagenes/prueba.jpg\"}"

req POST /servicios "" "$SERV"
check "Crear servicio sin sesión (401)" 401

req POST /servicios "$JUAN_T" "$SERV"
check "Un dueño no puede crear servicios (403)" 403

req POST /servicios "$ADMIN_T" "$SERV"
check "El administrador crea un servicio (201)" 201 "$CODIGO"
S_ID=$(echo "$RESP" | extraer "['id']" 2>/dev/null)

req POST /servicios "$ADMIN_T" "$SERV"
check "Crear servicio con código repetido (409)" 409

req POST /servicios "$ADMIN_T" "{\"codigo\":\"$CODIGO2\",\"categoria\":\"Consulta\",\"nombre\":\"Oferta invalida\",\"especie\":\"Todas\",\"duracion\":30,\"precio\":20000,\"oferta\":true,\"precioOferta\":30000,\"observaciones\":\"x\",\"imagen\":\"/Imagenes/x.jpg\"}"
check "Oferta con precio mayor al normal (400)" 400 'menor al precio normal'

req PUT "/servicios/$S_ID" "$ADMIN_T" "{\"codigo\":\"$CODIGO\",\"categoria\":\"Consulta\",\"nombre\":\"Servicio de prueba editado\",\"especie\":\"Todas\",\"duracion\":45,\"precio\":22000,\"oferta\":true,\"precioOferta\":15000,\"observaciones\":\"Prueba\",\"imagen\":\"/Imagenes/prueba.jpg\"}"
check "Modificar un servicio y ponerlo en oferta (200)" 200 '"precioOferta":15000'

req DELETE "/servicios/$S_ID" "$ADMIN_T"
check "Eliminar un servicio sin citas (204)" 204

# ---------- E. Citas y regla de negocio ----------
seccion "E. Citas y regla de negocio (horario ocupado = 409)"

req GET /citas ""
check "Listar citas sin sesión (401)" 401

# Las citas se piden con el id de una mascota ya registrada (ya no existe el formato antiguo)
req POST /mascotas "$JUAN_T" '{"nombre":"PRB-Cachulo","especie":"perro","raza":"Mestizo","sexo":"macho"}'
check "El dueño registra una mascota (201)" 201 'PRB-Cachulo'
M_JUAN=$(echo "$RESP" | extraer "['id']" 2>/dev/null)

req POST /mascotas "$A_T" '{"nombre":"PRB-Luna","especie":"gato"}'
check "Otro dueño registra su mascota (201)" 201 'PRB-Luna'
M_A=$(echo "$RESP" | extraer "['id']" 2>/dev/null)

CITA_A="{\"mascotaId\":$M_JUAN,\"servicioId\":1,\"fecha\":\"$FECHA\",\"hora\":\"10:00\",\"motivo\":\"Control general\",\"urgencia\":true}"
req POST /citas "$JUAN_T" "$CITA_A"
check "Solicitar cita de urgencia: queda pendiente y el servidor calcula \$28.000" 201 '"precioFinal":28000'
ID_A=$(echo "$RESP" | extraer "['id']" 2>/dev/null)
verificar "La cita queda a nombre del usuario del token" "$(echo "$RESP" | python3 -c "import sys,json;print(1 if json.load(sys.stdin)['usuarioId']==$JUAN_ID else 0)")"

req POST /citas "$JUAN_T" "{\"mascotaId\":$M_JUAN,\"servicioId\":1,\"fecha\":\"2020-01-01\",\"hora\":\"10:00\",\"motivo\":\"Control\"}"
check "Fecha anterior a hoy (400)" 400 'anterior a hoy'

req POST /citas "$JUAN_T" "{\"mascotaId\":$M_JUAN,\"servicioId\":1,\"fecha\":\"$FECHA\",\"hora\":\"08:00\",\"motivo\":\"Control\"}"
check "Hora fuera del horario de atención (400)" 400

req POST /mascotas "$JUAN_T" '{"nombre":"PRB-Dragon","especie":"dragon"}'
check "Mascota con una especie no permitida (400)" 400

req POST /citas "$JUAN_T" "{\"mascotaId\":$M_JUAN,\"servicioId\":999999,\"fecha\":\"$FECHA\",\"hora\":\"10:00\",\"motivo\":\"Control\"}"
check "Servicio inexistente (400)" 400

CITA_B="{\"mascotaId\":$M_A,\"servicioId\":1,\"fecha\":\"$FECHA\",\"hora\":\"10:00\",\"motivo\":\"Revision\",\"urgencia\":false}"
req POST /citas "$A_T" "$CITA_B"
check "Otro dueño pide cita en el mismo horario: queda pendiente (201)" 201 '"estado":"pendiente"'
ID_B=$(echo "$RESP" | extraer "['id']" 2>/dev/null)

req PATCH "/citas/$ID_A/confirmar" "$JUAN_T"
check "Un dueño no puede confirmar citas (403)" 403

req PATCH "/citas/$ID_A/confirmar" "$RECEP_T"
check "La recepcionista confirma la primera cita (200)" 200 '"estado":"confirmada"'

req PATCH "/citas/$ID_B/confirmar" "$RECEP_T"
check "Confirmar otra cita en el mismo horario: CONFLICTO (409)" 409 'horario ya está ocupado'

req GET /citas "$JUAN_T"
verificar "Un dueño solo ve sus propias citas" "$(echo "$RESP" | python3 -c "import sys,json;d=json.load(sys.stdin);print(1 if len(d)>0 and all(c['usuarioId']==$JUAN_ID for c in d) else 0)")"

req GET "/citas/$ID_B" "$JUAN_T"
check "Un dueño no puede ver la cita de otra persona (403)" 403

req GET /citas "$RECEP_T"
verificar "La recepcionista ve las citas de todos" "$(echo "$RESP" | python3 -c "import sys,json;d=json.load(sys.stdin);print(1 if len({c['usuarioId'] for c in d})>=2 else 0)")"

req GET "/citas?estado=pendiente" "$RECEP_T"
check "Filtrar citas por estado (200)" 200

req GET "/citas?estado=inexistente" "$RECEP_T"
check "Filtrar por un estado inválido (400)" 400

req PATCH "/citas/$ID_B/reagendar" "$RECEP_T" "{\"fecha\":\"$FECHA\",\"hora\":\"10:00\"}"
check "Reagendar a un horario ocupado (409)" 409

req PATCH "/citas/$ID_B/reagendar" "$RECEP_T" "{\"fecha\":\"$FECHA\",\"hora\":\"10:30\"}"
check "Reagendar a un horario libre (200)" 200 '"estado":"reagendada"'

req PATCH "/citas/$ID_A/cancelar" "$JUAN_T"
check "El dueño cancela su propia cita (200)" 200 '"estado":"cancelada"'

req PATCH "/citas/$ID_A/cancelar" "$JUAN_T"
check "Cancelar una cita ya cancelada (409)" 409

req PATCH "/citas/$ID_A/confirmar" "$RECEP_T"
check "Confirmar una cita cancelada (409)" 409

req PATCH "/citas/$ID_B/cancelar" "$JUAN_T"
check "Un dueño no puede cancelar la cita de otra persona (403)" 403

req DELETE /servicios/1 "$ADMIN_T"
check "Eliminar un servicio que tiene citas asociadas (409)" 409

# ---------- F. Categorías ----------
seccion "F. Categorías del catálogo"

req GET /categorias ""
check "Listar categorías es público (200)" 200 'Consulta'

CAT="PRB-Cat$((ID_PRUEBA % 100000))"
req POST /categorias "" "{\"nombre\":\"$CAT\",\"descripcion\":\"Prueba\"}"
check "Crear categoría sin sesión (401)" 401

req POST /categorias "$JUAN_T" "{\"nombre\":\"$CAT\",\"descripcion\":\"Prueba\"}"
check "Un dueño no puede crear categorías (403)" 403

req POST /categorias "$ADMIN_T" "{\"nombre\":\"$CAT\",\"descripcion\":\"Prueba\"}"
check "El administrador crea una categoría (201)" 201 "$CAT"
CAT_ID=$(echo "$RESP" | extraer "['id']" 2>/dev/null)

req POST /categorias "$ADMIN_T" "{\"nombre\":\"$CAT\"}"
check "Crear una categoría con nombre repetido (409)" 409

req PUT "/categorias/$CAT_ID" "$ADMIN_T" "{\"nombre\":\"$CAT-b\",\"descripcion\":\"Editada\"}"
check "Renombrar una categoría (200)" 200 "$CAT-b"

req GET /servicios/1 ""
CAT_SERV=$(echo "$RESP" | extraer "['categoriaId']" 2>/dev/null)
req DELETE "/categorias/$CAT_SERV" "$ADMIN_T"
check "Eliminar una categoría que tiene servicios (409)" 409

req DELETE "/categorias/$CAT_ID" "$ADMIN_T"
check "Eliminar una categoría sin servicios (204)" 204

# ---------- G. Mascotas ----------
seccion "G. Mascotas y permisos por dueño"

req GET /mascotas ""
check "Listar mascotas sin sesión (401)" 401

req GET /mascotas "$A_T"
verificar "Un dueño solo ve sus propias mascotas" "$(echo "$RESP" | python3 -c "import sys,json;d=json.load(sys.stdin);print(1 if len(d)>0 and all(m['duenoId']==$A_ID for m in d) else 0)")"

req GET "/mascotas/$M_JUAN" "$A_T"
check "Un dueño no puede ver la mascota de otra persona (403)" 403

req GET "/mascotas/$M_JUAN" "$RECEP_T"
check "La recepción puede ver la ficha de cualquier paciente (200)" 200 'PRB-Cachulo'

req GET /mascotas "$RECEP_T"
verificar "La recepción ve las mascotas de todos los dueños" "$(echo "$RESP" | python3 -c "import sys,json;d=json.load(sys.stdin);print(1 if len({m['duenoId'] for m in d})>=2 else 0)")"

req POST /mascotas "$RECEP_T" '{"nombre":"PRB-Sin-dueno","especie":"gato"}'
check "La recepción debe indicar el dueño al crear una ficha (400)" 400 'duenoId'

req POST /mascotas "$RECEP_T" "{\"nombre\":\"PRB-Ficha\",\"especie\":\"conejo\",\"duenoId\":$JUAN_ID}"
check "La recepción crea la ficha de la mascota de un cliente (201)" 201 'PRB-Ficha'
M_FICHA=$(echo "$RESP" | extraer "['id']" 2>/dev/null)

req POST /mascotas "$JUAN_T" "{\"nombre\":\"PRB-Ajena\",\"especie\":\"perro\",\"duenoId\":$ADMIN_ID}"
check "Un dueño no puede registrar mascotas a nombre de otra persona (403)" 403

req POST /mascotas "$JUAN_T" '{"nombre":"PRB-Futuro","especie":"perro","fechaNacimiento":"2099-01-01"}'
check "Fecha de nacimiento futura (400)" 400

req PUT "/mascotas/$M_FICHA" "$JUAN_T" "{\"nombre\":\"PRB-Ficha editada\",\"especie\":\"conejo\",\"raza\":\"Enano\"}"
check "El dueño modifica su mascota (200)" 200 'PRB-Ficha editada'

req PUT "/mascotas/$M_FICHA" "$A_T" "{\"nombre\":\"PRB-Hackeo\",\"especie\":\"conejo\"}"
check "Un dueño no puede modificar la mascota de otra persona (403)" 403

req DELETE "/mascotas/$M_A" "$A_T"
check "Eliminar una mascota que tiene citas (409)" 409

req DELETE "/mascotas/$M_FICHA" "$A_T"
check "Un dueño no puede eliminar la mascota de otra persona (403)" 403

req DELETE "/mascotas/$M_FICHA" "$JUAN_T"
check "El dueño elimina una mascota sin citas (204)" 204

# ---------- H. Disponibilidad ----------
seccion "H. Disponibilidad de horas"

req GET "/disponibilidad?fecha=$FECHA" ""
check "La disponibilidad es pública y entrega las franjas (200)" 200 '"horas"'
verificar "Hay 13 franjas de atención por día" "$(echo "$RESP" | python3 -c "import sys,json;print(1 if len(json.load(sys.stdin)['horas'])==13 else 0)")"
req POST /citas "$A_T" "{\"mascotaId\":$M_A,\"servicioId\":1,\"fecha\":\"$FECHA\",\"hora\":\"11:00\",\"motivo\":\"Prueba de disponibilidad\"}"
check "Se pide una cita en una franja libre (201)" 201
ID_H=$(echo "$RESP" | extraer "['id']" 2>/dev/null)
req PATCH "/citas/$ID_H/confirmar" "$RECEP_T"
check "La recepción confirma esa cita (200)" 200

req GET "/disponibilidad?fecha=$FECHA" ""
verificar "La franja de la cita confirmada aparece ocupada" "$(echo "$RESP" | python3 -c "import sys,json;h={x['hora']:x['libre'] for x in json.load(sys.stdin)['horas']};print(1 if h['11:00'] is False and h['09:00'] is True else 0)")"

req PATCH "/citas/$ID_H/cancelar" "$A_T"
check "Se cancela la cita y la franja se libera (200)" 200
req GET "/disponibilidad?fecha=$FECHA" ""
verificar "La franja vuelve a aparecer libre" "$(echo "$RESP" | python3 -c "import sys,json;h={x['hora']:x['libre'] for x in json.load(sys.stdin)['horas']};print(1 if h['11:00'] is True else 0)")"

req GET "/disponibilidad?fecha=no-es-fecha" ""
check "Fecha con formato inválido (400)" 400

# ---------- I. Comprobante ----------
seccion "I. Comprobante de la cita"

req GET "/citas/$ID_B/comprobante" "$A_T"
check "El dueño obtiene el comprobante de su cita (200)" 200 'VSM-'
verificar "El comprobante trae el historial de estados" "$(echo "$RESP" | python3 -c "import sys,json;print(1 if len(json.load(sys.stdin)['historial'])>=2 else 0)")"

req GET "/citas/$ID_B/comprobante" "$RECEP_T"
check "El personal puede ver el comprobante (200)" 200 'VSM-'

req GET "/citas/$ID_B/comprobante" "$JUAN_T"
check "Un dueño no puede ver el comprobante de otra persona (403)" 403

req GET "/citas/$ID_B/comprobante" ""
check "Comprobante sin sesión (401)" 401

# ---------- J. Atención clínica y vacunas ----------
seccion "J. Atención clínica, historial y vacunas"

HOY=$(date +%F)
VENCE=$(date -d "+20 days" +%F)
APLICADA_ANTIGUA=$(date -d "-400 days" +%F)
VENCIDA=$(date -d "-5 days" +%F)
CONTROL=$(date -d "+30 days" +%F)
ATENCION="{\"mascotaId\":$M_JUAN,\"motivo\":\"Control PRB\",\"diagnostico\":\"Sano\",\"tratamiento\":\"Reposo\",\"medicamentos\":\"Ninguno\",\"proximoControl\":\"$CONTROL\",\"pesoKg\":12.5,\"vacunas\":[{\"nombre\":\"PRB-Antirrabica\",\"fechaAplicacion\":\"$HOY\",\"fechaVencimiento\":\"$VENCE\"}]}"

req POST /atenciones "$RECEP_T" "$ATENCION"
check "La recepción no puede registrar atenciones clínicas (403)" 403

req POST /atenciones "$JUAN_T" "$ATENCION"
check "Un dueño no puede registrar atenciones clínicas (403)" 403

req POST /atenciones "" "$ATENCION"
check "Registrar una atención sin sesión (401)" 401

req POST /atenciones "$VET_T" "$ATENCION"
check "El veterinario registra una atención con una vacuna (201)" 201 'PRB-Antirrabica'

req POST /atenciones "$VET_T" "{\"mascotaId\":$M_JUAN,\"motivo\":\"Control\"}"
check "Atención sin diagnóstico (400)" 400

req POST /atenciones "$VET_T" "{\"mascotaId\":$M_JUAN,\"motivo\":\"Control\",\"diagnostico\":\"Sano\",\"proximoControl\":\"2020-01-01\"}"
check "Próximo control anterior a hoy (400)" 400 'anterior a hoy'

req POST /atenciones "$VET_T" "{\"mascotaId\":$M_JUAN,\"motivo\":\"Control\",\"diagnostico\":\"Sano\",\"pesoKg\":500}"
check "Peso fuera del rango permitido (400)" 400

req POST /atenciones "$VET_T" "{\"mascotaId\":$M_A,\"citaId\":$ID_B,\"motivo\":\"Revision\",\"diagnostico\":\"Sana\"}"
check "Atención ligada a una cita (201)" 201

req POST /atenciones "$VET_T" "{\"mascotaId\":$M_A,\"citaId\":$ID_B,\"motivo\":\"Revision\",\"diagnostico\":\"Sana\"}"
check "Una cita no se puede atender dos veces (409)" 409

req POST /atenciones "$VET_T" "{\"mascotaId\":$M_JUAN,\"citaId\":$ID_B,\"motivo\":\"Revision\",\"diagnostico\":\"Sano\"}"
check "La cita debe corresponder a la mascota (400)" 400

req POST /vacunas "$VET_T" "{\"mascotaId\":$M_JUAN,\"nombre\":\"PRB-Vencida\",\"fechaAplicacion\":\"$APLICADA_ANTIGUA\",\"fechaVencimiento\":\"$VENCIDA\"}"
check "El veterinario registra una vacuna ya vencida (201)" 201 'PRB-Vencida'

req POST /vacunas "$VET_T" "{\"mascotaId\":$M_JUAN,\"nombre\":\"PRB-Mala\",\"fechaAplicacion\":\"$HOY\",\"fechaVencimiento\":\"$APLICADA_ANTIGUA\"}"
check "Vencimiento anterior a la aplicación (400)" 400

req POST /vacunas "$RECEP_T" "{\"mascotaId\":$M_JUAN,\"nombre\":\"PRB-Mala\"}"
check "La recepción no puede registrar vacunas (403)" 403

req GET "/mascotas/$M_JUAN/historial" "$JUAN_T"
check "El dueño ve el historial clínico de su mascota (200)" 200 'Control PRB'
verificar "El historial trae atenciones y vacunas" "$(echo "$RESP" | python3 -c "import sys,json;d=json.load(sys.stdin);print(1 if len(d['atenciones'])>=1 and len(d['vacunas'])>=2 else 0)")"

req GET "/mascotas/$M_JUAN/historial" "$VET_T"
check "El veterinario ve el historial clínico (200)" 200

req GET "/mascotas/$M_JUAN/historial" "$A_T"
check "Consultar la mascota de otro dueño: rechazo (403)" 403

req GET "/mascotas/$M_JUAN/historial" "$RECEP_T"
check "La recepción no ve lo clínico (403)" 403

req GET "/vacunas/por-vencer?dias=30" "$JUAN_T"
check "El dueño recibe sus avisos de vacunas (200)" 200 'PRB-Antirrabica'
verificar "Los avisos incluyen una vacuna por vencer y una vencida" "$(echo "$RESP" | python3 -c "import sys,json;d=json.load(sys.stdin);e={a['vacuna']:a['estado'] for a in d};print(1 if e.get('PRB-Antirrabica')=='por vencer' and e.get('PRB-Vencida')=='vencida' else 0)")"
verificar "El dueño solo recibe avisos de sus mascotas" "$(echo "$RESP" | python3 -c "import sys,json;d=json.load(sys.stdin);print(1 if all(a['duenoId']==$JUAN_ID for a in d) else 0)")"

req GET "/vacunas/por-vencer?dias=30" "$A_T"
verificar "Otro dueño no ve los avisos de Juan" "$(echo "$RESP" | python3 -c "import sys,json;d=json.load(sys.stdin);print(1 if not any(a['vacuna'].startswith('PRB-') for a in d) else 0)")"

req GET "/vacunas/por-vencer?dias=30" "$RECEP_T"
check "El personal ve los avisos de todos los dueños (200)" 200 'PRB-Antirrabica'

req GET "/vacunas/por-vencer?dias=0" "$RECEP_T"
check "Días fuera de rango en los avisos (400)" 400

# ---------- K. Reportes e ítems críticos ----------
seccion "K. Reportes, ítems críticos e historial por usuario"

req GET /reportes/resumen ""
check "Reporte sin sesión (401)" 401

req GET /reportes/resumen "$JUAN_T"
check "Un dueño no puede ver reportes (403)" 403

req GET /reportes/resumen "$RECEP_T"
check "La recepción ve el resumen por defecto (200)" 200 '"pacientesNuevos"'

DESDE=$(date -d "-30 days" +%F)
HASTA=$(date -d "+30 days" +%F)
req GET "/reportes/resumen?desde=$DESDE&hasta=$HASTA" "$VET_T"
check "El veterinario consulta un período (200)" 200 '"atenciones"'
verificar "El reporte cuenta atenciones, pacientes nuevos y vacunas" "$(echo "$RESP" | python3 -c "import sys,json;d=json.load(sys.stdin);print(1 if d['atenciones']['total']>=2 and d['pacientesNuevos']['total']>=2 and d['vacunasAplicadas']>=1 else 0)")"

req GET "/reportes/resumen?desde=2027-12-31&hasta=2026-01-01" "$ADMIN_T"
check "Período con fechas invertidas (400)" 400

req GET "/reportes/resumen?desde=2020-01-01&hasta=2027-12-31" "$ADMIN_T"
check "Período mayor a un año (400)" 400

req GET "/reportes/resumen?desde=ayer" "$ADMIN_T"
check "Fecha del reporte con formato inválido (400)" 400

req GET /reportes/criticos "$RECEP_T"
check "El personal ve los ítems críticos (200)" 200 '"servicios"'

req GET /reportes/criticos "$JUAN_T"
check "Un dueño no puede ver los ítems críticos (403)" 403

req GET "/citas?usuarioId=$JUAN_ID" "$RECEP_T"
verificar "El personal ve el historial de citas de un usuario" "$(echo "$RESP" | python3 -c "import sys,json;d=json.load(sys.stdin);print(1 if len(d)>0 and all(c['usuarioId']==$JUAN_ID for c in d) else 0)")"

# ---------- L. Cuentas y renovación del token ----------
seccion "L. Activar/desactivar cuentas y renovar el token"

req POST /auth/renovar "$A_T"
check "Renovar el token con una sesión vigente (200)" 200 '"token"'

req POST /auth/renovar ""
check "Renovar sin sesión (401)" 401

req PATCH "/usuarios/$A_ID/estado" "$JUAN_T" '{"activo":false}'
check "Un dueño no puede desactivar cuentas (403)" 403

req PATCH "/usuarios/$ADMIN_ID/estado" "$ADMIN_T" '{"activo":false}'
check "El administrador no puede desactivar su propia cuenta (409)" 409

req PATCH "/usuarios/$A_ID/estado" "$ADMIN_T" '{"activo":false}'
check "El administrador desactiva una cuenta (200)" 200 '"activo":false'

L=$(curl -s -o "$TMP" -w '%{http_code}' -X POST "$BASE/auth/login" -H 'Content-Type: application/json' -d "{\"correo\":\"$CORREO_A\",\"contrasena\":\"clave123\"}")
STATUS="$L"; RESP=$(cat "$TMP")
check "Una cuenta desactivada no puede iniciar sesión (403)" 403 'desactivada'

req PATCH "/usuarios/$A_ID/estado" "$ADMIN_T" '{"activo":true}'
check "El administrador reactiva la cuenta (200)" 200 '"activo":true'

L=$(curl -s -o "$TMP" -w '%{http_code}' -X POST "$BASE/auth/login" -H 'Content-Type: application/json' -d "{\"correo\":\"$CORREO_A\",\"contrasena\":\"clave123\"}")
STATUS="$L"; RESP=$(cat "$TMP")
check "La cuenta reactivada vuelve a iniciar sesión (200)" 200 '"token"'

# ---------- M. Lista de dueños para crear fichas ----------
seccion "M. Lista de dueños para crear fichas de pacientes"

req GET /usuarios/duenos ""
check "La lista de dueños sin sesión (401)" 401

req GET /usuarios/duenos "$JUAN_T"
check "Un dueño no puede ver la lista de dueños (403)" 403

req GET /usuarios/duenos "$RECEP_T"
check "La recepción obtiene la lista de dueños (200)" 200 'juan@correo.cl'
verificar "La lista solo trae cuentas con rol dueño" "$(echo "$RESP" | python3 -c "import sys,json;d=json.load(sys.stdin);print(1 if len(d)>0 and all(u['rol']=='dueno' for u in d) else 0)")"

# Limpieza: libera el horario de la cita de prueba que quedó activa
req PATCH "/citas/$ID_B/cancelar" "$A_T"

# ---------- resumen ----------
echo
echo "=============================================================="
echo "RESUMEN: $TOTAL pruebas, $((TOTAL - FALLAS)) correctas, $FALLAS con falla"
echo "=============================================================="
echo "Datos de prueba (prefijos PRB- y prueba-). Para limpiarlos:"
echo "  sudo mysql veterinaria_db -e \"DELETE v FROM vacunas v JOIN mascotas m ON v.mascota_id=m.id WHERE m.nombre LIKE 'PRB-%'; DELETE a FROM atenciones a JOIN mascotas m ON a.mascota_id=m.id WHERE m.nombre LIKE 'PRB-%'; DELETE h FROM historial_citas h JOIN citas c ON h.cita_id=c.id JOIN mascotas m ON c.mascota_id=m.id WHERE m.nombre LIKE 'PRB-%'; DELETE c FROM citas c JOIN mascotas m ON c.mascota_id=m.id WHERE m.nombre LIKE 'PRB-%'; DELETE FROM mascotas WHERE nombre LIKE 'PRB-%'; DELETE FROM usuarios WHERE correo LIKE 'prueba-%@test.cl'; DELETE FROM servicios WHERE codigo LIKE 'PRB%'; DELETE FROM categorias WHERE nombre LIKE 'PRB-%';\""
rm -f "$TMP"
[ "$FALLAS" = 0 ]
