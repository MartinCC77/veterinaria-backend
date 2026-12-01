package cl.duoc.veterinaria.service;

import cl.duoc.veterinaria.dto.LoginRequest;
import cl.duoc.veterinaria.dto.LoginResponse;
import cl.duoc.veterinaria.dto.UsuarioResponse;
import cl.duoc.veterinaria.exception.ApiException;
import cl.duoc.veterinaria.model.Usuario;
import cl.duoc.veterinaria.repository.UsuarioRepository;
import cl.duoc.veterinaria.security.JwtService;
import cl.duoc.veterinaria.security.UsuarioAutenticado;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;

@Service
public class AuthService {

    private final UsuarioRepository repository;
    private final PasswordEncoder passwordEncoder;
    private final JwtService jwtService;

    public AuthService(UsuarioRepository repository, PasswordEncoder passwordEncoder, JwtService jwtService) {
        this.repository = repository;
        this.passwordEncoder = passwordEncoder;
        this.jwtService = jwtService;
    }

    // Valida correo y contraseña. Si algo falla, el mensaje es siempre el mismo
    public LoginResponse iniciarSesion(LoginRequest datos) {
        String correo = datos.correo().trim().toLowerCase();

        Usuario usuario = repository.findByCorreo(correo)
                .orElseThrow(this::credencialesInvalidas);

        // BCrypt compara la clave escrita con la versión cifrada guardada
        if (!passwordEncoder.matches(datos.contrasena(), usuario.getContrasena())) {
            throw credencialesInvalidas();
        }

        // Una cuenta desactivada por el administrador no puede entrar
        if (!Boolean.TRUE.equals(usuario.getActivo())) {
            throw new ApiException(HttpStatus.FORBIDDEN, "La cuenta está desactivada. Comunícate con la clínica.");
        }
        return respuesta(usuario);
    }

    // Entrega un token nuevo a quien ya tiene uno vigente, para que la sesión no se corte
    // mientras la persona sigue usando el sistema
    public LoginResponse renovar(UsuarioAutenticado actor) {
        Usuario usuario = repository.findById(actor.id())
                .filter(u -> Boolean.TRUE.equals(u.getActivo()))
                .orElseThrow(() -> new ApiException(HttpStatus.UNAUTHORIZED, "Sesión inválida o vencida"));
        return respuesta(usuario);
    }

    private LoginResponse respuesta(Usuario usuario) {
        String token = jwtService.generarToken(usuario.getId(), usuario.getCorreo(), usuario.getRol());
        return new LoginResponse(token, "Bearer", UsuarioResponse.desde(usuario));
    }

    private ApiException credencialesInvalidas() {
        return new ApiException(HttpStatus.UNAUTHORIZED, "Correo o contraseña incorrectos");
    }
}
