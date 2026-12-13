# Veterinaria San Marcos – Backend (API REST)

API REST del sistema de la **Veterinaria San Marcos** (Rancagua). Gestiona cuentas con roles, catálogo de servicios con categorías, mascotas, citas con comprobante, atención clínica, vacunas con avisos de vencimiento, reportes e ítems críticos. El inicio de sesión usa **JWT** y los permisos dependen del rol.

Proyecto del curso **DSY1104 – Desarrollo FullStack II** (Duoc UC), Examen Final Transversal (caso «Forma A»). Integrantes: Martin Cortes, Christian Montecinos y Alejandro Naranjo.

| Recurso | Enlace |
|---|---|
| Documentación del proyecto (carpeta de Google Drive)	https://drive.google.com/drive/folders/1JTDRrKpZsGDbp0e_zHFqb0JxMW-TXXFo?usp=sharing
| Video de presentación (carpeta de gogle drive)	https://drive.google.com/drive/folders/1w3qUNd2m582LRvOrKDvjpspHPKAqXlRv?usp=sharing
| Backend (repositorio) | https://github.com/MartinCC77/veterinaria-backend |
| Documentación de la API (Swagger) | http://52.45.85.64:8080/swagger-ui.html |
| Aplicación desplegada | http://52.45.85.64:5173 |


> Si la instancia se apaga y se vuelve a encender, la IP pública puede cambiar (`curl -s checkip.amazonaws.com`). En ese caso hay que actualizar `CORS_ORIGINS` en `/etc/veterinaria.env`.

## Decisiones técnicas

| Decisión | Elección | Por qué |
|---|---|---|
| Lenguaje y framework | Java 21 y Spring Boot 4.1 | Es lo visto en el curso; Spring Security y Spring Data JPA resuelven la seguridad y el acceso a datos. |
| Base de datos | MySQL 8 con JPA/Hibernate | Base relacional con claves foráneas que protegen la integridad entre dueños, mascotas, citas y atenciones. |
| Autenticación | JWT firmado con vigencia de 2 horas y renovación (`/auth/renovar`) | La API no guarda sesiones (stateless); el token lleva id, correo y rol. |
| Contraseñas | Hash BCrypt | Nunca se guardan ni se devuelven en texto plano. |
| Permisos | Reglas gruesas en `SecurityConfig` y verificación de propiedad en los *services* | 401 sin sesión válida y 403 sin permiso; nadie ve datos de otra persona cambiando un id. |
| Cuentas | El filtro JWT consulta la BD en cada solicitud | Desactivar una cuenta o cambiar un rol tiene efecto inmediato. |
| Estructura | `controller`, `service`, `repository`, `dto`, `model`, `exception`, `security`, `config` | Cada capa tiene una sola responsabilidad. |
| Entrada y salida | DTO (`record`) con validaciones `jakarta.validation` | El cliente solo envía y recibe lo necesario; las entidades no se exponen. |
| Errores | Respuesta uniforme `{"mensaje": "..."}` con el código HTTP adecuado | Lo maneja `GlobalExceptionHandler`. |
| Versionado | Rutas bajo `/api/v1` | Permite evolucionar la API sin romper al frontend. |
| Documentación | springdoc-openapi (Swagger UI) | Muestra los códigos de respuesta y permite probar con token. |
| Secretos | Variables de entorno (`/etc/veterinaria.env`, permisos 600) | Ninguna clave está en el repositorio. |
| Despliegue | EC2 Ubuntu, servicio `systemd` | Arranca con la instancia y se reinicia si falla. |

## Cómo ejecutarlo

Requisitos: Java 21 y MySQL 8.

```bash
# 1. Crear la base de datos y el usuario (una sola vez).
#    Edita docs/bd/crear-bd.sql y cambia <clave-del-usuario-mysql> por tu clave.
sudo mysql < docs/bd/crear-bd.sql

# 2. Definir la configuración. Copia el ejemplo y reemplaza los valores <...>
cp config/veterinaria.env.example veterinaria.env     # veterinaria.env NO se sube a Git
nano veterinaria.env
export $(grep -v '^#' veterinaria.env | xargs)

# 3. Iniciar la API
./mvnw spring-boot:run
```

La API queda en `http://localhost:8080` y Swagger en `http://localhost:8080/swagger-ui.html`. Las tablas se crean solas al arrancar (`ddl-auto=update`) y, si están vacías, se cargan los datos de demostración. El esquema de referencia está en `docs/bd/schema.sql`.

