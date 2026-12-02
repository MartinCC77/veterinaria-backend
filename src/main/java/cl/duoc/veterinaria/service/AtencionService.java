package cl.duoc.veterinaria.service;

import cl.duoc.veterinaria.dto.AtencionRequest;
import cl.duoc.veterinaria.dto.AtencionResponse;
import cl.duoc.veterinaria.dto.HistorialClinicoResponse;
import cl.duoc.veterinaria.dto.MascotaResponse;
import cl.duoc.veterinaria.dto.VacunaAvisoResponse;
import cl.duoc.veterinaria.dto.VacunaRequest;
import cl.duoc.veterinaria.dto.VacunaResponse;
import cl.duoc.veterinaria.exception.ApiException;
import cl.duoc.veterinaria.model.Atencion;
import cl.duoc.veterinaria.model.Cita;
import cl.duoc.veterinaria.model.Mascota;
import cl.duoc.veterinaria.model.Usuario;
import cl.duoc.veterinaria.model.Vacuna;
import cl.duoc.veterinaria.repository.AtencionRepository;
import cl.duoc.veterinaria.repository.CitaRepository;
import cl.duoc.veterinaria.repository.MascotaRepository;
import cl.duoc.veterinaria.repository.UsuarioRepository;
import cl.duoc.veterinaria.repository.VacunaRepository;
import cl.duoc.veterinaria.security.Roles;
import cl.duoc.veterinaria.security.UsuarioAutenticado;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.ZoneId;
import java.time.format.DateTimeParseException;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.stream.Collectors;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class AtencionService {

    private static final ZoneId ZONA_CHILE = ZoneId.of("America/Santiago");

    private final AtencionRepository atenciones;
    private final VacunaRepository vacunas;
    private final MascotaRepository mascotas;
    private final CitaRepository citas;
    private final UsuarioRepository usuarios;

    public AtencionService(AtencionRepository atenciones, VacunaRepository vacunas, MascotaRepository mascotas,
                           CitaRepository citas, UsuarioRepository usuarios) {
        this.atenciones = atenciones;
        this.vacunas = vacunas;
        this.mascotas = mascotas;
        this.citas = citas;
        this.usuarios = usuarios;
    }

    // REGISTRAR una atención (veterinario o administrador, lo exige SecurityConfig),
    // con las vacunas que se aplicaron en ella
    @Transactional
    public AtencionResponse registrar(AtencionRequest datos, UsuarioAutenticado actor) {
        Mascota mascota = buscarMascota(datos.mascotaId());

        Cita cita = null;
        if (datos.citaId() != null) {
            cita = citas.findById(datos.citaId())
                    .orElseThrow(() -> new ApiException(HttpStatus.BAD_REQUEST, "La cita indicada no existe"));
            if (!cita.getMascota().getId().equals(mascota.getId())) {
                throw new ApiException(HttpStatus.BAD_REQUEST, "La cita no corresponde a esa mascota");
            }
            if (atenciones.existsByCitaId(cita.getId())) {
                throw new ApiException(HttpStatus.CONFLICT, "Esa cita ya tiene una atención registrada");
            }
        }

        LocalDate hoy = LocalDate.now(ZONA_CHILE);
        LocalDate proximoControl = parsearFecha(datos.proximoControl(), "El próximo control");
        if (proximoControl != null && proximoControl.isBefore(hoy)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "El próximo control no puede ser anterior a hoy");
        }
        Usuario veterinario = buscarUsuario(actor);

        Atencion atencion = new Atencion();
        atencion.setMascota(mascota);
        atencion.setCita(cita);
        atencion.setVeterinario(veterinario);
        atencion.setFecha(LocalDateTime.now(ZONA_CHILE));
        atencion.setMotivo(datos.motivo().trim());
        atencion.setDiagnostico(datos.diagnostico().trim());
        atencion.setTratamiento(vacioANulo(datos.tratamiento()));
        atencion.setMedicamentos(vacioANulo(datos.medicamentos()));
        atencion.setProximoControl(proximoControl);
        atencion.setPesoKg(datos.pesoKg());
        atencion.setObservaciones(vacioANulo(datos.observaciones()));
        atencion = atenciones.save(atencion);

        List<Vacuna> aplicadas = new ArrayList<>();
        if (datos.vacunas() != null) {
            for (VacunaRequest v : datos.vacunas()) {
                aplicadas.add(guardarVacuna(mascota, atencion, veterinario, v, hoy));
            }
        }
        return AtencionResponse.desde(atencion, aplicadas);
    }

    // REGISTRAR una vacuna por separado (por ejemplo, una aplicada antes de llegar a la clínica)
    @Transactional
    public VacunaResponse registrarVacuna(VacunaRequest datos, UsuarioAutenticado actor) {
        if (datos.mascotaId() == null) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "La mascota es requerida");
        }
        Mascota mascota = buscarMascota(datos.mascotaId());
        Vacuna vacuna = guardarVacuna(mascota, null, buscarUsuario(actor), datos, LocalDate.now(ZONA_CHILE));
        return VacunaResponse.desde(vacuna);
    }

    // HISTORIAL CLÍNICO: su dueño o el personal clínico. La recepción no lo ve.
    public HistorialClinicoResponse historial(Long mascotaId, UsuarioAutenticado actor) {
        Mascota mascota = buscarMascota(mascotaId);
        boolean esDueno = mascota.getDueno().getId().equals(actor.id());
        if (!esDueno && !Roles.esClinico(actor.rol())) {
            throw new ApiException(HttpStatus.FORBIDDEN, "No puedes ver el historial clínico de esta mascota");
        }

        List<Vacuna> todas = vacunas.findByMascotaIdOrderByFechaAplicacionDesc(mascotaId);
        Map<Long, List<Vacuna>> porAtencion = todas.stream()
                .filter(v -> v.getAtencion() != null)
                .collect(Collectors.groupingBy(v -> v.getAtencion().getId()));

        List<AtencionResponse> lista = atenciones.findByMascotaIdOrderByFechaDesc(mascotaId).stream()
                .map(a -> AtencionResponse.desde(a, porAtencion.getOrDefault(a.getId(), List.of())))
                .toList();
        return new HistorialClinicoResponse(
                MascotaResponse.desde(mascota), lista, todas.stream().map(VacunaResponse::desde).toList());
    }

    // AVISOS: vacunas que vencen dentro de los próximos "dias" días o que ya vencieron.
    // De cada vacuna solo cuenta la dosis más reciente (si ya se revacunó, no hay aviso).
    // El dueño ve las de sus mascotas; el personal ve todas, para poder avisar a los clientes.
    public List<VacunaAvisoResponse> avisos(Integer dias, UsuarioAutenticado actor) {
        int ventana = dias == null ? 30 : dias;
        if (ventana < 1 || ventana > 365) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "Los días deben estar entre 1 y 365");
        }
        LocalDate hoy = LocalDate.now(ZONA_CHILE);
        LocalDate limite = hoy.plusDays(ventana);

        Map<String, Vacuna> ultimas = new HashMap<>();
        for (Vacuna v : vacunas.findByFechaVencimientoIsNotNull()) {
            String clave = v.getMascota().getId() + "|" + v.getNombre().trim().toLowerCase();
            Vacuna previa = ultimas.get(clave);
            if (previa == null || v.getFechaVencimiento().isAfter(previa.getFechaVencimiento())) {
                ultimas.put(clave, v);
            }
        }

        boolean ve_todas = Roles.esPersonal(actor.rol());
        return ultimas.values().stream()
                .filter(v -> !v.getFechaVencimiento().isAfter(limite))
                .filter(v -> ve_todas || v.getMascota().getDueno().getId().equals(actor.id()))
                .sorted(Comparator.comparing(Vacuna::getFechaVencimiento))
                .map(v -> VacunaAvisoResponse.desde(v, hoy))
                .toList();
    }

    // ---- métodos auxiliares ----

    private Vacuna guardarVacuna(Mascota mascota, Atencion atencion, Usuario registradaPor,
                                 VacunaRequest datos, LocalDate hoy) {
        LocalDate aplicacion = parsearFecha(datos.fechaAplicacion(), "La fecha de aplicación");
        if (aplicacion == null) {
            aplicacion = hoy;
        }
        if (aplicacion.isAfter(hoy)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "La fecha de aplicación no puede ser futura");
        }
        LocalDate vencimiento = parsearFecha(datos.fechaVencimiento(), "La fecha de vencimiento");
        if (vencimiento != null && vencimiento.isBefore(aplicacion)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "El vencimiento no puede ser anterior a la aplicación");
        }

        Vacuna vacuna = new Vacuna();
        vacuna.setMascota(mascota);
        vacuna.setAtencion(atencion);
        vacuna.setNombre(datos.nombre().trim());
        vacuna.setFechaAplicacion(aplicacion);
        vacuna.setFechaVencimiento(vencimiento);
        vacuna.setRegistradaPor(registradaPor);
        return vacunas.save(vacuna);
    }

    private LocalDate parsearFecha(String texto, String campo) {
        if (texto == null || texto.isBlank()) {
            return null;
        }
        try {
            return LocalDate.parse(texto);
        } catch (DateTimeParseException e) {
            throw new ApiException(HttpStatus.BAD_REQUEST, campo + " no es una fecha válida");
        }
    }

    private String vacioANulo(String texto) {
        return texto == null || texto.isBlank() ? null : texto.trim();
    }

    private Mascota buscarMascota(Long id) {
        return mascotas.findById(id)
                .orElseThrow(() -> new ApiException(HttpStatus.BAD_REQUEST, "La mascota indicada no existe"));
    }

    private Usuario buscarUsuario(UsuarioAutenticado actor) {
        return usuarios.findById(actor.id())
                .orElseThrow(() -> new ApiException(HttpStatus.UNAUTHORIZED, "Sesión inválida o vencida"));
    }
}
