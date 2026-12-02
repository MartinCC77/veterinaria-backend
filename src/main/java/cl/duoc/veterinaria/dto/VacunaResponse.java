package cl.duoc.veterinaria.dto;

import cl.duoc.veterinaria.model.Vacuna;

// Datos que el servidor devuelve a la app
public record VacunaResponse(
        Long id,
        Long mascotaId,
        String mascota,
        Long atencionId,
        String nombre,
        String fechaAplicacion,
        String fechaVencimiento,
        String registradaPor
) {

    public static VacunaResponse desde(Vacuna v) {
        return new VacunaResponse(
                v.getId(),
                v.getMascota().getId(),
                v.getMascota().getNombre(),
                v.getAtencion() == null ? null : v.getAtencion().getId(),
                v.getNombre(),
                v.getFechaAplicacion().toString(),
                v.getFechaVencimiento() == null ? null : v.getFechaVencimiento().toString(),
                v.getRegistradaPor() == null ? null : v.getRegistradaPor().getNombre());
    }
}