### Variables de entorno

Hay un archivo de ejemplo sin secretos en `config/veterinaria.env.example`.

| Variable | Obligatoria | Descripción |
|---|---|---|
| `DB_PASSWORD` | Sí | Clave del usuario de la base de datos. |
| `JWT_SECRET` | Sí | Secreto para firmar los tokens (32 caracteres o más). |
| `CORS_ORIGINS` | No | Orígenes del frontend permitidos, separados por coma. Por defecto `http://localhost:5173`. |
| `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER` | No | Por defecto `localhost`, `3306`, `veterinaria_db` y `veterinaria_app`. |

### Como servicio en el servidor

```bash
./scripts/desplegar.sh                              # compila, reinicia el servicio y espera HTTP 200
sudo systemctl status veterinaria-backend --no-pager
```

`./scripts/reset-db.sh` borra y recrea la base vacía (después hay que correr `desplegar.sh`; los datos de demostración se cargan solos).

## Usuarios de demostración

Se crean al iniciar si la tabla de usuarios está vacía. Son datos de prueba.

| Rol | Correo | Contraseña |
|---|---|---|
| administrador | admin@sanmarcos.cl | admin123 |
| recepcionista | recepcion@sanmarcos.cl | recep123 |
| veterinario | vet@sanmarcos.cl | vet12345 |
| dueno | juan@correo.cl | dueno123 |

También se cargan 3 categorías, 5 servicios, dos mascotas de Juan (Cachulo y Michi), una atención y tres vacunas (una vigente, una por vencer y una vencida) para poder probar los avisos.

### Qué puede hacer cada rol

| Capacidad | Administrador | Recepcionista | Veterinario | Dueño |
|---|---|---|---|---|
| Gestionar cuentas, categorías y servicios | Sí | No | No | No |
| Ver y gestionar mascotas | Todas | Todas (fichas) | Todas | Solo las suyas |
| Pedir cita | Sí | Sí | Sí | Para sus mascotas |
| Confirmar y reagendar citas | Sí | Sí | No | No |
| Cancelar una cita | Sí | Sí | Sí | Las suyas |
| Registrar atenciones y vacunas | Sí | **No** | Sí | No |
| Ver historial clínico | Sí | **No** | Sí | Solo sus mascotas |
| Avisos de vacunas por vencer | Todos | Todos | Todos | Los suyos |
| Reportes e ítems críticos | Sí | Sí | Sí | No |

## Modelo de datos

```mermaid
erDiagram
    USUARIOS ||--o{ MASCOTAS : "es dueño de"
    USUARIOS ||--o{ CITAS : solicita
    MASCOTAS ||--o{ CITAS : "se atiende en"
    CATEGORIAS ||--o{ SERVICIOS : agrupa
    SERVICIOS ||--o{ CITAS : "se agenda en"
    CITAS ||--o{ HISTORIAL_CITAS : "registra cambios"
    CITAS |o--o| ATENCIONES : "origina"
    MASCOTAS ||--o{ ATENCIONES : recibe
    USUARIOS ||--o{ ATENCIONES : "realiza (veterinario)"
    MASCOTAS ||--o{ VACUNAS : recibe
    ATENCIONES |o--o{ VACUNAS : incluye
    USUARIOS {
        bigint id PK
        varchar nombre
        varchar correo UK
        varchar contrasena "hash BCrypt"
        varchar rol "administrador, recepcionista, veterinario o dueno"
        varchar telefono
        boolean activo
    }
    CATEGORIAS {
        bigint id PK
        varchar nombre UK
        varchar descripcion
    }
    SERVICIOS {
        bigint id PK
        varchar codigo UK
        bigint categoria_id FK
        varchar nombre
        varchar especie
        int duracion "minutos"
        int precio
        boolean oferta
        int precio_oferta
    }
    MASCOTAS {
        bigint id PK
        bigint dueno_id FK
        varchar nombre
        varchar especie "perro, gato, conejo o ave"
        varchar raza
        varchar sexo
        date fecha_nacimiento
        datetime creada_en
    }
    CITAS {
        bigint id PK
        varchar codigo UK "VSM-000001"
        bigint usuario_id FK
        bigint mascota_id FK
        bigint servicio_id FK
        date fecha
        varchar hora "HH:mm"
        varchar motivo
        boolean urgencia
        int precio_final
        varchar estado "pendiente, confirmada, reagendada o cancelada"
    }
    HISTORIAL_CITAS {
        bigint id PK
        bigint cita_id FK
        varchar estado
        varchar nota
        bigint actor_id FK
        datetime fecha
    }
    ATENCIONES {
        bigint id PK
        bigint mascota_id FK
        bigint cita_id FK "única y opcional"
        bigint veterinario_id FK
        datetime fecha
        varchar diagnostico
        varchar tratamiento
        varchar medicamentos
        date proximo_control
        double peso_kg
    }
    VACUNAS {
        bigint id PK
        bigint mascota_id FK
        bigint atencion_id FK "opcional"
        varchar nombre
        date fecha_aplicacion
        date fecha_vencimiento
        bigint registrada_por_id FK
    }
```

