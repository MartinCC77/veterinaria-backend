package cl.duoc.veterinaria.service;

import cl.duoc.veterinaria.dto.CriticosResponse;
import cl.duoc.veterinaria.dto.DisponibilidadResponse;
import cl.duoc.veterinaria.dto.ReporteResponse;
import cl.duoc.veterinaria.exception.ApiException;
import cl.duoc.veterinaria.model.Atencion;
import cl.duoc.veterinaria.model.Cita;
import cl.duoc.veterinaria.model.Mascota;
import cl.duoc.veterinaria.model.Servicio;
import cl.duoc.veterinaria.repository.AtencionRepository;
import cl.duoc.veterinaria.repository.CitaRepository;
import cl.duoc.veterinaria.repository.MascotaRepository;
import cl.duoc.veterinaria.repository.VacunaRepository;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.ZoneId;
import java.time.format.DateTimeParseException;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.stream.Collectors;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

@Service
public class ReporteService {

    private static final ZoneId ZONA_CHILE = ZoneId.of("America/Santiago");
    private static final String PENDIENTE = "pendiente";
    private static final String CONFIRMADA = "confirmada";
    private static final String REAGENDADA = "reagendada";
    private static final String CANCELADA = "cancelada";

    private final CitaRepository citas;
    private final AtencionRepository atenciones;
    private final MascotaRepository mascotas;
    private final VacunaRepository vacunas;
    private final CitaService citaService;

    public ReporteService(CitaRepository citas, AtencionRepository atenciones, MascotaRepository mascotas,
                          VacunaRepository vacunas, CitaService citaService) {
        this.citas = citas;
        this.atenciones = atenciones;
        this.mascotas = mascotas;
        this.vacunas = vacunas;
        this.citaService = citaService;
    }

