package cl.duoc.veterinaria.dto;

import cl.duoc.veterinaria.model.Atencion;
import cl.duoc.veterinaria.model.Vacuna;
import java.util.List;

// Datos que el servidor devuelve a la app
public record AtencionResponse(
        Long id,
        Long mascotaId,
        String mascota,
        Long citaId,
        String citaCodigo,
        Long veterinarioId,
        String veterinario,
        String fecha,
        String motivo,
        String diagnostico,
        String tratamiento,
        String medicamentos,
        String proximoControl,
        Double pesoKg,
        String observaciones,
        List<VacunaResponse> vacunas
) {

    public static AtencionResponse desde(Atencion a, List<Vacuna> vacunas) {
        return new AtencionResponse(
                a.getId(),
                a.getMascota().getId(),
                a.getMascota().getNombre(),
                a.getCita() == null ? null : a.getCita().getId(),
                a.getCita() == null ? null : a.getCita().getCodigo(),
                a.getVeterinario().getId(),
                a.getVeterinario().getNombre(),
                a.getFecha().toString(),
                a.getMotivo(),
                a.getDiagnostico(),
                a.getTratamiento(),
                a.getMedicamentos(),
                a.getProximoControl() == null ? null : a.getProximoControl().toString(),
                a.getPesoKg(),
                a.getObservaciones(),
                vacunas.stream().map(VacunaResponse::desde).toList());
    }
}