### Inicio de sesión

```mermaid
sequenceDiagram
    actor U as Usuario
    participant F as Frontend (React)
    participant A as API (Spring Boot)
    participant D as MySQL
    U->>F: escribe correo y contraseña
    F->>A: POST /api/v1/auth/login
    A->>D: busca el usuario por correo
    D-->>A: usuario con su hash BCrypt
    A->>A: compara la contraseña con el hash
    alt credenciales correctas y cuenta activa
        A-->>F: 200 con token JWT y datos del usuario
        F->>F: guarda la sesión en sessionStorage
    else cuenta desactivada
        A-->>F: 403 "La cuenta está desactivada"
    else credenciales incorrectas
        A-->>F: 401 "Correo o contraseña incorrectos"
    end
```

### Solicitar una cita (el horario se valida en el servidor)

```mermaid
sequenceDiagram
    actor D as Dueño
    participant F as Frontend (React)
    participant A as API (Spring Boot)
    participant B as MySQL
    D->>F: elige mascota, servicio y fecha
    F->>A: GET /api/v1/disponibilidad?fecha=AAAA-MM-DD
    A->>B: cuenta las citas confirmadas por franja
    A-->>F: 13 franjas con libre / ocupada
    D->>F: elige una hora libre y envía
    F->>A: POST /api/v1/citas (mascotaId, servicioId, fecha, hora)
    A->>A: valida que la mascota sea del dueño del token
    A->>B: ¿la franja ya tiene una cita confirmada?
    alt franja libre
        A->>B: guarda la cita "pendiente" y calcula el precio
        A-->>F: 201 con el código VSM-000001
        F->>A: GET /api/v1/citas/{id}/comprobante
        A-->>F: 200 con el comprobante y su historial
    else franja ocupada
        A-->>F: 409 y NO se crea ninguna cita
    end
```

### Confirmar una cita (regla del horario ocupado)

```mermaid
sequenceDiagram
    actor R as Recepcionista
    participant F as Frontend (React)
    participant A as API (Spring Boot)
    participant D as MySQL
    R->>F: pulsa "Confirmar"
    F->>A: PATCH /api/v1/citas/{id}/confirmar (Bearer token)
    A->>A: filtro JWT valida firma, vencimiento y que la cuenta siga activa
    A->>A: verifica el rol (solo administrador o recepción)
    A->>D: ¿hay otra cita confirmada en esa fecha y hora?
    D-->>A: cantidad de citas confirmadas
    alt horario libre
        A->>D: guarda el estado "confirmada" y el historial
        A-->>F: 200 con la cita
    else horario ocupado
        A-->>F: 409 "Ese horario ya está ocupado por otra cita confirmada"
    end
    F-->>R: muestra el resultado o el aviso de error
```

### Registrar una atención con vacuna y aviso de vencimiento

```mermaid
sequenceDiagram
    actor V as Veterinario
    actor O as Dueño
    participant F as Frontend (React)
    participant A as API (Spring Boot)
    participant D as MySQL
    V->>F: completa diagnóstico, tratamiento y vacuna con vencimiento
    F->>A: POST /api/v1/atenciones (Bearer token)
    A->>A: solo veterinario o administrador (la recepción recibe 403)
    A->>D: guarda la atención y sus vacunas en una transacción
    A-->>F: 201 con la atención
    O->>F: abre su sesión
    F->>A: GET /api/v1/vacunas/por-vencer?dias=30
    A->>D: busca solo las vacunas de las mascotas de ese dueño
    A-->>F: avisos "por vencer" o "vencida" con los días restantes
    O->>F: abre el historial de su mascota
    F->>A: GET /api/v1/mascotas/{id}/historial
    A-->>F: 200 (si la mascota es de otra persona: 403)
```

