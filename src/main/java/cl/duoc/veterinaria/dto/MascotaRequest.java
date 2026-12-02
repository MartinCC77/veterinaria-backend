package cl.duoc.veterinaria.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

// Datos que llegan desde la app para registrar o modificar una mascota
public record MascotaRequest(

        @NotBlank(message = "El nombre de la mascota es requerido")
        @Size(min = 2, max = 100, message = "El nombre de la mascota debe tener entre 2 y 100 caracteres")
        String nombre,

        @NotBlank(message = "La especie es requerida")
        String especie,

        @Size(max = 60, message = "La raza no puede superar los 60 caracteres")
        String raza,

        @Pattern(regexp = "^$|macho|hembra", message = "El sexo debe ser macho o hembra")
        String sexo,

        @Pattern(regexp = "^$|\\d{4}-\\d{2}-\\d{2}", message = "La fecha de nacimiento debe tener el formato AAAA-MM-DD")
        String fechaNacimiento,

        @Size(max = 300, message = "Las observaciones no pueden superar los 300 caracteres")
        String observaciones,

        // Solo lo usa el personal para registrar la mascota de un cliente
        Long duenoId
) {
}
