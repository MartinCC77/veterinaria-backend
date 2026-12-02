package cl.duoc.veterinaria.dto;

import jakarta.validation.Valid;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.util.List;

// Datos que registra el veterinario al atender a una mascota
public record AtencionRequest(

        @NotNull(message = "La mascota es requerida")
        Long mascotaId,

        // Opcional: la cita que originó la atención
        Long citaId,

        @NotBlank(message = "El motivo es requerido")
        @Size(max = 500, message = "El motivo no puede superar los 500 caracteres")
        String motivo,

        @NotBlank(message = "El diagnóstico es requerido")
        @Size(max = 1000, message = "El diagnóstico no puede superar los 1000 caracteres")
        String diagnostico,

        @Size(max = 1000, message = "El tratamiento no puede superar los 1000 caracteres")
        String tratamiento,

        @Size(max = 500, message = "Los medicamentos no pueden superar los 500 caracteres")
        String medicamentos,

        @Pattern(regexp = "^$|\\d{4}-\\d{2}-\\d{2}", message = "El próximo control debe tener el formato AAAA-MM-DD")
        String proximoControl,

        @DecimalMin(value = "0.1", message = "El peso debe ser mayor a 0,1 kg")
        @DecimalMax(value = "200", message = "El peso no puede superar los 200 kg")
        Double pesoKg,

        @Size(max = 500, message = "Las observaciones no pueden superar los 500 caracteres")
        String observaciones,

        // Vacunas aplicadas durante esta atención (opcional)
        @Valid
        List<VacunaRequest> vacunas
) {
}