## Endpoints

Todas las rutas parten de `/api/v1`. Los marcados con *Token* exigen `Authorization: Bearer <token>`. El detalle y los códigos de respuesta de cada uno están en Swagger.

| Método y ruta | Acceso | Respuestas |
|---|---|---|
| `POST /auth/login` | Público | 200, 400, 401, 403 (cuenta desactivada) |
| `POST /auth/registro` | Público (el rol siempre es `dueno`) | 201, 400, 409 |
| `POST /auth/renovar` | Token vigente | 200, 401 |
| `GET /usuarios` | Token: administrador | 200, 401, 403 |
| `POST /usuarios` | Token: administrador | 201, 400, 401, 403, 409 |
| `GET /usuarios/{id}`, `PUT /usuarios/{id}` | Token: el mismo usuario o administrador (el rol solo lo cambia el administrador) | 200, 400, 401, 403, 404, 409 |
| `PATCH /usuarios/{id}/estado` | Token: administrador (no la propia cuenta) | 200, 400, 401, 403, 404, 409 |
| `DELETE /usuarios/{id}` | Token: administrador (no la propia cuenta) | 204, 401, 403, 404, 409 |
| `GET /categorias`, `GET /categorias/{id}` | Público | 200, 404 |
| `POST /categorias`, `PUT`, `DELETE /categorias/{id}` | Token: administrador | 201/200/204, 400, 401, 403, 404, 409 |
| `GET /servicios`, `GET /servicios/{id}` | Público | 200, 404 |
| `POST /servicios`, `PUT`, `DELETE /servicios/{id}` | Token: administrador | 201/200/204, 400, 401, 403, 404, 409 |
| `POST /mascotas` | Token: dueño (la suya) o personal (con `duenoId`) | 201, 400, 401, 403 |
| `GET /mascotas?duenoId=` | Token: dueño (las suyas) o personal (todas) | 200, 401 |
| `GET /mascotas/{id}`, `PUT /mascotas/{id}` | Token: dueño de la mascota o personal | 200, 400, 401, 403, 404 |
| `DELETE /mascotas/{id}` | Token: dueño de la mascota o administrador | 204, 401, 403, 404, 409 |
| `GET /disponibilidad?fecha=` | Público | 200, 400 |
| `POST /citas` | Token: dueño (sus mascotas) o personal | 201, 400, 401, 403, **409 si la franja está ocupada** |
| `GET /citas?estado=&usuarioId=` | Token: personal (todas; `usuarioId` filtra) o dueño (las suyas) | 200, 400, 401 |
| `GET /citas/{id}`, `GET /citas/{id}/comprobante` | Token: dueño de la cita o personal | 200, 401, 403, 404 |
| `PATCH /citas/{id}/confirmar`, `/reagendar` | Token: administrador o recepción | 200, 400, 401, 403, 404, 409 |
| `PATCH /citas/{id}/cancelar` | Token: dueño de la cita o personal | 200, 401, 403, 404, 409 |
| `POST /atenciones` | Token: veterinario o administrador | 201, 400, 401, 403, 409 |
| `POST /vacunas` | Token: veterinario o administrador | 201, 400, 401, 403 |
| `GET /mascotas/{id}/historial` | Token: dueño de la mascota o clínico (la recepción no) | 200, 401, 403, 404 |
| `GET /vacunas/por-vencer?dias=30` | Token: dueño (las suyas) o personal (todas) | 200, 400, 401 |
| `GET /reportes/resumen?desde=&hasta=` | Token: personal | 200, 400, 401, 403 |
| `GET /reportes/criticos?dias=&umbral=` | Token: personal | 200, 400, 401, 403 |

## Reglas de negocio

- Horarios de atención: 09:00 a 12:00 y 15:00 a 17:30, cada 30 minutos (13 franjas).
- Solo las citas **confirmadas** ocupan una franja. Por defecto cabe una; se cambia con `app.citas.maximo-por-horario`. Pedir o confirmar una franja ocupada responde **409 y no crea ni cambia nada**.
- La cita se pide con el `mascotaId` de una mascota ya registrada; un dueño solo puede usar las suyas.
- La urgencia en una **consulta** suma $10.000; el precio final lo calcula el servidor.
- El precio de oferta debe ser menor al precio normal. La fecha de una cita no puede ser anterior a hoy.
- Un servicio, categoría, mascota o usuario con datos asociados no se puede eliminar (409). El administrador no puede eliminar ni desactivar su propia cuenta.
- Estados de una cita: `pendiente` → `confirmada` o `reagendada` → `cancelada`; cada cambio queda en el historial del comprobante.
- Una cita se atiende una sola vez. El próximo control no puede ser anterior a hoy y el vencimiento de una vacuna no puede ser anterior a su aplicación.
- Los avisos consideran solo la dosis más reciente de cada vacuna: «por vencer» dentro de los días indicados y «vencida» si ya pasó la fecha.
- Los reportes son cifras (no incluyen datos clínicos) y el período máximo es de un año.

