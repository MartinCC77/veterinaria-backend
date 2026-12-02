package cl.duoc.veterinaria.controller;

import cl.duoc.veterinaria.dto.MascotaRequest;
import cl.duoc.veterinaria.dto.MascotaResponse;
import cl.duoc.veterinaria.security.UsuarioAutenticado;
import cl.duoc.veterinaria.service.MascotaService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.security.SecurityRequirement;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/mascotas")
@Tag(name = "Mascotas", description = "Pacientes de la clínica. Cada dueño ve y gestiona las suyas; el personal ve todas")
@SecurityRequirement(name = "bearerAuth")
public class MascotaController {

    private final MascotaService service;

    public MascotaController(MascotaService service) {
        this.service = service;
    }

    @Operation(summary = "Registrar una mascota (el dueño la suya; el personal indica duenoId). 201, 400, 401, 403")
    @PostMapping
    public ResponseEntity<MascotaResponse> crear(@Valid @RequestBody MascotaRequest datos,
                                                 @AuthenticationPrincipal UsuarioAutenticado actor) {
        return ResponseEntity.status(HttpStatus.CREATED).body(service.crear(datos, actor));
    }

    @Operation(summary = "Listar mascotas: el dueño las suyas, el personal todas (filtro opcional duenoId). 200, 401")
    @GetMapping
    public List<MascotaResponse> listar(@RequestParam(required = false) Long duenoId,
                                        @AuthenticationPrincipal UsuarioAutenticado actor) {
        return service.listar(actor, duenoId);
    }

    @Operation(summary = "Ver una mascota (su dueño o el personal). 200, 401, 403, 404")
    @GetMapping("/{id}")
    public MascotaResponse obtener(@PathVariable Long id, @AuthenticationPrincipal UsuarioAutenticado actor) {
        return service.obtener(id, actor);
    }

    @Operation(summary = "Modificar una mascota (su dueño o el personal). 200, 400, 401, 403, 404")
    @PutMapping("/{id}")
    public MascotaResponse actualizar(@PathVariable Long id, @Valid @RequestBody MascotaRequest datos,
                                      @AuthenticationPrincipal UsuarioAutenticado actor) {
        return service.actualizar(id, datos, actor);
    }

    @Operation(summary = "Eliminar una mascota sin citas (su dueño o el administrador). 204, 401, 403, 404, 409")
    @DeleteMapping("/{id}")
    public ResponseEntity<Void> eliminar(@PathVariable Long id, @AuthenticationPrincipal UsuarioAutenticado actor) {
        service.eliminar(id, actor);
        return ResponseEntity.noContent().build();
    }
}
