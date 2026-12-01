package cl.duoc.veterinaria.dto;

import cl.duoc.veterinaria.model.Categoria;

// Datos que el servidor devuelve a la app, con la cantidad de servicios de la categoría
public record CategoriaResponse(Long id, String nombre, String descripcion, long cantidadServicios) {

    public static CategoriaResponse desde(Categoria categoria, long cantidadServicios) {
        return new CategoriaResponse(categoria.getId(), categoria.getNombre(),
                categoria.getDescripcion(), cantidadServicios);
    }
}
