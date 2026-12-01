package cl.duoc.veterinaria.repository;

import cl.duoc.veterinaria.model.Categoria;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;

public interface CategoriaRepository extends JpaRepository<Categoria, Long> {

    // El nombre de una categoría es único sin distinguir mayúsculas
    boolean existsByNombreIgnoreCase(String nombre);

    Optional<Categoria> findByNombreIgnoreCase(String nombre);
}
