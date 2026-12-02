package cl.duoc.veterinaria.service;

import cl.duoc.veterinaria.dto.CitaRequest;
import cl.duoc.veterinaria.dto.CitaResponse;
import cl.duoc.veterinaria.dto.ComprobanteResponse;
import cl.duoc.veterinaria.dto.DisponibilidadResponse;
import cl.duoc.veterinaria.dto.ReagendarRequest;
import cl.duoc.veterinaria.exception.ApiException;
import cl.duoc.veterinaria.model.Cita;
import cl.duoc.veterinaria.model.HistorialCita;
import cl.duoc.veterinaria.model.Mascota;
import cl.duoc.veterinaria.model.Servicio;
import cl.duoc.veterinaria.model.Usuario;
import cl.duoc.veterinaria.repository.CitaRepository;
import cl.duoc.veterinaria.repository.HistorialCitaRepository;
import cl.duoc.veterinaria.repository.MascotaRepository;
import cl.duoc.veterinaria.repository.ServicioRepository;
import cl.duoc.veterinaria.repository.UsuarioRepository;
import cl.duoc.veterinaria.security.Roles;
import cl.duoc.veterinaria.security.UsuarioAutenticado;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.ZoneId;
import java.time.format.DateTimeParseException;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.stream.Collectors;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class CitaService {

    private static final String PENDIENTE = "pendiente";
    private static final String CONFIRMADA = "confirmada";
    private static final String REAGENDADA = "reagendada";
    private static final String CANCELADA = "cancelada";

    // Recargo de $10.000 por consulta de urgencia fuera de horario
    private static final int RECARGO_URGENCIA = 10000;
    private static final ZoneId ZONA_CHILE = ZoneId.of("America/Santiago");

    private static final Set<String> ESTADOS = Set.of(PENDIENTE, CONFIRMADA, REAGENDADA, CANCELADA);
    private static final Set<String> ESPECIES = Set.of("perro", "gato", "conejo", "ave");
    private static final List<String> HORARIOS = List.of(
            "09:00", "09:30", "10:00", "10:30", "11:00", "11:30", "12:00",
            "15:00", "15:30", "16:00", "16:30", "17:00", "17:30");

    private final CitaRepository citas;
    private final UsuarioRepository usuarios;
    private final ServicioRepository servicios;
    private final MascotaRepository mascotas;
    private final HistorialCitaRepository historial;
    private final int maximoPorHorario;

    public CitaService(CitaRepository citas, UsuarioRepository usuarios, ServicioRepository servicios,
                       MascotaRepository mascotas, HistorialCitaRepository historial,
                       @Value("${app.citas.maximo-por-horario:1}") int maximoPorHorario) {
        this.citas = citas;
        this.usuarios = usuarios;
        this.servicios = servicios;
        this.mascotas = mascotas;
        this.historial = historial;
        this.maximoPorHorario = maximoPorHorario;
    }

    // CREAR: la cita queda "pendiente", a nombre del dueño de la mascota, y no se acepta
    // si ese horario ya tiene una cita confirmada
    @Transactional
    public CitaResponse crear(CitaRequest datos, UsuarioAutenticado actor) {
        Servicio servicio = servicios.findById(datos.servicioId())
                .orElseThrow(() -> new ApiException(HttpStatus.BAD_REQUEST, "El servicio indicado no existe"));
        Mascota mascota = resolverMascota(datos, actor);
        LocalDate fecha = validarFecha(datos.fecha());
        String hora = validarHora(datos.hora());

        // Regla de negocio: no se puede pedir una hora que ya está confirmada para otra cita
        verificarHorarioLibre(fecha, hora, 0L);

        // La urgencia solo aplica a las consultas
        boolean urgencia = Boolean.TRUE.equals(datos.urgencia())
                && "Consulta".equals(servicio.getCategoria().getNombre());

        Cita cita = new Cita();
        cita.setUsuario(mascota.getDueno());
        cita.setMascota(mascota);
        cita.setServicio(servicio);
        cita.setFecha(fecha);
        cita.setHora(hora);
        cita.setMotivo(datos.motivo().trim());
        cita.setUrgencia(urgencia);
        cita.setPrecioFinal(calcularPrecio(servicio, urgencia));
        cita.setEstado(PENDIENTE);
        cita.setCreadaEn(LocalDateTime.now(ZONA_CHILE));
        cita = citas.save(cita);

        // El código del comprobante se arma con el id que acaba de asignar la base de datos
        cita.setCodigo(String.format("VSM-%06d", cita.getId()));
        cita = citas.save(cita);

        registrarHistorial(cita, PENDIENTE, "Solicitud creada", actor);
        return CitaResponse.desde(cita);
    }

    // LISTAR: el personal ve todas; el dueño solo las suyas. Se puede filtrar por estado
    public List<CitaResponse> listar(UsuarioAutenticado actor, String estado, Long usuarioId) {
        // El personal ve todas (o las de un usuario, con usuarioId); el dueño solo las suyas
        List<Cita> base;
        if (Roles.esPersonal(actor.rol())) {
            base = usuarioId != null
                    ? citas.findByUsuarioIdOrderByFechaAscHoraAsc(usuarioId)
                    : citas.findAllByOrderByFechaAscHoraAsc();
        } else {
            base = citas.findByUsuarioIdOrderByFechaAscHoraAsc(actor.id());
        }

        if (estado != null && !estado.isBlank()) {
            if (!ESTADOS.contains(estado)) {
                throw new ApiException(HttpStatus.BAD_REQUEST,
                        "El estado debe ser pendiente, confirmada, reagendada o cancelada");
            }
            base = base.stream().filter(c -> c.getEstado().equals(estado)).toList();
        }
        return base.stream().map(CitaResponse::desde).toList();
    }

    // DETALLE: cambiar el id en la URL no deja ver la cita de otra persona
    public CitaResponse obtener(Long id, UsuarioAutenticado actor) {
        Cita cita = buscar(id);
        verificarAcceso(cita, actor);
        return CitaResponse.desde(cita);
    }

    // COMPROBANTE: se genera con los datos guardados, así se puede consultar cuantas veces se necesite
    public ComprobanteResponse comprobante(Long id, UsuarioAutenticado actor) {
        Cita cita = buscar(id);
        verificarAcceso(cita, actor);

        List<ComprobanteResponse.Movimiento> movimientos = historial.findByCitaIdOrderByFechaAscIdAsc(id).stream()
                .map(h -> new ComprobanteResponse.Movimiento(
                        h.getEstado(), h.getNota(), h.getFecha().toString(),
                        h.getActor() == null ? "Sistema" : h.getActor().getNombre()))
                .toList();

        int recargo = Boolean.TRUE.equals(cita.getUrgencia()) ? RECARGO_URGENCIA : 0;
        Usuario dueno = cita.getUsuario();
        return new ComprobanteResponse(
                cita.getCodigo(),
                cita.getEstado(),
                cita.getCreadaEn().toString(),
                new ComprobanteResponse.Dueno(dueno.getNombre(), dueno.getCorreo(), dueno.getTelefono()),
                new ComprobanteResponse.MascotaDatos(cita.getMascota().getId(), cita.getMascota().getNombre(),
                        cita.getMascota().getEspecie()),
                new ComprobanteResponse.ServicioDatos(cita.getServicio().getId(), cita.getServicio().getCodigo(),
                        cita.getServicio().getNombre(), cita.getServicio().getCategoria().getNombre()),
                cita.getFecha().toString(),
                cita.getHora(),
                cita.getMotivo(),
                cita.getUrgencia(),
                cita.getPrecioFinal() - recargo,
                recargo,
                cita.getPrecioFinal(),
                movimientos);
    }

    // HORAS LIBRES de un día: una franja está libre mientras las citas confirmadas no completen el cupo
    public DisponibilidadResponse disponibilidad(String fechaTexto) {
        if (fechaTexto == null || fechaTexto.isBlank()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "La fecha es requerida");
        }
        LocalDate fecha = validarFecha(fechaTexto);
        Map<String, Long> confirmadas = citas.findByFechaAndEstado(fecha, CONFIRMADA).stream()
                .collect(Collectors.groupingBy(Cita::getHora, Collectors.counting()));

        List<DisponibilidadResponse.Hora> horas = HORARIOS.stream()
                .map(h -> {
                    long n = confirmadas.getOrDefault(h, 0L);
                    return new DisponibilidadResponse.Hora(h, n < maximoPorHorario, (int) n);
                })
                .toList();
        return new DisponibilidadResponse(fecha.toString(), maximoPorHorario, horas);
    }

    // CONFIRMAR (personal): aquí está la regla de negocio que puede terminar en 409
    @Transactional
    public CitaResponse confirmar(Long id, UsuarioAutenticado actor) {
        Cita cita = buscar(id);
        exigirAbierta(cita, "confirmar");
        verificarHorarioLibre(cita.getFecha(), cita.getHora(), cita.getId());
        cita.setEstado(CONFIRMADA);
        citas.save(cita);
        registrarHistorial(cita, CONFIRMADA, "Cita confirmada", actor);
        return CitaResponse.desde(cita);
    }

    // REAGENDAR (personal): propone otro horario, que tampoco puede estar ocupado
    @Transactional
    public CitaResponse reagendar(Long id, ReagendarRequest datos, UsuarioAutenticado actor) {
        Cita cita = buscar(id);
        exigirAbierta(cita, "reagendar");
        LocalDate fecha = validarFecha(datos.fecha());
        String hora = validarHora(datos.hora());
        verificarHorarioLibre(fecha, hora, cita.getId());
        cita.setFecha(fecha);
        cita.setHora(hora);
        cita.setEstado(REAGENDADA);
        citas.save(cita);
        registrarHistorial(cita, REAGENDADA, "Nuevo horario propuesto: " + fecha + " " + hora, actor);
        return CitaResponse.desde(cita);
    }

    // CANCELAR: el personal o el dueño de la cita
    @Transactional
    public CitaResponse cancelar(Long id, UsuarioAutenticado actor) {
        Cita cita = buscar(id);
        verificarAcceso(cita, actor);
        if (CANCELADA.equals(cita.getEstado())) {
            throw new ApiException(HttpStatus.CONFLICT, "La cita ya está cancelada");
        }
        cita.setEstado(CANCELADA);
        citas.save(cita);
        registrarHistorial(cita, CANCELADA, "Cita cancelada", actor);
        return CitaResponse.desde(cita);
    }

    // ---- métodos auxiliares ----

    // La mascota se indica por su id. El dueño solo puede usar las suyas; el personal, cualquiera.
    private Mascota resolverMascota(CitaRequest datos, UsuarioAutenticado actor) {
        boolean personal = Roles.esPersonal(actor.rol());

        if (datos.mascotaId() != null) {
            Mascota mascota = mascotas.findById(datos.mascotaId())
                    .orElseThrow(() -> new ApiException(HttpStatus.BAD_REQUEST, "La mascota indicada no existe"));
            if (!personal && !mascota.getDueno().getId().equals(actor.id())) {
                throw new ApiException(HttpStatus.FORBIDDEN,
                        "No puedes pedir una cita para la mascota de otra persona");
            }
            return mascota;
        }

        // Compatibilidad con el frontend anterior: se usa o se registra la mascota del dueño por nombre
        if (personal) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "Debes indicar la mascota (mascotaId)");
        }
        if (datos.mascota() == null || datos.mascota().isBlank()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "Debes indicar la mascota");
        }
        String especie = datos.especie() == null ? "" : datos.especie().trim().toLowerCase();
        if (!ESPECIES.contains(especie)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "La especie debe ser perro, gato, conejo o ave");
        }
        String nombre = datos.mascota().trim();
        return mascotas.findByDuenoIdAndNombreIgnoreCaseAndEspecie(actor.id(), nombre, especie)
                .orElseGet(() -> registrarMascota(actor.id(), nombre, especie));
    }

    private Mascota registrarMascota(Long duenoId, String nombre, String especie) {
        Usuario dueno = usuarios.findById(duenoId)
                .orElseThrow(() -> new ApiException(HttpStatus.UNAUTHORIZED, "Sesión inválida o vencida"));
        Mascota mascota = new Mascota();
        mascota.setDueno(dueno);
        mascota.setNombre(nombre);
        mascota.setEspecie(especie);
        mascota.setCreadaEn(LocalDateTime.now(ZONA_CHILE));
        return mascotas.save(mascota);
    }

    // Deja constancia de cada cambio de estado: cuál, cuándo y quién lo hizo
    private void registrarHistorial(Cita cita, String estado, String nota, UsuarioAutenticado actor) {
        HistorialCita registro = new HistorialCita();
        registro.setCita(cita);
        registro.setEstado(estado);
        registro.setNota(nota);
        registro.setActor(usuarios.findById(actor.id()).orElse(null));
        registro.setFecha(LocalDateTime.now(ZONA_CHILE));
        historial.save(registro);
    }

    // Regla de negocio: no se puede ocupar un horario que ya tiene citas confirmadas
    private void verificarHorarioLibre(LocalDate fecha, String hora, Long idCita) {
        long ocupadas = citas.countByFechaAndHoraAndEstadoAndIdNot(fecha, hora, CONFIRMADA, idCita);
        if (ocupadas >= maximoPorHorario) {
            throw new ApiException(HttpStatus.CONFLICT,
                    "Ese horario ya está ocupado por otra cita confirmada");
        }
    }

    // Solo se puede confirmar o reagendar una cita pendiente o reagendada
    private void exigirAbierta(Cita cita, String accion) {
        if (!PENDIENTE.equals(cita.getEstado()) && !REAGENDADA.equals(cita.getEstado())) {
            throw new ApiException(HttpStatus.CONFLICT,
                    "No se puede " + accion + " una cita que está " + cita.getEstado());
        }
    }

    private int calcularPrecio(Servicio servicio, boolean urgencia) {
        boolean enOferta = Boolean.TRUE.equals(servicio.getOferta()) && servicio.getPrecioOferta() != null;
        int base = enOferta ? servicio.getPrecioOferta() : servicio.getPrecio();
        return urgencia ? base + RECARGO_URGENCIA : base;
    }

    private LocalDate validarFecha(String texto) {
        LocalDate fecha;
        try {
            fecha = LocalDate.parse(texto);
        } catch (DateTimeParseException e) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "La fecha no es válida");
        }
        if (fecha.isBefore(LocalDate.now(ZONA_CHILE))) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "La fecha no puede ser anterior a hoy");
        }
        return fecha;
    }

    private String validarHora(String texto) {
        String hora = texto.trim();
        if (!HORARIOS.contains(hora)) {
            throw new ApiException(HttpStatus.BAD_REQUEST,
                    "La hora debe ser una de las horas de atención (09:00 a 12:00 y 15:00 a 17:30)");
        }
        return hora;
    }

    // El personal accede a cualquier cita; el dueño solo a las suyas
    private void verificarAcceso(Cita cita, UsuarioAutenticado actor) {
        if (!Roles.esPersonal(actor.rol()) && !cita.getUsuario().getId().equals(actor.id())) {
            throw new ApiException(HttpStatus.FORBIDDEN, "No puedes acceder a la cita de otra persona");
        }
    }

    private Cita buscar(Long id) {
        return citas.findById(id)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Cita no encontrada"));
    }
}
