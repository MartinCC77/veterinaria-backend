package cl.duoc.veterinaria.service;

import cl.duoc.veterinaria.dto.CategoriaRequest;
import cl.duoc.veterinaria.dto.CategoriaResponse;
import cl.duoc.veterinaria.exception.ApiException;
import cl.duoc.veterinaria.model.Categoria;
import cl.duoc.veterinaria.repository.CategoriaRepository;
import cl.duoc.veterinaria.repository.ServicioRepository;
import java.util.List;
import org.springframework.data.domain.Sort;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

@Service
public class CategoriaService {

    private final CategoriaRepository repository;
    private final ServicioRepository servicios;

    public CategoriaService(CategoriaRepository repository, ServicioRepository servicios) {
        this.repository = repository;
        this.servicios = servicios;
    }

    // LEER todas (público), ordenadas por nombre
    public List<CategoriaResponse> listar() {
        return repository.findAll(Sort.by("nombre")).stream().map(this::aRespuesta).toList();
    }

    // LEER una (público)
    public CategoriaResponse obtener(Long id) {
        return aRespuesta(buscar(id));
    }

    // CREAR: el nombre no se puede repetir
    public CategoriaResponse crear(CategoriaRequest datos) {
        String nombre = datos.nombre().trim();
        if (repository.existsByNombreIgnoreCase(nombre)) {
            throw new ApiException(HttpStatus.CONFLICT, "Ya existe una categoría con ese nombre");
        }
        Categoria categoria = new Categoria();
        categoria.setNombre(nombre);
        categoria.setDescripcion(limpiar(datos.descripcion()));
        return aRespuesta(repository.save(categoria));
    }

    // ACTUALIZAR: al renombrarla, sus servicios la siguen (están ligados por id)
    public CategoriaResponse actualizar(Long id, CategoriaRequest datos) {
        Categoria categoria = buscar(id);
        String nombre = datos.nombre().trim();
        if (!nombre.equalsIgnoreCase(categoria.getNombre()) && repository.existsByNombreIgnoreCase(nombre)) {
            throw new ApiException(HttpStatus.CONFLICT, "Ya existe una categoría con ese nombre");
        }
        categoria.setNombre(nombre);
        categoria.setDescripcion(limpiar(datos.descripcion()));
        return aRespuesta(repository.save(categoria));
    }

    // ELIMINAR: no se puede si tiene servicios
    public void eliminar(Long id) {
        Categoria categoria = buscar(id);
        if (servicios.existsByCategoriaId(id)) {
            throw new ApiException(HttpStatus.CONFLICT,
                    "No se puede eliminar la categoría porque tiene servicios asociados");
        }
        repository.delete(categoria);
    }

    // ---- métodos auxiliares ----

    private CategoriaResponse aRespuesta(Categoria categoria) {
        return CategoriaResponse.desde(categoria, servicios.countByCategoriaId(categoria.getId()));
    }

    private String limpiar(String texto) {
        return texto == null || texto.isBlank() ? null : texto.trim();
    }

    private Categoria buscar(Long id) {
        return repository.findById(id)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Categoría no encontrada"));
    }
}
