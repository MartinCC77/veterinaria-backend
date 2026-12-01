package cl.duoc.veterinaria.dto;

import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

// Datos que llegan desde la app para modificar un usuario
public record UsuarioActualizarRequest(

        @NotBlank(message = "El nombre es requerido")
        @Size(max = 100, message = "El nombre no puede superar los 100 caracteres")
        String nombre,

        @NotBlank(message = "El correo es requerido")
        @Email(message = "El correo no tiene un formato válido")
        @Size(max = 150, message = "El correo no puede superar los 150 caracteres")
        String correo,

        // Opcional: si no viene, se mantiene la contraseña actual
        @Size(min = 6, max = 72, message = "La contraseña debe tener entre 6 y 72 caracteres")
        String contrasena,

        // Opcional: si no viene, se mantiene el rol actual
        @Pattern(regexp = "administrador|recepcionista|veterinario|dueno",
                message = "El rol debe ser administrador, recepcionista, veterinario o dueno")
        String rol,

        // Opcional: si no viene se mantiene; si viene vacío se borra
        @Pattern(regexp = "^$|^[0-9+() -]{8,20}$",
                message = "El teléfono debe tener entre 8 y 20 caracteres (números, +, espacios, paréntesis o guiones)")
        String telefono
) {
}
