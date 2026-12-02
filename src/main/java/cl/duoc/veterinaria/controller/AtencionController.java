package cl.duoc.veterinaria.controller;

import cl.duoc.veterinaria.dto.AtencionRequest;
import cl.duoc.veterinaria.dto.AtencionResponse;
import cl.duoc.veterinaria.dto.HistorialClinicoResponse;
import cl.duoc.veterinaria.security.UsuarioAutenticado;
import cl.duoc.veterinaria.service.AtencionService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.security.SecurityRequirement;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1")
@Tag(name = "Atención clínica", description = "Atenciones, diagnóstico y tratamiento. Solo el personal clínico las registra; el dueño ve el historial de sus mascotas")
@SecurityRequirement(name = "bearerAuth")
public class AtencionController {

    private final AtencionService service;

    public AtencionController(AtencionService service) {
        this.service = service;
    }

    @Operation(summary = "Registrar una atención clínica, con las vacunas aplicadas (veterinario o administrador). 201, 400, 401, 403, 409")
    @PostMapping("/atenciones")
    public ResponseEntity<AtencionResponse> registrar(@Valid @RequestBody AtencionRequest datos,
                                                      @AuthenticationPrincipal UsuarioAutenticado actor) {
        return ResponseEntity.status(HttpStatus.CREATED).body(service.registrar(datos, actor));
    }

    @Operation(summary = "Historial clínico y de vacunas de una mascota (su dueño o el personal clínico; la recepción no). 200, 401, 403, 404")
    @GetMapping("/mascotas/{id}/historial")
    public HistorialClinicoResponse historial(@PathVariable Long id,
                                              @AuthenticationPrincipal UsuarioAutenticado actor) {
        return service.historial(id, actor);
    }
}
