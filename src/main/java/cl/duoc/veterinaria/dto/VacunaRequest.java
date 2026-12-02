package cl.duoc.veterinaria.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

// Una vacuna aplicada. Dentro de una atención no lleva mascotaId (es la de la atención).
public record VacunaRequest(

        // Solo se usa al registrar una vacuna por separado
        Long mascotaId,

        @NotBlank(message = "El nombre de la vacuna es requerido")
        @Size(max = 100, message = "El nombre de la vacuna no puede superar los 100 caracteres")
        String nombre,

        // Si no viene, se entiende que se aplicó hoy
        @Pattern(regexp = "^$|\\d{4}-\\d{2}-\\d{2}", message = "La fecha de aplicación debe tener el formato AAAA-MM-DD")
        String fechaAplicacion,

        // Si no viene, la vacuna no genera avisos
        @Pattern(regexp = "^$|\\d{4}-\\d{2}-\\d{2}", message = "La fecha de vencimiento debe tener el formato AAAA-MM-DD")
        String fechaVencimiento
) {
}
