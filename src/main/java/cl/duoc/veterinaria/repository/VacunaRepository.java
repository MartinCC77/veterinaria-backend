package cl.duoc.veterinaria.repository;

import cl.duoc.veterinaria.model.Vacuna;
import java.util.List;
import java.time.LocalDate;
import org.springframework.data.jpa.repository.JpaRepository;

public interface VacunaRepository extends JpaRepository<Vacuna, Long> {

    List<Vacuna> findByMascotaIdOrderByFechaAplicacionDesc(Long mascotaId);

    // Las vacunas que sí tienen vencimiento (las únicas que generan avisos)
    List<Vacuna> findByFechaVencimientoIsNotNull();

    // Las vacunas aplicadas en un período
    List<Vacuna> findByFechaAplicacionBetween(LocalDate desde, LocalDate hasta);
}