## Seguridad

- Contraseñas con BCrypt; la API nunca las devuelve.
- Token JWT con vencimiento a las 2 horas; el filtro valida firma y vencimiento en cada solicitud y consulta que la cuenta siga activa.
- 401 cuando falta el token o es inválido y 403 cuando el rol no alcanza.
- El registro público siempre crea usuarios con rol `dueno`; el campo `rol` enviado por el cliente se ignora.
- La recepción no puede ver ni registrar nada clínico; un dueño no puede ver mascotas, citas ni historial de otra persona.
- CORS limitado a los orígenes de `CORS_ORIGINS`.
- Secretos solo en variables de entorno; el repositorio solo contiene `config/veterinaria.env.example` con valores de ejemplo.

## Pruebas

El script `scripts/pruebas-integracion.sh` ejecuta **141 pruebas** contra la API en ejecución. Cubre autenticación y JWT, roles y propiedad de los datos, CRUD de usuarios, catálogo, categorías, mascotas, disponibilidad, citas con la regla del 409, comprobante, atención clínica, vacunas y avisos, reportes, ítems críticos, activar/desactivar cuentas y renovación del token. Requiere `curl` y `python3` y los 4 usuarios de demostración.

```bash
./scripts/pruebas-integracion.sh | tee docs/resultados-pruebas-integracion.txt
```

El resultado de la última ejecución está en `docs/resultados-pruebas-integracion.txt`. Al final, el script imprime el comando SQL para borrar los datos de prueba (prefijos `PRB-` y `prueba-`).

## Estado del trabajo

| Parte | Diseñado | Implementado | Probado |
|---|---|---|---|
| Inicio de sesión con JWT, registro y renovación del token | Sí | Sí | Sí |
| Roles y permisos (401 y 403), incluido el veterinario | Sí | Sí | Sí |
| CRUD de usuarios y activar/desactivar cuentas | Sí | Sí | Sí |
| Categorías y catálogo de servicios | Sí | Sí | Sí |
| Mascotas por dueño y fichas del personal | Sí | Sí | Sí |
| Disponibilidad, citas, comprobante y regla de horario ocupado (409) | Sí | Sí | Sí |
| Atención clínica, historial y vacunas | Sí | Sí | Sí |
| Avisos de vencimiento de vacunas | Sí | Sí | Sí |
| Reportes por período, pacientes nuevos e ítems críticos | Sí | Sí | Sí |
| Documentación Swagger | Sí | Sí | Sí (manual) |
| Despliegue como servicio systemd en EC2 | Sí | Sí | Sí (manual) |
| HTTPS, tokens de refresco y cookie httpOnly | Sí | No | No |
| Pruebas automáticas dentro del proyecto (MockMvc/JUnit) | Sí | No (solo la prueba de arranque) | No |

## Estructura

```
config/       veterinaria.env.example (configuración de ejemplo, sin secretos)
docs/bd/      crear-bd.sql (base y usuario) y schema.sql (esquema de referencia)
scripts/      desplegar.sh, reset-db.sh, pruebas-integracion.sh
src/main/java/cl/duoc/veterinaria/
├── config/       SecurityConfig, OpenApiConfig, DataInitializer
├── controller/   Auth, Usuario, Categoria, Servicio, Mascota, Disponibilidad, Cita, Atencion, Vacuna, Reporte
├── dto/          objetos de entrada y salida (records)
├── exception/    ApiException, GlobalExceptionHandler
├── model/        Usuario, Categoria, Servicio, Mascota, Cita, HistorialCita, Atencion, Vacuna
├── repository/   interfaces de Spring Data JPA
├── security/     JwtService, JwtAuthFilter, Roles, UsuarioAutenticado
└── service/      Auth, Usuario, Categoria, Servicio, Mascota, Cita, Atencion, Reporte
```
