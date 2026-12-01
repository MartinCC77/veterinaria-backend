package cl.duoc.veterinaria.security;

import cl.duoc.veterinaria.model.Usuario;
import cl.duoc.veterinaria.repository.UsuarioRepository;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.util.List;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

// Se ejecuta en cada petición: lee el encabezado "Authorization: Bearer <token>"
@Component
public class JwtAuthFilter extends OncePerRequestFilter {

    private final JwtService jwtService;
    private final UsuarioRepository usuarios;

    public JwtAuthFilter(JwtService jwtService, UsuarioRepository usuarios) {
        this.jwtService = jwtService;
        this.usuarios = usuarios;
    }

    @Override
    protected void doFilterInternal(HttpServletRequest request,
                                    HttpServletResponse response,
                                    FilterChain chain) throws ServletException, IOException {
        String encabezado = request.getHeader("Authorization");

        if (encabezado != null && encabezado.startsWith("Bearer ")) {
            try {
                UsuarioAutenticado delToken = jwtService.validar(encabezado.substring(7));
                Usuario usuario = usuarios.findById(delToken.id()).orElse(null);

                // Se confía en la base de datos y no solo en el token: si la cuenta se desactivó,
                // se eliminó o cambió de rol, el efecto es inmediato
                if (usuario != null && Boolean.TRUE.equals(usuario.getActivo())) {
                    UsuarioAutenticado actual = new UsuarioAutenticado(
                            usuario.getId(), usuario.getCorreo(), usuario.getRol());
                    var autenticacion = new UsernamePasswordAuthenticationToken(
                            actual, null,
                            List.of(new SimpleGrantedAuthority("ROLE_" + actual.rol().toUpperCase())));
                    SecurityContextHolder.getContext().setAuthentication(autenticacion);
                } else {
                    SecurityContextHolder.clearContext();
                }
            } catch (Exception e) {
                // Token alterado o vencido: se queda sin autenticar y Spring responde 401
                SecurityContextHolder.clearContext();
            }
        }
        chain.doFilter(request, response);
    }
}
