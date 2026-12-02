package cl.duoc.veterinaria.dto;

import java.util.List;

// Resumen de la actividad de la clínica en un período. Son cifras: no incluye datos clínicos.
public record ReporteResponse(
        String desde,
        String hasta,
        Citas citas,
        List<PorServicio> porServicio,
        Atenciones atenciones,
        PacientesNuevos pacientesNuevos,
        long vacunasAplicadas,
        List<PorDia> citasPorDia
) {

    // Las citas del período por estado, las de urgencia y lo facturado por las confirmadas
    public record Citas(long total, long pendientes, long confirmadas, long reagendadas, long canceladas,
                        long urgencias, long ingresosConfirmados) {
    }

    public record PorServicio(Long servicioId, String servicio, String categoria, long citas,
                              long confirmadas, long ingresos) {
    }

    // Las atenciones clínicas registradas y cuántas hizo cada veterinario
    public record Atenciones(long total, List<PorVeterinario> porVeterinario) {
    }

    public record PorVeterinario(String veterinario, long atenciones) {
    }

    // Mascotas registradas por primera vez en el período
    public record PacientesNuevos(long total, List<PorEspecie> porEspecie) {
    }

    public record PorEspecie(String especie, long cantidad) {
    }

    public record PorDia(String fecha, long citas) {
    }
}
