package cl.duoc.veterinaria.config;

import cl.duoc.veterinaria.model.Categoria;
import cl.duoc.veterinaria.model.Mascota;
import cl.duoc.veterinaria.model.Servicio;
import cl.duoc.veterinaria.model.Usuario;
import cl.duoc.veterinaria.repository.CategoriaRepository;
import cl.duoc.veterinaria.repository.MascotaRepository;
import cl.duoc.veterinaria.repository.ServicioRepository;
import cl.duoc.veterinaria.repository.UsuarioRepository;
import java.time.LocalDate;
import java.time.LocalDateTime;
import org.springframework.boot.CommandLineRunner;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Component;

// Se ejecuta al arrancar: si las tablas están vacías, crea los datos de demostración
@Component
public class DataInitializer implements CommandLineRunner {

    private final UsuarioRepository usuarios;
    private final CategoriaRepository categorias;
    private final ServicioRepository servicios;
    private final MascotaRepository mascotas;
    private final PasswordEncoder passwordEncoder;

    public DataInitializer(UsuarioRepository usuarios, CategoriaRepository categorias,
                           ServicioRepository servicios, MascotaRepository mascotas,
                           PasswordEncoder passwordEncoder) {
        this.usuarios = usuarios;
        this.categorias = categorias;
        this.servicios = servicios;
        this.mascotas = mascotas;
        this.passwordEncoder = passwordEncoder;
    }

    @Override
    public void run(String... args) {
        if (usuarios.count() == 0) {
            crearUsuario("Administrador San Marcos", "admin@sanmarcos.cl", "admin123", "administrador");
            crearUsuario("Recepcionista San Marcos", "recepcion@sanmarcos.cl", "recep123", "recepcionista");
            crearUsuario("Dra. Camila Rojas", "vet@sanmarcos.cl", "vet12345", "veterinario");
            crearUsuario("Juan Pérez", "juan@correo.cl", "dueno123", "dueno");
        }
        if (categorias.count() == 0) {
            crearCategoria("Consulta", "Atención médica general y controles de salud.");
            crearCategoria("Prevención", "Vacunas y desparasitación para evitar enfermedades.");
            crearCategoria("Cirugía", "Procedimientos quirúrgicos en pabellón equipado.");
        }
        if (servicios.count() == 0) {
            Categoria consulta = categoria("Consulta");
            Categoria prevencion = categoria("Prevención");
            Categoria cirugia = categoria("Cirugía");

            crearServicio("CON-001", consulta, "Consulta general", "Todas", 30, 18000, false, null,
                    "Examen físico y diagnóstico. La urgencia fuera de horario suma $10.000.",
                    "/Imagenes/ConsultaGeneral.jpg");
            crearServicio("PRE-001", prevencion, "Vacunación", "Perro y gato", 20, 15000, true, 12000,
                    "Incluye registro en el carnet de vacunas.",
                    "/Imagenes/Vacunacion.jpg");
            crearServicio("PRE-002", prevencion, "Desparasitación", "Todas", 15, 9000, true, 7000,
                    "Interna y externa, según el peso de la mascota.",
                    "/Imagenes/Desparacitacion.jpg");
            crearServicio("CIR-001", cirugia, "Cirugía menor", "Perro y gato", 90, 60000, false, null,
                    "Procedimientos quirúrgicos en pabellón equipado.",
                    "/Imagenes/Cirujia.jpg");
            crearServicio("CON-002", consulta, "Control de peso", "Perro y gato", 30, 12000, false, null,
                    "Evaluación nutricional y plan de alimentación.",
                    "/Imagenes/Pesaje.jpg");
        }
        if (mascotas.count() == 0) {
            usuarios.findByCorreo("juan@correo.cl").ifPresent(juan -> {
                crearMascota(juan, "Cachulo", "perro", "Mestizo", "macho", LocalDate.of(2021, 3, 14));
                crearMascota(juan, "Michi", "gato", "Siamés", "hembra", LocalDate.of(2022, 8, 2));
            });
        }
    }

    private void crearUsuario(String nombre, String correo, String contrasena, String rol) {
        Usuario usuario = new Usuario();
        usuario.setNombre(nombre);
        usuario.setCorreo(correo);
        usuario.setContrasena(passwordEncoder.encode(contrasena));
        usuario.setRol(rol);
        usuario.setActivo(true);
        usuarios.save(usuario);
    }

    private void crearCategoria(String nombre, String descripcion) {
        Categoria categoria = new Categoria();
        categoria.setNombre(nombre);
        categoria.setDescripcion(descripcion);
        categorias.save(categoria);
    }

    private Categoria categoria(String nombre) {
        return categorias.findByNombreIgnoreCase(nombre).orElseThrow();
    }

    private void crearServicio(String codigo, Categoria categoria, String nombre, String especie,
                               int duracion, int precio, boolean oferta, Integer precioOferta,
                               String observaciones, String imagen) {
        Servicio servicio = new Servicio();
        servicio.setCodigo(codigo);
        servicio.setCategoria(categoria);
        servicio.setNombre(nombre);
        servicio.setEspecie(especie);
        servicio.setDuracion(duracion);
        servicio.setPrecio(precio);
        servicio.setOferta(oferta);
        servicio.setPrecioOferta(precioOferta);
        servicio.setObservaciones(observaciones);
        servicio.setImagen(imagen);
        servicios.save(servicio);
    }

    private void crearMascota(Usuario dueno, String nombre, String especie, String raza, String sexo,
                              LocalDate nacimiento) {
        Mascota mascota = new Mascota();
        mascota.setDueno(dueno);
        mascota.setNombre(nombre);
        mascota.setEspecie(especie);
        mascota.setRaza(raza);
        mascota.setSexo(sexo);
        mascota.setFechaNacimiento(nacimiento);
        mascota.setCreadaEn(LocalDateTime.now());
        mascotas.save(mascota);
    }
}
