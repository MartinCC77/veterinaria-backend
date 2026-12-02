package cl.duoc.veterinaria.dto;

import java.util.List;

// Resumen de una cita que se puede consultar cuantas veces se necesite
public record ComprobanteResponse(
        String codigo,
        String estado,
        String emitidoEn,
        Dueno dueno,
        MascotaDatos mascota,
        ServicioDatos servicio,
        String fecha,
        String hora,
        String motivo,
        Boolean urgencia,
        Integer precioBase,
        Integer recargoUrgencia,
        Integer total,
        List<Movimiento> historial
) {

    public record Dueno(String nombre, String correo, String telefono) {
    }

    public record MascotaDatos(Long id, String nombre, String especie) {
    }

    public record ServicioDatos(Long id, String codigo, String nombre, String categoria) {
    }

    // Un cambio de estado: qué pasó, cuándo y quién lo hizo
    public record Movimiento(String estado, String nota, String fecha, String por) {
    }
}
