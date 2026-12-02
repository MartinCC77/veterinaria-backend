package cl.duoc.veterinaria.repository;

import cl.duoc.veterinaria.model.Atencion;
import java.time.LocalDateTime;
import java.util.List;
import org.springframework.data.jpa.repository.JpaRepository;

public interface AtencionRepository extends JpaRepository<Atencion, Long> {

    // El historial de una mascota, de la atención más reciente a la más antigua
    List<Atencion> findByMascotaIdOrderByFechaDesc(Long mascotaId);

    // Una cita se atiende una sola vez
    boolean existsByCitaId(Long citaId);

    // Las atenciones de un período (para los reportes)
    List<Atencion> findByFechaBetween(LocalDateTime desde, LocalDateTime hasta);
}
