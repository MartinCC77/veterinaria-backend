package cl.duoc.veterinaria.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

// Datos que llegan desde la app para solicitar una cita.
// No incluye precio ni dueño: los calcula el servidor a partir de la mascota y el servicio.
public record CitaRequest(

        // Lo normal: el id de una mascota ya registrada
        Long mascotaId,

        // Compatibilidad con el frontend anterior: nombre y especie de la mascota del dueño
        @Size(max = 100, message = "El nombre de la mascota no puede superar los 100 caracteres")
        String mascota,

        String especie,

        @NotNull(message = "El servicio es requerido")
        Long servicioId,

        @NotBlank(message = "La fecha es requerida")
        @Pattern(regexp = "\\d{4}-\\d{2}-\\d{2}", message = "La fecha debe tener el formato AAAA-MM-DD")
        String fecha,

        @NotBlank(message = "La hora es requerida")
        String hora,

        @NotBlank(message = "El motivo es requerido")
        @Size(max = 500, message = "El motivo no puede superar los 500 caracteres")
        String motivo,

        // Si no viene, se entiende que no es urgencia
        Boolean urgencia
) {
}
