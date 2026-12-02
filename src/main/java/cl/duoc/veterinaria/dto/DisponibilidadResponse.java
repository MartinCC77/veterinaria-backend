package cl.duoc.veterinaria.dto;

import java.util.List;

// Las franjas de atención de un día y cuáles siguen libres
public record DisponibilidadResponse(String fecha, int cupoPorHorario, List<Hora> horas) {

    // libre es falso cuando las citas confirmadas ya completan el cupo de esa franja
    public record Hora(String hora, boolean libre, int confirmadas) {
    }
}
