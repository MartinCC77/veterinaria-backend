package cl.duoc.veterinaria.service;

import cl.duoc.veterinaria.dto.MascotaRequest;
import cl.duoc.veterinaria.dto.MascotaResponse;
import cl.duoc.veterinaria.exception.ApiException;
import cl.duoc.veterinaria.model.Mascota;
import cl.duoc.veterinaria.model.Usuario;
import cl.duoc.veterinaria.repository.CitaRepository;
import cl.duoc.veterinaria.repository.MascotaRepository;
import cl.duoc.veterinaria.repository.UsuarioRepository;
import cl.duoc.veterinaria.security.Roles;
import cl.duoc.veterinaria.security.UsuarioAutenticado;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.ZoneId;
import java.time.format.DateTimeParseException;
import java.util.List;
import java.util.Set;
import org.springframework.data.domain.Sort;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

@Service
public class MascotaService {

    private static final ZoneId ZONA_CHILE = ZoneId.of("America/Santiago");
    private static final Set<String> ESPECIES = Set.of("perro", "gato", "conejo", "ave");

    private final MascotaRepository mascotas;
    private final UsuarioRepository usuarios;
    private final CitaRepository citas;

    public MascotaService(MascotaRepository mascotas, UsuarioRepository usuarios, CitaRepository citas) {
        this.mascotas = mascotas;
        this.usuarios = usuarios;
        this.citas = citas;
    }

    // CREAR: el dueño registra las suyas; el personal las registra a nombre de un cliente (duenoId)
    public MascotaResponse crear(MascotaRequest datos, UsuarioAutenticado actor) {
        Usuario dueno = resolverDueno(datos.duenoId(), actor);
        Mascota mascota = new Mascota();
        mascota.setDueno(dueno);
        mascota.setCreadaEn(LocalDateTime.now(ZONA_CHILE));
        copiarDatos(mascota, datos);
        return MascotaResponse.desde(mascotas.save(mascota));
    }

    // LISTAR: el dueño ve solo las suyas; el personal ve todas (o las de un dueño, con duenoId)
    public List<MascotaResponse> listar(UsuarioAutenticado actor, Long duenoId) {
        List<Mascota> base;
        if (Roles.esPersonal(actor.rol())) {
            base = duenoId != null
                    ? mascotas.findByDuenoIdOrderByNombreAsc(duenoId)
                    : mascotas.findAll(Sort.by("nombre"));
        } else {
            base = mascotas.findByDuenoIdOrderByNombreAsc(actor.id());
        }
        return base.stream().map(MascotaResponse::desde).toList();
    }

    // LEER una: el dueño solo si es suya
    public MascotaResponse obtener(Long id, UsuarioAutenticado actor) {
        Mascota mascota = buscar(id);
        verificarAcceso(mascota, actor);
        return MascotaResponse.desde(mascota);
    }

    // ACTUALIZAR: el dueño la suya; el personal (por ejemplo, recepción) cualquiera
    public MascotaResponse actualizar(Long id, MascotaRequest datos, UsuarioAutenticado actor) {
        Mascota mascota = buscar(id);
        verificarAcceso(mascota, actor);
        copiarDatos(mascota, datos);
        return MascotaResponse.desde(mascotas.save(mascota));
    }

    // ELIMINAR: el dueño la suya o el administrador; no si ya tiene citas
    public void eliminar(Long id, UsuarioAutenticado actor) {
        Mascota mascota = buscar(id);
        boolean esSuya = mascota.getDueno().getId().equals(actor.id());
        if (!esSuya && !Roles.esAdministrador(actor.rol())) {
            throw new ApiException(HttpStatus.FORBIDDEN, "No puedes eliminar la mascota de otra persona");
        }
        if (citas.existsByMascotaId(id)) {
            throw new ApiException(HttpStatus.CONFLICT, "No se puede eliminar: la mascota tiene citas registradas");
        }
        mascotas.delete(mascota);
    }

    // ---- métodos auxiliares ----

    private Usuario resolverDueno(Long duenoId, UsuarioAutenticado actor) {
        if (Roles.esPersonal(actor.rol())) {
            if (duenoId == null) {
                throw new ApiException(HttpStatus.BAD_REQUEST, "Debes indicar el dueño de la mascota (duenoId)");
            }
            return usuarios.findById(duenoId)
                    .filter(u -> Roles.DUENO.equals(u.getRol()))
                    .orElseThrow(() -> new ApiException(HttpStatus.BAD_REQUEST, "El dueño indicado no existe"));
        }
        if (duenoId != null && !duenoId.equals(actor.id())) {
            throw new ApiException(HttpStatus.FORBIDDEN, "No puedes registrar mascotas a nombre de otra persona");
        }
        return usuarios.findById(actor.id())
                .orElseThrow(() -> new ApiException(HttpStatus.UNAUTHORIZED, "Sesión inválida o vencida"));
    }

    private void copiarDatos(Mascota mascota, MascotaRequest datos) {
        String especie = datos.especie().trim().toLowerCase();
        if (!ESPECIES.contains(especie)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "La especie debe ser perro, gato, conejo o ave");
        }
        mascota.setNombre(datos.nombre().trim());
        mascota.setEspecie(especie);
        mascota.setRaza(vacioANulo(datos.raza()));
        mascota.setSexo(vacioANulo(datos.sexo()));
        mascota.setFechaNacimiento(parsearNacimiento(datos.fechaNacimiento()));
        mascota.setObservaciones(vacioANulo(datos.observaciones()));
    }

    private LocalDate parsearNacimiento(String texto) {
        if (texto == null || texto.isBlank()) {
            return null;
        }
        LocalDate fecha;
        try {
            fecha = LocalDate.parse(texto);
        } catch (DateTimeParseException e) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "La fecha de nacimiento no es válida");
        }
        if (fecha.isAfter(LocalDate.now(ZONA_CHILE))) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "La fecha de nacimiento no puede ser futura");
        }
        return fecha;
    }

    private String vacioANulo(String texto) {
        return texto == null || texto.isBlank() ? null : texto.trim();
    }

    // El personal accede a cualquier mascota; el dueño solo a las suyas
    private void verificarAcceso(Mascota mascota, UsuarioAutenticado actor) {
        if (!Roles.esPersonal(actor.rol()) && !mascota.getDueno().getId().equals(actor.id())) {
            throw new ApiException(HttpStatus.FORBIDDEN, "No puedes acceder a la mascota de otra persona");
        }
    }

    private Mascota buscar(Long id) {
        return mascotas.findById(id)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Mascota no encontrada"));
    }
}
