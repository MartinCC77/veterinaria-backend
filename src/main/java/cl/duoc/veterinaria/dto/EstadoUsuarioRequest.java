package cl.duoc.veterinaria.dto;

import jakarta.validation.constraints.NotNull;

// Activar (true) o desactivar (false) una cuenta
public record EstadoUsuarioRequest(

        @NotNull(message = "Debes indicar si la cuenta queda activa o desactivada")
        Boolean activo
) {
}
