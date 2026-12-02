package cl.duoc.veterinaria.security;

// Nombres de los roles y preguntas frecuentes sobre ellos, en un solo lugar
public final class Roles {

    public static final String ADMINISTRADOR = "administrador";
    public static final String RECEPCIONISTA = "recepcionista";
    public static final String VETERINARIO = "veterinario";
    public static final String DUENO = "dueno";

    private Roles() {
    }

    // El personal de la clínica: administrador, recepcionista y veterinario
    public static boolean esPersonal(String rol) {
        return ADMINISTRADOR.equals(rol) || RECEPCIONISTA.equals(rol) || VETERINARIO.equals(rol);
    }

    public static boolean esAdministrador(String rol) {
        return ADMINISTRADOR.equals(rol);
    }
}
