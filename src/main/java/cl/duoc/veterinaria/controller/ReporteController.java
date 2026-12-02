package cl.duoc.veterinaria.controller;

import cl.duoc.veterinaria.dto.CriticosResponse;
import cl.duoc.veterinaria.dto.ReporteResponse;
import cl.duoc.veterinaria.service.ReporteService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.security.SecurityRequirement;
import io.swagger.v3.oas.annotations.tags.Tag;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/reportes")
@Tag(name = "Reportes", description = "Reportes e ítems críticos calculados con los datos de la base. Solo el personal de la clínica")
@SecurityRequirement(name = "bearerAuth")
public class ReporteController {

    private final ReporteService service;

    public ReporteController(ReporteService service) {
        this.service = service;
    }

    @Operation(summary = "Reporte de un período (por defecto, los últimos 30 días): citas por estado y servicio, atenciones, pacientes nuevos y vacunas. 200, 400, 401, 403")
    @GetMapping("/resumen")
    public ReporteResponse resumen(@RequestParam(required = false) String desde,
                                   @RequestParam(required = false) String hasta) {
        return service.resumen(desde, hasta);
    }

    @Operation(summary = "Ítems críticos: servicios con 2 o más citas pendientes y días próximos con pocas horas libres. 200, 400, 401, 403")
    @GetMapping("/criticos")
    public CriticosResponse criticos(@RequestParam(required = false) Integer dias,
                                     @RequestParam(required = false) Integer umbral) {
        return service.criticos(dias, umbral);
    }
}