    // REPORTE del período. Si no se indican fechas, son los últimos 30 días.
    public ReporteResponse resumen(String desdeTexto, String hastaTexto) {
        LocalDate hasta = parsear(hastaTexto, "final");
        if (hasta == null) {
            hasta = LocalDate.now(ZONA_CHILE);
        }
        LocalDate desde = parsear(desdeTexto, "inicial");
        if (desde == null) {
            desde = hasta.minusDays(29);
        }
        if (desde.isAfter(hasta)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "La fecha inicial no puede ser posterior a la final");
        }
        if (ChronoUnit.DAYS.between(desde, hasta) > 365) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "El período no puede superar un año");
        }

        // ---- citas del período (por la fecha de la cita)
        List<Cita> delPeriodo = citas.findByFechaBetween(desde, hasta);
        long urgencias = delPeriodo.stream().filter(c -> Boolean.TRUE.equals(c.getUrgencia())).count();
        long ingresos = delPeriodo.stream()
                .filter(c -> CONFIRMADA.equals(c.getEstado()))
                .mapToLong(c -> c.getPrecioFinal())
                .sum();
        ReporteResponse.Citas resumenCitas = new ReporteResponse.Citas(
                delPeriodo.size(),
                contar(delPeriodo, PENDIENTE),
                contar(delPeriodo, CONFIRMADA),
                contar(delPeriodo, REAGENDADA),
                contar(delPeriodo, CANCELADA),
                urgencias,
                ingresos);

        // ---- por servicio
        List<ReporteResponse.PorServicio> porServicio = delPeriodo.stream()
                .collect(Collectors.groupingBy(c -> c.getServicio().getId()))
                .values().stream()
                .map(grupo -> {
                    Servicio servicio = grupo.get(0).getServicio();
                    List<Cita> confirmadas = grupo.stream().filter(c -> CONFIRMADA.equals(c.getEstado())).toList();
                    return new ReporteResponse.PorServicio(
                            servicio.getId(), servicio.getNombre(), servicio.getCategoria().getNombre(),
                            grupo.size(), confirmadas.size(),
                            confirmadas.stream().mapToLong(c -> c.getPrecioFinal()).sum());
                })
                .sorted((a, b) -> {
                    int comparacion = Long.compare(b.citas(), a.citas());
                    return comparacion != 0 ? comparacion : a.servicio().compareTo(b.servicio());
                })
                .toList();

        // ---- citas por día (con ceros en los días sin citas)
        Map<LocalDate, Long> conteo = delPeriodo.stream()
                .collect(Collectors.groupingBy(Cita::getFecha, Collectors.counting()));
        List<ReporteResponse.PorDia> porDia = new ArrayList<>();
        for (LocalDate dia = desde; !dia.isAfter(hasta); dia = dia.plusDays(1)) {
            porDia.add(new ReporteResponse.PorDia(dia.toString(), conteo.getOrDefault(dia, 0L)));
        }

        // ---- atenciones clínicas y pacientes nuevos (por la fecha en que se registraron)
        LocalDateTime inicio = desde.atStartOfDay();
        LocalDateTime fin = hasta.plusDays(1).atStartOfDay().minusNanos(1);

        List<Atencion> atenciones = this.atenciones.findByFechaBetween(inicio, fin);
        List<ReporteResponse.PorVeterinario> porVeterinario = atenciones.stream()
                .collect(Collectors.groupingBy(a -> a.getVeterinario().getNombre(), Collectors.counting()))
                .entrySet().stream()
                .map(e -> new ReporteResponse.PorVeterinario(e.getKey(), e.getValue()))
                .sorted((a, b) -> Long.compare(b.atenciones(), a.atenciones()))
                .toList();

        List<Mascota> nuevas = mascotas.findByCreadaEnBetween(inicio, fin);
        List<ReporteResponse.PorEspecie> porEspecie = nuevas.stream()
                .collect(Collectors.groupingBy(Mascota::getEspecie, Collectors.counting()))
                .entrySet().stream()
                .map(e -> new ReporteResponse.PorEspecie(e.getKey(), e.getValue()))
                .sorted((a, b) -> Long.compare(b.cantidad(), a.cantidad()))
                .toList();

        long vacunasAplicadas = vacunas.findByFechaAplicacionBetween(desde, hasta).size();

        return new ReporteResponse(
                desde.toString(), hasta.toString(),
                resumenCitas, porServicio,
                new ReporteResponse.Atenciones(atenciones.size(), porVeterinario),
                new ReporteResponse.PacientesNuevos(nuevas.size(), porEspecie),
                vacunasAplicadas, porDia);
    }

    // ÍTEMS CRÍTICOS: servicios con 2 o más citas pendientes, y días próximos (de lunes a sábado)
    // en que quedan pocas horas libres. Se calculan con las citas guardadas en la base de datos.
    public CriticosResponse criticos(Integer dias, Integer umbral) {
        int ventana = dias == null ? 14 : dias;
        if (ventana < 1 || ventana > 60) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "Los días a revisar deben estar entre 1 y 60");
        }
        int limite = umbral == null ? 3 : umbral;
        if (limite < 0 || limite > 20) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "El umbral de horas libres debe estar entre 0 y 20");
        }

        List<CriticosResponse.ServicioCritico> servicios = citas.findByEstado(PENDIENTE).stream()
                .collect(Collectors.groupingBy(c -> c.getServicio().getId()))
                .values().stream()
                .filter(grupo -> grupo.size() >= 2)
                .map(grupo -> {
                    Servicio servicio = grupo.get(0).getServicio();
                    return new CriticosResponse.ServicioCritico(
                            servicio.getId(), servicio.getNombre(), servicio.getCategoria().getNombre(), grupo.size());
                })
                .sorted((a, b) -> Long.compare(b.citasPendientes(), a.citasPendientes()))
                .toList();

        List<CriticosResponse.DiaCritico> diasCriticos = new ArrayList<>();
        LocalDate hoy = LocalDate.now(ZONA_CHILE);
        for (int i = 0; i < ventana; i++) {
            LocalDate fecha = hoy.plusDays(i);
            if (fecha.getDayOfWeek() == DayOfWeek.SUNDAY) {
                continue;
            }
            DisponibilidadResponse disponibilidad = citaService.disponibilidad(fecha.toString());
            int libres = (int) disponibilidad.horas().stream().filter(DisponibilidadResponse.Hora::libre).count();
            if (libres <= limite) {
                diasCriticos.add(new CriticosResponse.DiaCritico(fecha.toString(), libres, disponibilidad.horas().size()));
            }
        }
        return new CriticosResponse(servicios, diasCriticos, limite, ventana);
    }

    // ---- métodos auxiliares ----

    private long contar(List<Cita> lista, String estado) {
        return lista.stream().filter(c -> estado.equals(c.getEstado())).count();
    }

    private LocalDate parsear(String texto, String cual) {
        if (texto == null || texto.isBlank()) {
            return null;
        }
        try {
            return LocalDate.parse(texto);
        } catch (DateTimeParseException e) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "La fecha " + cual + " debe tener el formato AAAA-MM-DD");
        }
    }
}
