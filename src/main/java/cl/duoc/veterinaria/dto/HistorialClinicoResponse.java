package cl.duoc.veterinaria.dto;

import java.util.List;

// El historial clínico de una mascota: sus atenciones y todas sus vacunas
public record HistorialClinicoResponse(
        MascotaResponse mascota,
        List<AtencionResponse> atenciones,
        List<VacunaResponse> vacunas
) {
}
