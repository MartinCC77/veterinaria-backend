package cl.duoc.veterinaria.controller;

import cl.duoc.veterinaria.dto.VacunaAvisoResponse;
import cl.duoc.veterinaria.dto.VacunaRequest;
import cl.duoc.veterinaria.dto.VacunaResponse;
import cl.duoc.veterinaria.security.UsuarioAutenticado;
import cl.duoc.veterinaria.service.AtencionService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.security.SecurityRequirement;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/vacunas")
@Tag(name = "Vacunas", description = "Registro de vacunas y avisos de vencimiento")
@SecurityRequirement(name = "bearerAuth")
public class VacunaController {

    private final AtencionService service;

    public VacunaController(AtencionService service) {
        this.service = service;
    }

    @Operation(summary = "Registrar una vacuna por separado (veterinario o administrador). 201, 400, 401, 403")
    @PostMapping
    public ResponseEntity<VacunaResponse> registrar(@Valid @RequestBody VacunaRequest datos,
                                                    @AuthenticationPrincipal UsuarioAutenticado actor) {
        return ResponseEntity.status(HttpStatus.CREATED).body(service.registrarVacuna(datos, actor));
    }

    @Operation(summary = "Avisos de vacunas por vencer o vencidas (dias, por defecto 30). El dueño ve las suyas; el personal todas. 200, 400, 401")
    @GetMapping("/por-vencer")
    public List<VacunaAvisoResponse> porVencer(@RequestParam(required = false) Integer dias,
                                               @AuthenticationPrincipal UsuarioAutenticado actor) {
        return service.avisos(dias, actor);
    }
}
