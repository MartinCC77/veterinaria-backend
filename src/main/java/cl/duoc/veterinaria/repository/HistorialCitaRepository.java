package cl.duoc.veterinaria.repository;

import cl.duoc.veterinaria.model.HistorialCita;
import java.util.List;
import org.springframework.data.jpa.repository.JpaRepository;

public interface HistorialCitaRepository extends JpaRepository<HistorialCita, Long> {

    // Los cambios de estado de una cita, del más antiguo al más reciente
    List<HistorialCita> findByCitaIdOrderByFechaAscIdAsc(Long citaId);
}
