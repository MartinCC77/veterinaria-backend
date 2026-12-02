package cl.duoc.veterinaria.dto;

import cl.duoc.veterinaria.model.Mascota;

// Datos que el servidor devuelve a la app
public record MascotaResponse(
        Long id,
        Long duenoId,
        String dueno,
        String nombre,
        String especie,
        String raza,
        String sexo,
        String fechaNacimiento,
        String observaciones,
        String creadaEn
) {

    public static MascotaResponse desde(Mascota m) {
        return new MascotaResponse(
                m.getId(),
                m.getDueno().getId(),
                m.getDueno().getNombre(),
                m.getNombre(),
                m.getEspecie(),
                m.getRaza(),
                m.getSexo(),
                m.getFechaNacimiento() == null ? null : m.getFechaNacimiento().toString(),
                m.getObservaciones(),
                m.getCreadaEn().toString());
    }
}
