package cl.duoc.veterinaria.dto;

import java.util.List;

// Ítems críticos de disponibilidad de atención
public record CriticosResponse(
        List<ServicioCritico> servicios,
        List<DiaCritico> dias,
        int umbralHorasLibres,
        int diasRevisados
) {

    // Un servicio con 2 o más citas pendientes de revisar
    public record ServicioCritico(Long servicioId, String servicio, String categoria, long citasPendientes) {
    }

    // Un día próximo con pocas horas libres
    public record DiaCritico(String fecha, int horasLibres, int horasTotales) {
    }
}
