package cl.duoc.veterinaria.repository;

import cl.duoc.veterinaria.model.Mascota;
import java.util.List;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;

public interface MascotaRepository extends JpaRepository<Mascota, Long> {

    // Las mascotas de un dueño, ordenadas por nombre
    List<Mascota> findByDuenoIdOrderByNombreAsc(Long duenoId);

    Optional<Mascota> findByDuenoIdAndNombreIgnoreCaseAndEspecie(Long duenoId, String nombre, String especie);
}
