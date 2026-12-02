package cl.duoc.veterinaria.dto;

import cl.duoc.veterinaria.model.Vacuna;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;

// Aviso de una vacuna próxima a vencer (o ya vencida)
public record VacunaAvisoResponse(
        Long vacunaId,
        Long mascotaId,
        String mascota,
        Long duenoId,
        String dueno,
        String duenoCorreo,
        String vacuna,
        String fechaVencimiento,
        long diasRestantes,
        String estado
) {

    // diasRestantes es negativo si la vacuna ya venció
    public static VacunaAvisoResponse desde(Vacuna v, LocalDate hoy) {
        long dias = ChronoUnit.DAYS.between(hoy, v.getFechaVencimiento());
        return new VacunaAvisoResponse(
                v.getId(),
                v.getMascota().getId(),
                v.getMascota().getNombre(),
                v.getMascota().getDueno().getId(),
                v.getMascota().getDueno().getNombre(),
                v.getMascota().getDueno().getCorreo(),
                v.getNombre(),
                v.getFechaVencimiento().toString(),
                dias,
                dias < 0 ? "vencida" : "por vencer");
    }
}
