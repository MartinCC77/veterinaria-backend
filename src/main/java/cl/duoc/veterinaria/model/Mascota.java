package cl.duoc.veterinaria.model;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;
import java.time.LocalDate;
import java.time.LocalDateTime;

// Cada fila de la tabla "mascotas" es un paciente de la clínica, ligado a su dueño
@Entity
@Table(name = "mascotas")
public class Mascota {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    // Un dueño tiene muchas mascotas
    @ManyToOne(optional = false)
    @JoinColumn(name = "dueno_id")
    private Usuario dueno;

    @Column(nullable = false, length = 100)
    private String nombre;

    // perro, gato, conejo o ave
    @Column(nullable = false, length = 20)
    private String especie;

    @Column(length = 60)
    private String raza;

    // macho o hembra
    @Column(length = 10)
    private String sexo;

    private LocalDate fechaNacimiento;

    @Column(length = 300)
    private String observaciones;

    // Sirve para contar los pacientes nuevos de un período
    @Column(nullable = false)
    private LocalDateTime creadaEn;

    public Mascota() {
    }

    public Long getId() { return id; }
    public void setId(Long id) { this.id = id; }

    public Usuario getDueno() { return dueno; }
    public void setDueno(Usuario dueno) { this.dueno = dueno; }

    public String getNombre() { return nombre; }
    public void setNombre(String nombre) { this.nombre = nombre; }

    public String getEspecie() { return especie; }
    public void setEspecie(String especie) { this.especie = especie; }

    public String getRaza() { return raza; }
    public void setRaza(String raza) { this.raza = raza; }

    public String getSexo() { return sexo; }
    public void setSexo(String sexo) { this.sexo = sexo; }

    public LocalDate getFechaNacimiento() { return fechaNacimiento; }
    public void setFechaNacimiento(LocalDate fechaNacimiento) { this.fechaNacimiento = fechaNacimiento; }

    public String getObservaciones() { return observaciones; }
    public void setObservaciones(String observaciones) { this.observaciones = observaciones; }

    public LocalDateTime getCreadaEn() { return creadaEn; }
    public void setCreadaEn(LocalDateTime creadaEn) { this.creadaEn = creadaEn; }
}
