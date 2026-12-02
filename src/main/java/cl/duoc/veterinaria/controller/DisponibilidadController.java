package cl.duoc.veterinaria.controller;

import cl.duoc.veterinaria.dto.DisponibilidadResponse;
import cl.duoc.veterinaria.service.CitaService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/disponibilidad")
@Tag(name = "Disponibilidad", description = "Horas libres de atención por fecha (público)")
public class DisponibilidadController {

    private final CitaService service;

    public DisponibilidadController(CitaService service) {
        this.service = service;
    }

    @Operation(summary = "Horas de atención de una fecha y cuáles siguen libres. 200, 400")
    @GetMapping
    public DisponibilidadResponse consultar(@RequestParam String fecha) {
        return service.disponibilidad(fecha);
    }
}
