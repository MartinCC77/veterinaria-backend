#!/usr/bin/env bash
# PASO 7 (frontend) - módulo clínico: pacientes, ficha clínica, atención con vacunas,
# historial para el dueño, avisos de vencimiento y menú del veterinario.
# Requiere haber aplicado ANTES paso5f.sh y paso6f.sh. Ejecutar desde ~/VeterinariaEv1:
#   bash paso7f.sh && rm paso7f.sh
set -e
REPO="${REPO:-$HOME/VeterinariaEv1}"
cd "$REPO"
if [ ! -f src/context/MascotasContext.jsx ] || [ ! -f src/pages/Perfil.jsx ]; then
  echo "Faltan los pasos anteriores: aplica primero paso5f.sh y paso6f.sh."; exit 1
fi

# Comprobación de seguridad: los archivos que se reemplazan deben estar tal como los dejaron paso5f y paso6f
python3 - <<'FIN_CHECK'
import hashlib, sys
esperados = {
    'src/App.jsx': '88f819459b9d94404887bac58d884224ee270bed3aa32f397cca54f8ebe9e88e',
    'src/components/organisms/FormularioMascota.jsx': 'd08671ce5570601eca4d0e012fb0ed4a5b40f4e547264203456ec1837aa05ec5',
    'src/components/organisms/FormularioMascota.test.jsx': '5b44257a118816911926c36249d6932426d9408bbb0dd2632babc73aaeabe21e',
    'src/components/templates/PlantillaAdmin.jsx': '96a1b70db1f0aded5945f8abc25fb1dbe759b3237dda01b2b1f783729ad47278',
    'src/pages/MisMascotas.jsx': 'df66f9b04198223e1d0e0989716c29054be80d3f6175a37d8225f7895982981c',
    'src/utils/permisos.js': '55f88f64c74dc64556c34367dd1d6f09365283742bd85af9cb11a2fc15f45d25',
    'src/utils/permisos.test.js': 'afbf2718ed4371f97b70ed37dcb20d2b1be723c21826e3b6a20e821207f01c72',
}
malos = []
for ruta, h in esperados.items():
    try:
        actual = hashlib.sha256(open(ruta, 'rb').read()).hexdigest()
    except FileNotFoundError:
        actual = None
    if actual != h:
        malos.append(ruta)
if malos:
    print('Estos archivos no están como se esperaba (¿cambiaste algo a mano?):')
    for m in malos:
        print('  -', m)
    print('No se aplicó nada. Pásame esos archivos y lo ajusto.')
    sys.exit(1)
print('Comprobación OK')
FIN_CHECK

echo "Creando archivos nuevos..."
mkdir -p "$(dirname 'src/components/organisms/BannerAvisosVacunas.jsx')"
cat > 'src/components/organisms/BannerAvisosVacunas.jsx' <<'FIN_COMPONENTS_ORGANISMS_BANNERAVISOSVACUNAS_JSX'
import { describirVencimiento, colorAviso } from '../../utils/vacunas'

// Aviso para el dueño: sus vacunas por vencer o vencidas. Sin avisos no muestra nada.
export default function BannerAvisosVacunas({ avisos }) {
  if (avisos.length === 0) {
    return null
  }

  return (
    <section className="mb-4" aria-label="Avisos de vacunas">
      <h2 className="h5">Avisos de vacunas</h2>
      {avisos.map((a) => (
        <div key={a.vacunaId} className={`alert alert-${colorAviso(a.estado)} py-2 mb-2`} role="alert">
          <strong>{a.mascota}:</strong> la vacuna {a.vacuna} {describirVencimiento(a.diasRestantes)} ({a.fechaVencimiento}).
        </div>
      ))}
    </section>
  )
}
FIN_COMPONENTS_ORGANISMS_BANNERAVISOSVACUNAS_JSX
mkdir -p "$(dirname 'src/components/organisms/BannerAvisosVacunas.test.jsx')"
cat > 'src/components/organisms/BannerAvisosVacunas.test.jsx' <<'FIN_COMPONENTS_ORGANISMS_BANNERAVISOSVACUNAS_TEST_JSX'
import { describe, it, expect } from 'vitest'
import { render, screen } from '@testing-library/react'
import BannerAvisosVacunas from './BannerAvisosVacunas'

const avisos = [
  { vacunaId: 1, mascota: 'Cachulo', vacuna: 'Antirrábica', fechaVencimiento: '2027-01-01', diasRestantes: 20, estado: 'por vencer' },
  { vacunaId: 2, mascota: 'Michi', vacuna: 'Triple felina', fechaVencimiento: '2026-11-01', diasRestantes: -5, estado: 'vencida' },
]

describe('BannerAvisosVacunas', () => {
  it('no muestra nada si no hay avisos', () => {
    const { container } = render(<BannerAvisosVacunas avisos={[]} />)
    expect(container).toBeEmptyDOMElement()
  })

  it('muestra cada aviso con su mascota y los días restantes', () => {
    render(<BannerAvisosVacunas avisos={avisos} />)

    expect(screen.getByText(/Cachulo:/)).toBeInTheDocument()
    expect(screen.getByText(/vence en 20 días/)).toBeInTheDocument()
    expect(screen.getByText(/venció hace 5 días/)).toBeInTheDocument()
  })

  it('usa rojo para la vencida y amarillo para la que está por vencer', () => {
    render(<BannerAvisosVacunas avisos={avisos} />)

    const alertas = screen.getAllByRole('alert')
    expect(alertas[0]).toHaveClass('alert-warning')
    expect(alertas[1]).toHaveClass('alert-danger')
  })
})
FIN_COMPONENTS_ORGANISMS_BANNERAVISOSVACUNAS_TEST_JSX
mkdir -p "$(dirname 'src/components/organisms/FormularioAtencion.jsx')"
cat > 'src/components/organisms/FormularioAtencion.jsx' <<'FIN_COMPONENTS_ORGANISMS_FORMULARIOATENCION_JSX'
import { useState } from 'react'
import CampoFormulario from '../molecules/CampoFormulario'
import Boton from '../atoms/Boton'
import { validarObligatorio } from '../../utils/validaciones'
import { fechaHoy } from '../../utils/filtros'

const VACUNA_VACIA = { nombre: '', fechaAplicacion: '', fechaVencimiento: '' }

// Registro de una atención clínica de una mascota. "citas" son las citas de esa mascota que se
// pueden asociar (opcional). Pensado para usarse también en una tablet: columnas que se apilan.
export default function FormularioAtencion({ mascota, citas = [], onEnviar, onCancelar, errorGeneral = '', hoy = fechaHoy() }) {
  const [valores, setValores] = useState({
    citaId: '',
    motivo: '',
    diagnostico: '',
    tratamiento: '',
    medicamentos: '',
    proximoControl: '',
    pesoKg: '',
    observaciones: '',
  })
  const [vacunas, setVacunas] = useState([])
  const [errores, setErrores] = useState({})

  const cambiar = (campo) => (nuevoValor) => setValores({ ...valores, [campo]: nuevoValor })

  function cambiarVacuna(indice, campo, nuevoValor) {
    setVacunas(vacunas.map((v, i) => (i === indice ? { ...v, [campo]: nuevoValor } : v)))
  }

  function validarPeso(valor) {
    if (valor === '') {
      return ''
    }
    const numero = Number(String(valor).replace(',', '.'))
    return Number.isNaN(numero) || numero <= 0 || numero > 200 ? 'El peso debe estar entre 0 y 200 kg.' : ''
  }

  function manejarEnvio(evento) {
    evento.preventDefault()
    const erroresVacunas = vacunas.map((v) => {
      if (v.nombre.trim() === '') {
        return v.fechaAplicacion !== '' || v.fechaVencimiento !== '' ? 'Indica el nombre de la vacuna.' : ''
      }
      if (v.fechaVencimiento !== '' && v.fechaAplicacion !== '' && v.fechaVencimiento < v.fechaAplicacion) {
        return 'El vencimiento no puede ser anterior a la aplicación.'
      }
      return ''
    })
    const nuevosErrores = {
      motivo: validarObligatorio(valores.motivo, 'El motivo'),
      diagnostico: validarObligatorio(valores.diagnostico, 'El diagnóstico'),
      proximoControl: valores.proximoControl !== '' && valores.proximoControl < hoy ? 'El próximo control no puede ser anterior a hoy.' : '',
      pesoKg: validarPeso(valores.pesoKg),
      vacunas: erroresVacunas,
    }
    setErrores(nuevosErrores)

    const hayError =
      nuevosErrores.motivo !== '' ||
      nuevosErrores.diagnostico !== '' ||
      nuevosErrores.proximoControl !== '' ||
      nuevosErrores.pesoKg !== '' ||
      erroresVacunas.some((m) => m !== '')
    if (hayError) {
      return
    }

    onEnviar({ ...valores, mascotaId: mascota.id, vacunas })
  }

  const opcionesCitas = citas.map((c) => ({ valor: String(c.id), etiqueta: `${c.codigo} · ${c.fecha} ${c.hora} · ${c.servicioNombre}` }))

  return (
    <form onSubmit={manejarEnvio} noValidate className="card card-body shadow-sm mb-4">
      <h2 className="h5">Registrar atención de {mascota.nombre}</h2>
      {errorGeneral !== '' && (
        <div className="alert alert-danger" role="alert">
          {errorGeneral}
        </div>
      )}
      <div className="row">
        <div className="col-md-6">
          <CampoFormulario id="at-motivo" etiqueta="Motivo de la consulta" valor={valores.motivo} onCambio={cambiar('motivo')} error={errores.motivo} />
        </div>
        <div className="col-md-6">
          <CampoFormulario id="at-cita" etiqueta="Cita asociada (opcional)" tipo="select" valor={valores.citaId} onCambio={cambiar('citaId')} opciones={opcionesCitas} />
        </div>
      </div>
      <CampoFormulario id="at-diagnostico" etiqueta="Diagnóstico" tipo="textarea" valor={valores.diagnostico} onCambio={cambiar('diagnostico')} error={errores.diagnostico} />
      <div className="row">
        <div className="col-md-6">
          <CampoFormulario id="at-tratamiento" etiqueta="Tratamiento (opcional)" tipo="textarea" valor={valores.tratamiento} onCambio={cambiar('tratamiento')} />
        </div>
        <div className="col-md-6">
          <CampoFormulario id="at-medicamentos" etiqueta="Medicamentos (opcional)" tipo="textarea" valor={valores.medicamentos} onCambio={cambiar('medicamentos')} />
        </div>
      </div>
      <div className="row">
        <div className="col-md-6">
          <CampoFormulario id="at-peso" etiqueta="Peso en kg (opcional)" valor={valores.pesoKg} onCambio={cambiar('pesoKg')} error={errores.pesoKg} placeholder="Ej: 12,5" />
        </div>
        <div className="col-md-6">
          <CampoFormulario id="at-control" etiqueta="Próximo control (opcional)" tipo="date" valor={valores.proximoControl} onCambio={cambiar('proximoControl')} error={errores.proximoControl} minimo={hoy} />
        </div>
      </div>
      <CampoFormulario id="at-observaciones" etiqueta="Observaciones (opcional)" tipo="textarea" valor={valores.observaciones} onCambio={cambiar('observaciones')} />

      <h3 className="h6 mt-2">Vacunas aplicadas</h3>
      {vacunas.length === 0 && <p className="text-muted">No se registrarán vacunas en esta atención.</p>}
      {vacunas.map((v, i) => (
        <div key={i} className="border rounded p-3 mb-3">
          <div className="row">
            <div className="col-md-4">
              <CampoFormulario id={`vac-nombre-${i}`} etiqueta={`Vacuna ${i + 1}`} valor={v.nombre} onCambio={(x) => cambiarVacuna(i, 'nombre', x)} error={errores.vacunas?.[i] ?? ''} placeholder="Ej: Antirrábica" />
            </div>
            <div className="col-md-4">
              <CampoFormulario id={`vac-aplicacion-${i}`} etiqueta="Fecha de aplicación (vacío = hoy)" tipo="date" valor={v.fechaAplicacion} onCambio={(x) => cambiarVacuna(i, 'fechaAplicacion', x)} />
            </div>
            <div className="col-md-4">
              <CampoFormulario id={`vac-vencimiento-${i}`} etiqueta="Vencimiento (opcional)" tipo="date" valor={v.fechaVencimiento} onCambio={(x) => cambiarVacuna(i, 'fechaVencimiento', x)} />
            </div>
          </div>
          <Boton variante="outline-danger" onClick={() => setVacunas(vacunas.filter((_, j) => j !== i))}>
            Quitar vacuna {i + 1}
          </Boton>
        </div>
      ))}
      <div className="mb-3">
        <Boton variante="outline-primary" onClick={() => setVacunas([...vacunas, { ...VACUNA_VACIA }])}>
          Agregar vacuna
        </Boton>
      </div>

      <div className="d-flex gap-2">
        <Boton tipo="submit">Guardar atención</Boton>
        {onCancelar && (
          <Boton variante="secondary" onClick={onCancelar}>
            Cancelar
          </Boton>
        )}
      </div>
    </form>
  )
}
FIN_COMPONENTS_ORGANISMS_FORMULARIOATENCION_JSX
mkdir -p "$(dirname 'src/components/organisms/FormularioAtencion.test.jsx')"
cat > 'src/components/organisms/FormularioAtencion.test.jsx' <<'FIN_COMPONENTS_ORGANISMS_FORMULARIOATENCION_TEST_JSX'
import { describe, it, expect, vi } from 'vitest'
import { render, screen } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import FormularioAtencion from './FormularioAtencion'

const mascota = { id: 5, nombre: 'Cachulo' }
const citas = [{ id: 9, codigo: 'VSM-000009', fecha: '2026-12-10', hora: '10:00', servicioNombre: 'Consulta general' }]

async function llenarBasico() {
  await userEvent.type(screen.getByLabelText('Motivo de la consulta'), 'Control')
  await userEvent.type(screen.getByLabelText('Diagnóstico'), 'Sano')
}

describe('FormularioAtencion', () => {
  it('exige motivo y diagnóstico', async () => {
    const onEnviar = vi.fn()
    render(<FormularioAtencion mascota={mascota} onEnviar={onEnviar} hoy="2026-12-06" />)

    await userEvent.click(screen.getByRole('button', { name: 'Guardar atención' }))

    expect(screen.getByText('El motivo es obligatorio.')).toBeInTheDocument()
    expect(screen.getByText('El diagnóstico es obligatorio.')).toBeInTheDocument()
    expect(onEnviar).not.toHaveBeenCalled()
  })

  it('rechaza un próximo control anterior a hoy y un peso inválido', async () => {
    const onEnviar = vi.fn()
    render(<FormularioAtencion mascota={mascota} onEnviar={onEnviar} hoy="2026-12-06" />)
    await llenarBasico()

    await userEvent.type(screen.getByLabelText('Próximo control (opcional)'), '2026-01-01')
    await userEvent.type(screen.getByLabelText('Peso en kg (opcional)'), 'abc')
    await userEvent.click(screen.getByRole('button', { name: 'Guardar atención' }))

    expect(screen.getByText('El próximo control no puede ser anterior a hoy.')).toBeInTheDocument()
    expect(screen.getByText('El peso debe estar entre 0 y 200 kg.')).toBeInTheDocument()
    expect(onEnviar).not.toHaveBeenCalled()
  })

  it('envía la atención con el id de la mascota', async () => {
    const onEnviar = vi.fn()
    render(<FormularioAtencion mascota={mascota} onEnviar={onEnviar} hoy="2026-12-06" />)
    await llenarBasico()

    await userEvent.click(screen.getByRole('button', { name: 'Guardar atención' }))

    expect(onEnviar).toHaveBeenCalledTimes(1)
    expect(onEnviar.mock.calls[0][0]).toMatchObject({ mascotaId: 5, motivo: 'Control', diagnostico: 'Sano', vacunas: [] })
  })

  it('permite elegir una cita asociada', async () => {
    const onEnviar = vi.fn()
    render(<FormularioAtencion mascota={mascota} citas={citas} onEnviar={onEnviar} hoy="2026-12-06" />)
    await llenarBasico()

    await userEvent.selectOptions(screen.getByLabelText('Cita asociada (opcional)'), '9')
    await userEvent.click(screen.getByRole('button', { name: 'Guardar atención' }))

    expect(onEnviar.mock.calls[0][0].citaId).toBe('9')
  })

  it('agrega y quita filas de vacuna', async () => {
    render(<FormularioAtencion mascota={mascota} onEnviar={() => {}} hoy="2026-12-06" />)

    await userEvent.click(screen.getByRole('button', { name: 'Agregar vacuna' }))
    expect(screen.getByLabelText('Vacuna 1')).toBeInTheDocument()

    await userEvent.click(screen.getByRole('button', { name: 'Quitar vacuna 1' }))
    expect(screen.queryByLabelText('Vacuna 1')).not.toBeInTheDocument()
  })

  it('valida que el vencimiento de la vacuna no sea anterior a la aplicación', async () => {
    const onEnviar = vi.fn()
    render(<FormularioAtencion mascota={mascota} onEnviar={onEnviar} hoy="2026-12-06" />)
    await llenarBasico()

    await userEvent.click(screen.getByRole('button', { name: 'Agregar vacuna' }))
    await userEvent.type(screen.getByLabelText('Vacuna 1'), 'Antirrábica')
    await userEvent.type(screen.getByLabelText('Fecha de aplicación (vacío = hoy)'), '2026-12-01')
    await userEvent.type(screen.getByLabelText('Vencimiento (opcional)'), '2026-11-01')
    await userEvent.click(screen.getByRole('button', { name: 'Guardar atención' }))

    expect(screen.getByText('El vencimiento no puede ser anterior a la aplicación.')).toBeInTheDocument()
    expect(onEnviar).not.toHaveBeenCalled()
  })

  it('muestra el error general que llega de la API', () => {
    render(<FormularioAtencion mascota={mascota} onEnviar={() => {}} errorGeneral="Esa cita ya tiene una atención" />)
    expect(screen.getByText('Esa cita ya tiene una atención')).toBeInTheDocument()
  })
})
FIN_COMPONENTS_ORGANISMS_FORMULARIOATENCION_TEST_JSX
mkdir -p "$(dirname 'src/components/organisms/HistorialClinico.jsx')"
cat > 'src/components/organisms/HistorialClinico.jsx' <<'FIN_COMPONENTS_ORGANISMS_HISTORIALCLINICO_JSX'
import { soloFecha } from '../../utils/vacunas'
import { fechaHoy } from '../../utils/filtros'

// Historial clínico de una mascota: atenciones (de la más reciente a la más antigua) y vacunas
export default function HistorialClinico({ historial, hoy = fechaHoy() }) {
  const { atenciones, vacunas } = historial

  return (
    <div>
      <section className="mb-4">
        <h2 className="h5">Atenciones</h2>
        {atenciones.length === 0 ? (
          <p className="text-muted">Aún no hay atenciones registradas.</p>
        ) : (
          atenciones.map((a) => (
            <article key={a.id} className="card card-body shadow-sm mb-3">
              <div className="d-flex flex-wrap justify-content-between">
                <h3 className="h6 mb-1">{a.motivo}</h3>
                <small className="text-muted">
                  {soloFecha(a.fecha)} · {a.veterinario}
                  {a.citaCodigo ? ` · cita ${a.citaCodigo}` : ''}
                </small>
              </div>
              <p className="mb-1">
                <strong>Diagnóstico:</strong> {a.diagnostico}
              </p>
              {a.tratamiento && (
                <p className="mb-1">
                  <strong>Tratamiento:</strong> {a.tratamiento}
                </p>
              )}
              {a.medicamentos && (
                <p className="mb-1">
                  <strong>Medicamentos:</strong> {a.medicamentos}
                </p>
              )}
              {a.pesoKg !== null && a.pesoKg !== undefined && (
                <p className="mb-1">
                  <strong>Peso:</strong> {a.pesoKg} kg
                </p>
              )}
              {a.proximoControl && (
                <p className="mb-1">
                  <strong>Próximo control:</strong> {a.proximoControl}
                </p>
              )}
              {a.observaciones && (
                <p className="mb-0 text-muted">
                  <strong>Observaciones:</strong> {a.observaciones}
                </p>
              )}
            </article>
          ))
        )}
      </section>

      <section>
        <h2 className="h5">Vacunas</h2>
        {vacunas.length === 0 ? (
          <p className="text-muted">Aún no hay vacunas registradas.</p>
        ) : (
          <div className="table-responsive">
            <table className="table table-striped align-middle bg-white">
              <thead>
                <tr>
                  <th>Vacuna</th>
                  <th>Aplicación</th>
                  <th>Vencimiento</th>
                  <th>Estado</th>
                </tr>
              </thead>
              <tbody>
                {vacunas.map((v) => (
                  <tr key={v.id}>
                    <td>{v.nombre}</td>
                    <td>{v.fechaAplicacion}</td>
                    <td>{v.fechaVencimiento ?? '-'}</td>
                    <td>
                      {v.fechaVencimiento === null || v.fechaVencimiento === undefined ? (
                        <span className="badge text-bg-secondary">Sin vencimiento</span>
                      ) : v.fechaVencimiento < hoy ? (
                        <span className="badge text-bg-danger">Vencida</span>
                      ) : (
                        <span className="badge text-bg-success">Vigente</span>
                      )}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </section>
    </div>
  )
}
FIN_COMPONENTS_ORGANISMS_HISTORIALCLINICO_JSX
mkdir -p "$(dirname 'src/components/organisms/HistorialClinico.test.jsx')"
cat > 'src/components/organisms/HistorialClinico.test.jsx' <<'FIN_COMPONENTS_ORGANISMS_HISTORIALCLINICO_TEST_JSX'
import { describe, it, expect } from 'vitest'
import { render, screen } from '@testing-library/react'
import HistorialClinico from './HistorialClinico'

const historial = {
  mascota: { id: 1, nombre: 'Cachulo' },
  atenciones: [
    {
      id: 10,
      motivo: 'Control anual',
      diagnostico: 'Sano',
      tratamiento: 'Reposo',
      medicamentos: null,
      pesoKg: 12.5,
      proximoControl: '2027-06-01',
      observaciones: null,
      veterinario: 'Dra. Rojas',
      citaCodigo: 'VSM-000001',
      fecha: '2026-12-01T10:00:00',
      vacunas: [],
    },
  ],
  vacunas: [
    { id: 1, nombre: 'Antirrábica', fechaAplicacion: '2026-06-01', fechaVencimiento: '2027-06-01' },
    { id: 2, nombre: 'Triple', fechaAplicacion: '2025-01-01', fechaVencimiento: '2026-01-01' },
    { id: 3, nombre: 'Desparasitante', fechaAplicacion: '2026-11-01', fechaVencimiento: null },
  ],
}

describe('HistorialClinico', () => {
  it('muestra las atenciones con diagnóstico, peso, control y veterinario', () => {
    render(<HistorialClinico historial={historial} hoy="2026-12-06" />)

    expect(screen.getByText('Control anual')).toBeInTheDocument()
    expect(screen.getByText('Sano')).toBeInTheDocument()
    expect(screen.getByText(/12.5 kg/)).toBeInTheDocument()
    expect(screen.getByText('2027-06-01', { selector: 'p' })).toBeInTheDocument()
    expect(screen.getByText(/Dra. Rojas/)).toBeInTheDocument()
    expect(screen.getByText(/cita VSM-000001/)).toBeInTheDocument()
  })

  it('no muestra los datos opcionales que faltan', () => {
    render(<HistorialClinico historial={historial} hoy="2026-12-06" />)
    expect(screen.queryByText(/Medicamentos/)).not.toBeInTheDocument()
    expect(screen.queryByText(/Observaciones/)).not.toBeInTheDocument()
  })

  it('marca cada vacuna como vigente, vencida o sin vencimiento', () => {
    render(<HistorialClinico historial={historial} hoy="2026-12-06" />)

    expect(screen.getByText('Vigente')).toBeInTheDocument()
    expect(screen.getByText('Vencida')).toBeInTheDocument()
    expect(screen.getByText('Sin vencimiento')).toBeInTheDocument()
  })

  it('avisa cuando no hay atenciones ni vacunas', () => {
    render(<HistorialClinico historial={{ mascota: { id: 1 }, atenciones: [], vacunas: [] }} />)

    expect(screen.getByText(/aún no hay atenciones/i)).toBeInTheDocument()
    expect(screen.getByText(/aún no hay vacunas/i)).toBeInTheDocument()
  })
})
FIN_COMPONENTS_ORGANISMS_HISTORIALCLINICO_TEST_JSX
mkdir -p "$(dirname 'src/components/organisms/TablaAvisosVacunas.jsx')"
cat > 'src/components/organisms/TablaAvisosVacunas.jsx' <<'FIN_COMPONENTS_ORGANISMS_TABLAAVISOSVACUNAS_JSX'
import { describirVencimiento, colorAviso } from '../../utils/vacunas'

// Vista del personal: vacunas por vencer o vencidas de todos los pacientes, con el contacto del dueño
export default function TablaAvisosVacunas({ avisos }) {
  if (avisos.length === 0) {
    return <p className="text-muted">No hay vacunas por vencer en este período.</p>
  }

  return (
    <div className="table-responsive">
      <table className="table table-striped align-middle bg-white">
        <thead>
          <tr>
            <th>Paciente</th>
            <th>Dueño</th>
            <th>Correo</th>
            <th>Vacuna</th>
            <th>Vencimiento</th>
            <th>Estado</th>
          </tr>
        </thead>
        <tbody>
          {avisos.map((a) => (
            <tr key={a.vacunaId}>
              <td>{a.mascota}</td>
              <td>{a.dueno}</td>
              <td>{a.duenoCorreo}</td>
              <td>{a.vacuna}</td>
              <td>{a.fechaVencimiento}</td>
              <td>
                <span className={`badge text-bg-${colorAviso(a.estado)}`}>{describirVencimiento(a.diasRestantes)}</span>
              </td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  )
}
FIN_COMPONENTS_ORGANISMS_TABLAAVISOSVACUNAS_JSX
mkdir -p "$(dirname 'src/components/organisms/TablaAvisosVacunas.test.jsx')"
cat > 'src/components/organisms/TablaAvisosVacunas.test.jsx' <<'FIN_COMPONENTS_ORGANISMS_TABLAAVISOSVACUNAS_TEST_JSX'
import { describe, it, expect } from 'vitest'
import { render, screen } from '@testing-library/react'
import TablaAvisosVacunas from './TablaAvisosVacunas'

const avisos = [
  {
    vacunaId: 1,
    mascota: 'Cachulo',
    dueno: 'Juan Pérez',
    duenoCorreo: 'juan@correo.cl',
    vacuna: 'Antirrábica',
    fechaVencimiento: '2027-01-01',
    diasRestantes: 20,
    estado: 'por vencer',
  },
]

describe('TablaAvisosVacunas', () => {
  it('avisa cuando no hay vacunas por vencer', () => {
    render(<TablaAvisosVacunas avisos={[]} />)
    expect(screen.getByText(/no hay vacunas por vencer/i)).toBeInTheDocument()
  })

  it('muestra paciente, dueño con su correo y el vencimiento', () => {
    render(<TablaAvisosVacunas avisos={avisos} />)

    expect(screen.getByText('Cachulo')).toBeInTheDocument()
    expect(screen.getByText('Juan Pérez')).toBeInTheDocument()
    expect(screen.getByText('juan@correo.cl')).toBeInTheDocument()
    expect(screen.getByText('vence en 20 días')).toBeInTheDocument()
  })
})
FIN_COMPONENTS_ORGANISMS_TABLAAVISOSVACUNAS_TEST_JSX
mkdir -p "$(dirname 'src/components/organisms/TablaPacientes.jsx')"
cat > 'src/components/organisms/TablaPacientes.jsx' <<'FIN_COMPONENTS_ORGANISMS_TABLAPACIENTES_JSX'
import Boton from '../atoms/Boton'
import EtiquetaEspecie from '../atoms/EtiquetaEspecie'

// Pacientes de la clínica. "onFicha" abre la ficha clínica (solo clínicos); "onEditar" edita los datos
// de la ficha (solo quien gestiona fichas). Cada botón aparece únicamente si se entrega su función.
export default function TablaPacientes({ mascotas, onFicha, onEditar }) {
  if (mascotas.length === 0) {
    return <p className="text-muted">No hay pacientes que coincidan con la búsqueda.</p>
  }

  return (
    <div className="table-responsive">
      <table className="table table-striped align-middle bg-white">
        <thead>
          <tr>
            <th>Paciente</th>
            <th>Especie</th>
            <th>Raza</th>
            <th>Dueño</th>
            <th>Acciones</th>
          </tr>
        </thead>
        <tbody>
          {mascotas.map((m) => (
            <tr key={m.id}>
              <td>{m.nombre}</td>
              <td>
                <EtiquetaEspecie especie={m.especie} />
              </td>
              <td>{m.raza ?? '-'}</td>
              <td>{m.dueno}</td>
              <td>
                <span className="d-flex flex-wrap gap-2">
                  {onFicha && (
                    <Boton variante="outline-primary" onClick={() => onFicha(m)}>
                      Ficha clínica
                    </Boton>
                  )}
                  {onEditar && (
                    <Boton variante="outline-secondary" onClick={() => onEditar(m)}>
                      Editar datos
                    </Boton>
                  )}
                </span>
              </td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  )
}
FIN_COMPONENTS_ORGANISMS_TABLAPACIENTES_JSX
mkdir -p "$(dirname 'src/components/organisms/TablaPacientes.test.jsx')"
cat > 'src/components/organisms/TablaPacientes.test.jsx' <<'FIN_COMPONENTS_ORGANISMS_TABLAPACIENTES_TEST_JSX'
import { describe, it, expect, vi } from 'vitest'
import { render, screen } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import TablaPacientes from './TablaPacientes'

const mascotas = [
  { id: 1, nombre: 'Cachulo', especie: 'perro', raza: 'Mestizo', dueno: 'Juan Pérez' },
  { id: 2, nombre: 'Michi', especie: 'gato', raza: null, dueno: 'Ana Soto' },
]

describe('TablaPacientes', () => {
  it('avisa cuando no hay pacientes', () => {
    render(<TablaPacientes mascotas={[]} />)
    expect(screen.getByText(/no hay pacientes/i)).toBeInTheDocument()
  })

  it('muestra el paciente y su dueño', () => {
    render(<TablaPacientes mascotas={mascotas} />)
    expect(screen.getByText('Cachulo')).toBeInTheDocument()
    expect(screen.getByText('Ana Soto')).toBeInTheDocument()
  })

  it('sin funciones no muestra botones (la recepción no ve lo clínico)', () => {
    render(<TablaPacientes mascotas={mascotas} onEditar={() => {}} />)
    expect(screen.queryByRole('button', { name: 'Ficha clínica' })).not.toBeInTheDocument()
    expect(screen.getAllByRole('button', { name: 'Editar datos' })).toHaveLength(2)
  })

  it('avisa qué paciente se quiere abrir o editar', async () => {
    const onFicha = vi.fn()
    const onEditar = vi.fn()
    render(<TablaPacientes mascotas={mascotas} onFicha={onFicha} onEditar={onEditar} />)

    await userEvent.click(screen.getAllByRole('button', { name: 'Ficha clínica' })[1])
    await userEvent.click(screen.getAllByRole('button', { name: 'Editar datos' })[0])

    expect(onFicha).toHaveBeenCalledWith(mascotas[1])
    expect(onEditar).toHaveBeenCalledWith(mascotas[0])
  })
})
FIN_COMPONENTS_ORGANISMS_TABLAPACIENTES_TEST_JSX
mkdir -p "$(dirname 'src/context/ClinicoContext.jsx')"
cat > 'src/context/ClinicoContext.jsx' <<'FIN_CONTEXT_CLINICOCONTEXT_JSX'
import { createContext, useContext, useEffect, useState } from 'react'
import * as clinicoService from '../services/clinicoService'
import * as duenoService from '../services/duenoService'
import { atencionRequestDto } from '../dto/atencion.dto'
import { obtenerMensajeError } from '../utils/errores'
import { useAuth } from './AuthContext'

const ClinicoContext = createContext(null)

// Lo clínico: avisos de vacunas, historial de una mascota y registro de atenciones
export function ClinicoProvider({ children }) {
  const { usuario } = useAuth()
  const [avisos, setAvisos] = useState([])
  const [cargandoAvisos, setCargandoAvisos] = useState(usuario !== null)

  // El servidor decide cuáles devuelve: el dueño los de sus mascotas y el personal todos
  async function recargarAvisos(dias = 30) {
    if (usuario === null) {
      setAvisos([])
      setCargandoAvisos(false)
      return
    }
    setCargandoAvisos(true)
    try {
      setAvisos(await clinicoService.listarAvisos(dias))
    } catch {
      setAvisos([])
    } finally {
      setCargandoAvisos(false)
    }
  }

  // Se vuelve a cargar al iniciar o cerrar sesión (y al recargar la página)
  useEffect(() => {
    recargarAvisos()
  }, [usuario?.id])

  // Las tres operaciones devuelven { ok, datos } o { ok: false, error }
  async function ejecutar(operacion) {
    try {
      return { ok: true, datos: await operacion() }
    } catch (error) {
      return { ok: false, error: obtenerMensajeError(error) }
    }
  }

  function obtenerHistorial(mascotaId) {
    return ejecutar(() => clinicoService.obtenerHistorial(mascotaId))
  }

  async function registrarAtencion(datos) {
    const resultado = await ejecutar(() => clinicoService.registrarAtencion(atencionRequestDto(datos)))
    if (resultado.ok) {
      // Una vacuna nueva puede cambiar los avisos
      await recargarAvisos()
    }
    return resultado
  }

  function cargarDuenos() {
    return ejecutar(() => duenoService.listarDuenos())
  }

  return (
    <ClinicoContext.Provider
      value={{ avisos, cargandoAvisos, recargarAvisos, obtenerHistorial, registrarAtencion, cargarDuenos }}
    >
      {children}
    </ClinicoContext.Provider>
  )
}

export function useClinico() {
  const contexto = useContext(ClinicoContext)
  if (!contexto) {
    throw new Error('useClinico debe usarse dentro de un ClinicoProvider')
  }
  return contexto
}
FIN_CONTEXT_CLINICOCONTEXT_JSX
mkdir -p "$(dirname 'src/dto/atencion.dto.js')"
cat > 'src/dto/atencion.dto.js' <<'FIN_DTO_ATENCION_DTO_JS'
// Una vacuna aplicada. Las fechas vacías no viajan: la API entiende "hoy" y "sin aviso de vencimiento".
export function vacunaRequestDto(formulario) {
  const dto = { nombre: formulario.nombre.trim() }
  if (formulario.mascotaId) {
    dto.mascotaId = Number(formulario.mascotaId)
  }
  if (formulario.fechaAplicacion) {
    dto.fechaAplicacion = formulario.fechaAplicacion
  }
  if (formulario.fechaVencimiento) {
    dto.fechaVencimiento = formulario.fechaVencimiento
  }
  return dto
}

// Cuerpo de POST /atenciones. Se descartan las filas de vacuna sin nombre.
export function atencionRequestDto(formulario) {
  const dto = {
    mascotaId: Number(formulario.mascotaId),
    motivo: formulario.motivo.trim(),
    diagnostico: formulario.diagnostico.trim(),
    tratamiento: (formulario.tratamiento ?? '').trim(),
    medicamentos: (formulario.medicamentos ?? '').trim(),
    observaciones: (formulario.observaciones ?? '').trim(),
    vacunas: (formulario.vacunas ?? []).filter((v) => v.nombre.trim() !== '').map(vacunaRequestDto),
  }
  if (formulario.citaId) {
    dto.citaId = Number(formulario.citaId)
  }
  if (formulario.proximoControl) {
    dto.proximoControl = formulario.proximoControl
  }
  if (formulario.pesoKg !== '' && formulario.pesoKg !== null && formulario.pesoKg !== undefined) {
    dto.pesoKg = Number(String(formulario.pesoKg).replace(',', '.'))
  }
  return dto
}
FIN_DTO_ATENCION_DTO_JS
mkdir -p "$(dirname 'src/dto/atencion.dto.test.js')"
cat > 'src/dto/atencion.dto.test.js' <<'FIN_DTO_ATENCION_DTO_TEST_JS'
import { describe, it, expect } from 'vitest'
import { atencionRequestDto, vacunaRequestDto } from './atencion.dto'

const base = {
  mascotaId: '7',
  motivo: ' Control ',
  diagnostico: ' Sano ',
  tratamiento: '',
  medicamentos: '',
  observaciones: '',
  citaId: '',
  proximoControl: '',
  pesoKg: '',
  vacunas: [],
}

describe('atencionRequestDto', () => {
  it('convierte el id de la mascota a número y recorta los textos', () => {
    const dto = atencionRequestDto(base)
    expect(dto.mascotaId).toBe(7)
    expect(dto.motivo).toBe('Control')
    expect(dto.diagnostico).toBe('Sano')
  })

  it('no envía la cita, el control ni el peso cuando están vacíos', () => {
    const dto = atencionRequestDto(base)
    expect(dto).not.toHaveProperty('citaId')
    expect(dto).not.toHaveProperty('proximoControl')
    expect(dto).not.toHaveProperty('pesoKg')
  })

  it('envía cita, control y peso (acepta coma decimal) cuando vienen', () => {
    const dto = atencionRequestDto({ ...base, citaId: '12', proximoControl: '2027-01-10', pesoKg: '12,5' })
    expect(dto.citaId).toBe(12)
    expect(dto.proximoControl).toBe('2027-01-10')
    expect(dto.pesoKg).toBe(12.5)
  })

  it('descarta las filas de vacuna sin nombre', () => {
    const dto = atencionRequestDto({
      ...base,
      vacunas: [
        { nombre: 'Antirrábica', fechaAplicacion: '', fechaVencimiento: '2027-01-01' },
        { nombre: '  ', fechaAplicacion: '', fechaVencimiento: '' },
      ],
    })
    expect(dto.vacunas).toEqual([{ nombre: 'Antirrábica', fechaVencimiento: '2027-01-01' }])
  })
})

describe('vacunaRequestDto', () => {
  it('envía solo las fechas que vienen y el id de la mascota como número', () => {
    expect(vacunaRequestDto({ nombre: 'Triple', mascotaId: '3', fechaAplicacion: '2026-12-01', fechaVencimiento: '' })).toEqual({
      nombre: 'Triple',
      mascotaId: 3,
      fechaAplicacion: '2026-12-01',
    })
  })
})
FIN_DTO_ATENCION_DTO_TEST_JS
mkdir -p "$(dirname 'src/pages/AdminAvisos.jsx')"
cat > 'src/pages/AdminAvisos.jsx' <<'FIN_PAGES_ADMINAVISOS_JSX'
// Página: AdminAvisos (ruta "/admin/avisos"). Vacunas por vencer o vencidas de todos los pacientes.
import { useState } from 'react'
import PlantillaAdmin from '../components/templates/PlantillaAdmin'
import TablaAvisosVacunas from '../components/organisms/TablaAvisosVacunas'
import { useClinico } from '../context/ClinicoContext'
import { useTituloPagina } from '../hooks/useTituloPagina'

const PERIODOS = [7, 15, 30, 60, 90]

export default function AdminAvisos() {
  const { avisos, cargandoAvisos, recargarAvisos } = useClinico()
  const [dias, setDias] = useState(30)
  useTituloPagina('Avisos de vacunas')

  function cambiarPeriodo(evento) {
    const nuevo = Number(evento.target.value)
    setDias(nuevo)
    recargarAvisos(nuevo)
  }

  return (
    <PlantillaAdmin>
      <h1 className="h2 text-primary mb-3">Avisos de vacunas</h1>
      <div className="mb-3" style={{ maxWidth: '20rem' }}>
        <label htmlFor="periodo-avisos" className="form-label fw-semibold">
          Vencen en los próximos
        </label>
        <select id="periodo-avisos" className="form-select" value={dias} onChange={cambiarPeriodo}>
          {PERIODOS.map((p) => (
            <option key={p} value={p}>
              {p} días
            </option>
          ))}
        </select>
      </div>
      {cargandoAvisos ? <p role="status">Cargando avisos...</p> : <TablaAvisosVacunas avisos={avisos} />}
    </PlantillaAdmin>
  )
}
FIN_PAGES_ADMINAVISOS_JSX
mkdir -p "$(dirname 'src/pages/AdminPaciente.jsx')"
cat > 'src/pages/AdminPaciente.jsx' <<'FIN_PAGES_ADMINPACIENTE_JSX'
// Página: AdminPaciente (ruta "/admin/pacientes/:id"). Ficha de un paciente.
// Solo el veterinario y el administrador ven el historial clínico y registran atenciones.
import { useEffect, useState } from 'react'
import { useNavigate, useParams } from 'react-router-dom'
import PlantillaAdmin from '../components/templates/PlantillaAdmin'
import HistorialClinico from '../components/organisms/HistorialClinico'
import FormularioAtencion from '../components/organisms/FormularioAtencion'
import EtiquetaEspecie from '../components/atoms/EtiquetaEspecie'
import Boton from '../components/atoms/Boton'
import { useMascotas } from '../context/MascotasContext'
import { useCitas } from '../context/CitasContext'
import { useClinico } from '../context/ClinicoContext'
import { useAuth } from '../context/AuthContext'
import { useTituloPagina } from '../hooks/useTituloPagina'
import { esClinico } from '../utils/permisos'

export default function AdminPaciente() {
  const { id } = useParams()
  const navigate = useNavigate()
  const { usuario } = useAuth()
  const { mascotas, cargando } = useMascotas()
  const { citas } = useCitas()
  const { obtenerHistorial, registrarAtencion } = useClinico()
  const [historial, setHistorial] = useState(null)
  const [errorHistorial, setErrorHistorial] = useState('')
  const [registrando, setRegistrando] = useState(false)
  const [errorAtencion, setErrorAtencion] = useState('')
  const [exito, setExito] = useState('')
  useTituloPagina('Ficha del paciente')

  const mascota = mascotas.find((m) => String(m.id) === id)
  const clinico = esClinico(usuario)

  async function cargarHistorial() {
    const resultado = await obtenerHistorial(id)
    if (resultado.ok) {
      setHistorial(resultado.datos)
      setErrorHistorial('')
    } else {
      setErrorHistorial(resultado.error)
    }
  }

  useEffect(() => {
    if (clinico) {
      cargarHistorial()
    }
  }, [id, clinico])

  async function guardarAtencion(datos) {
    const resultado = await registrarAtencion(datos)
    if (!resultado.ok) {
      setErrorAtencion(resultado.error)
      return
    }
    setErrorAtencion('')
    setRegistrando(false)
    setExito('La atención quedó registrada en el historial.')
    await cargarHistorial()
  }

  if (cargando) {
    return (
      <PlantillaAdmin>
        <p role="status">Cargando paciente...</p>
      </PlantillaAdmin>
    )
  }

  if (!mascota) {
    return (
      <PlantillaAdmin>
        <div className="alert alert-warning" role="alert">
          No se encontró el paciente solicitado.
        </div>
        <Boton onClick={() => navigate('/admin/pacientes')}>Volver a pacientes</Boton>
      </PlantillaAdmin>
    )
  }

  // Citas de este paciente que todavía se pueden asociar a la atención
  const citasDelPaciente = citas.filter((c) => c.mascotaId === mascota.id && c.estado !== 'cancelada')

  return (
    <PlantillaAdmin>
      <div className="d-flex justify-content-between align-items-center mb-3">
        <h1 className="h2 text-primary mb-0">{mascota.nombre}</h1>
        <Boton variante="outline-secondary" onClick={() => navigate('/admin/pacientes')}>
          Volver a pacientes
        </Boton>
      </div>

      <div className="card card-body shadow-sm mb-4">
        <p className="mb-1">
          <EtiquetaEspecie especie={mascota.especie} /> {mascota.raza ?? ''} {mascota.sexo ? `· ${mascota.sexo}` : ''}
        </p>
        <p className="mb-1">
          <strong>Dueño:</strong> {mascota.dueno}
        </p>
        <p className="mb-0">
          <strong>Nacimiento:</strong> {mascota.fechaNacimiento ?? '-'}
        </p>
        {mascota.observaciones && (
          <p className="mb-0 mt-1 text-muted">
            <strong>Observaciones:</strong> {mascota.observaciones}
          </p>
        )}
      </div>

      {!clinico && (
        <div className="alert alert-info" role="status">
          La información clínica es solo para el veterinario y el administrador.
        </div>
      )}

      {clinico && (
        <>
          {exito !== '' && (
            <div className="alert alert-success" role="status">
              {exito}
            </div>
          )}
          {registrando ? (
            <FormularioAtencion
              mascota={mascota}
              citas={citasDelPaciente}
              onEnviar={guardarAtencion}
              onCancelar={() => {
                setRegistrando(false)
                setErrorAtencion('')
              }}
              errorGeneral={errorAtencion}
            />
          ) : (
            <div className="mb-4">
              <Boton
                onClick={() => {
                  setExito('')
                  setRegistrando(true)
                }}
              >
                Registrar atención
              </Boton>
            </div>
          )}
          {errorHistorial !== '' && (
            <div className="alert alert-danger" role="alert">
              {errorHistorial}
            </div>
          )}
          {historial === null && errorHistorial === '' ? <p role="status">Cargando historial...</p> : null}
          {historial !== null && <HistorialClinico historial={historial} />}
        </>
      )}
    </PlantillaAdmin>
  )
}
FIN_PAGES_ADMINPACIENTE_JSX
mkdir -p "$(dirname 'src/pages/AdminPacientes.jsx')"
cat > 'src/pages/AdminPacientes.jsx' <<'FIN_PAGES_ADMINPACIENTES_JSX'
// Página: AdminPacientes (ruta "/admin/pacientes"). Lista de pacientes para todo el personal.
// La recepción crea y edita fichas (datos de la mascota y su dueño); el veterinario abre la ficha clínica.
import { useState } from 'react'
import { useNavigate } from 'react-router-dom'
import PlantillaAdmin from '../components/templates/PlantillaAdmin'
import FormularioMascota from '../components/organisms/FormularioMascota'
import TablaPacientes from '../components/organisms/TablaPacientes'
import Boton from '../components/atoms/Boton'
import { useMascotas } from '../context/MascotasContext'
import { useClinico } from '../context/ClinicoContext'
import { useAuth } from '../context/AuthContext'
import { useTituloPagina } from '../hooks/useTituloPagina'
import { gestionaFichas, esClinico } from '../utils/permisos'
import { filtrarPacientes } from '../utils/pacientes'

export default function AdminPacientes() {
  const navigate = useNavigate()
  const { usuario } = useAuth()
  const { mascotas, cargando, crear, actualizar } = useMascotas()
  const { cargarDuenos } = useClinico()
  const [busqueda, setBusqueda] = useState('')
  // null = sin formulario, 'nueva' = ficha nueva, o la mascota que se está editando
  const [modo, setModo] = useState(null)
  const [duenos, setDuenos] = useState([])
  const [error, setError] = useState('')
  useTituloPagina('Pacientes')

  async function abrirNueva() {
    setError('')
    const resultado = await cargarDuenos()
    if (!resultado.ok) {
      setError(resultado.error)
      return
    }
    setDuenos(resultado.datos)
    setModo('nueva')
  }

  async function guardar(datos) {
    const resultado = modo === 'nueva' ? await crear(datos) : await actualizar(modo.id, datos)
    if (!resultado.ok) {
      setError(resultado.error)
      return
    }
    setError('')
    setModo(null)
  }

  const visibles = filtrarPacientes(mascotas, busqueda)

  return (
    <PlantillaAdmin>
      <div className="d-flex justify-content-between align-items-center mb-3">
        <h1 className="h2 text-primary mb-0">Pacientes</h1>
        {gestionaFichas(usuario) && modo === null && <Boton onClick={abrirNueva}>Nueva ficha</Boton>}
      </div>

      {modo !== null && (
        <FormularioMascota
          key={modo === 'nueva' ? 'nueva' : modo.id}
          mascota={modo === 'nueva' ? null : modo}
          duenos={modo === 'nueva' ? duenos : null}
          onEnviar={guardar}
          onCancelar={() => {
            setModo(null)
            setError('')
          }}
          errorGeneral={error}
        />
      )}

      {modo === null && error !== '' && (
        <div className="alert alert-danger" role="alert">
          {error}
        </div>
      )}

      <div className="mb-3">
        <label htmlFor="busqueda-pacientes" className="form-label fw-semibold">
          Buscar paciente
        </label>
        <input
          id="busqueda-pacientes"
          className="form-control"
          value={busqueda}
          onChange={(e) => setBusqueda(e.target.value)}
          placeholder="Nombre de la mascota, del dueño, especie o raza"
        />
      </div>

      {cargando ? (
        <p role="status">Cargando pacientes...</p>
      ) : (
        <TablaPacientes
          mascotas={visibles}
          onFicha={esClinico(usuario) ? (m) => navigate(`/admin/pacientes/${m.id}`) : undefined}
          onEditar={gestionaFichas(usuario) ? (m) => setModo(m) : undefined}
        />
      )}
    </PlantillaAdmin>
  )
}
FIN_PAGES_ADMINPACIENTES_JSX
mkdir -p "$(dirname 'src/pages/HistorialMascota.jsx')"
cat > 'src/pages/HistorialMascota.jsx' <<'FIN_PAGES_HISTORIALMASCOTA_JSX'
// Página: HistorialMascota (ruta "/mis-mascotas/:id/historial"). El dueño ve el historial
// clínico y de vacunas de su mascota. La API responde 403 si la mascota es de otra persona.
import { useEffect, useState } from 'react'
import { useNavigate, useParams } from 'react-router-dom'
import LayoutPrincipal from '../components/templates/LayoutPrincipal'
import HistorialClinico from '../components/organisms/HistorialClinico'
import BannerAvisosVacunas from '../components/organisms/BannerAvisosVacunas'
import Boton from '../components/atoms/Boton'
import { useClinico } from '../context/ClinicoContext'
import { useTituloPagina } from '../hooks/useTituloPagina'

export default function HistorialMascota() {
  const { id } = useParams()
  const navigate = useNavigate()
  const { obtenerHistorial, avisos } = useClinico()
  const [historial, setHistorial] = useState(null)
  const [error, setError] = useState('')
  useTituloPagina('Historial de la mascota')

  useEffect(() => {
    async function cargar() {
      const resultado = await obtenerHistorial(id)
      if (resultado.ok) {
        setHistorial(resultado.datos)
      } else {
        setError(resultado.error)
      }
    }
    cargar()
  }, [id])

  return (
    <LayoutPrincipal>
      <div className="d-flex justify-content-between align-items-center mb-3">
        <h1 className="h2 text-primary mb-0">Historial{historial ? ` de ${historial.mascota.nombre}` : ''}</h1>
        <Boton variante="outline-secondary" onClick={() => navigate('/mis-mascotas')}>
          Volver a mis mascotas
        </Boton>
      </div>
      {error !== '' && (
        <div className="alert alert-danger" role="alert">
          {error}
        </div>
      )}
      {historial === null && error === '' && <p role="status">Cargando historial...</p>}
      {historial !== null && (
        <>
          <BannerAvisosVacunas avisos={avisos.filter((a) => a.mascotaId === historial.mascota.id)} />
          <HistorialClinico historial={historial} />
        </>
      )}
    </LayoutPrincipal>
  )
}
FIN_PAGES_HISTORIALMASCOTA_JSX
mkdir -p "$(dirname 'src/services/clinicoService.js')"
cat > 'src/services/clinicoService.js' <<'FIN_SERVICES_CLINICOSERVICE_JS'
import { api } from './api'

// Una función por operación clínica de la API. Registrar es solo del veterinario y el administrador;
// el historial lo ve el dueño de la mascota o el personal clínico; los avisos, cada dueño los suyos

export async function registrarAtencion(dto) {
  const respuesta = await api.post('/atenciones', dto)
  return respuesta.data
}

export async function registrarVacuna(dto) {
  const respuesta = await api.post('/vacunas', dto)
  return respuesta.data
}

// Devuelve { mascota, atenciones, vacunas }
export async function obtenerHistorial(mascotaId) {
  const respuesta = await api.get(`/mascotas/${mascotaId}/historial`)
  return respuesta.data
}

// Vacunas que vencen dentro de "dias" días (y las ya vencidas)
export async function listarAvisos(dias = 30) {
  const respuesta = await api.get('/vacunas/por-vencer', { params: { dias } })
  return respuesta.data
}
FIN_SERVICES_CLINICOSERVICE_JS
mkdir -p "$(dirname 'src/services/duenoService.js')"
cat > 'src/services/duenoService.js' <<'FIN_SERVICES_DUENOSERVICE_JS'
import { api } from './api'

// Dueños (clientes) registrados: el personal los necesita para crear la ficha de una mascota
export async function listarDuenos() {
  const respuesta = await api.get('/usuarios/duenos')
  return respuesta.data
}
FIN_SERVICES_DUENOSERVICE_JS
mkdir -p "$(dirname 'src/utils/pacientes.js')"
cat > 'src/utils/pacientes.js' <<'FIN_UTILS_PACIENTES_JS'
// Busca pacientes por nombre de la mascota, del dueño, especie o raza (sin importar mayúsculas)
export function filtrarPacientes(mascotas, texto) {
  const buscado = texto.trim().toLowerCase()
  if (buscado === '') {
    return mascotas
  }
  return mascotas.filter((m) =>
    [m.nombre, m.dueno, m.especie, m.raza].some((campo) => (campo ?? '').toLowerCase().includes(buscado)),
  )
}
FIN_UTILS_PACIENTES_JS
mkdir -p "$(dirname 'src/utils/pacientes.test.js')"
cat > 'src/utils/pacientes.test.js' <<'FIN_UTILS_PACIENTES_TEST_JS'
import { describe, it, expect } from 'vitest'
import { filtrarPacientes } from './pacientes'

const mascotas = [
  { id: 1, nombre: 'Cachulo', dueno: 'Juan Pérez', especie: 'perro', raza: 'Mestizo' },
  { id: 2, nombre: 'Michi', dueno: 'Ana Soto', especie: 'gato', raza: null },
]

describe('filtrarPacientes', () => {
  it('devuelve todos si la búsqueda está vacía', () => {
    expect(filtrarPacientes(mascotas, '   ')).toHaveLength(2)
  })

  it('busca por nombre de la mascota sin importar mayúsculas', () => {
    expect(filtrarPacientes(mascotas, 'CACH').map((m) => m.id)).toEqual([1])
  })

  it('busca por dueño, especie y raza', () => {
    expect(filtrarPacientes(mascotas, 'soto').map((m) => m.id)).toEqual([2])
    expect(filtrarPacientes(mascotas, 'gato').map((m) => m.id)).toEqual([2])
    expect(filtrarPacientes(mascotas, 'mestizo').map((m) => m.id)).toEqual([1])
  })

  it('no falla con campos vacíos y devuelve lista vacía si nada coincide', () => {
    expect(filtrarPacientes(mascotas, 'dragón')).toEqual([])
  })
})
FIN_UTILS_PACIENTES_TEST_JS
mkdir -p "$(dirname 'src/utils/vacunas.js')"
cat > 'src/utils/vacunas.js' <<'FIN_UTILS_VACUNAS_JS'
// Texto del vencimiento de una vacuna según los días que le quedan (negativo = ya venció)
export function describirVencimiento(diasRestantes) {
  if (diasRestantes < 0) {
    const dias = -diasRestantes
    return `venció hace ${dias} ${dias === 1 ? 'día' : 'días'}`
  }
  if (diasRestantes === 0) {
    return 'vence hoy'
  }
  return `vence en ${diasRestantes} ${diasRestantes === 1 ? 'día' : 'días'}`
}

// Color de la etiqueta: rojo si ya venció, amarillo si está por vencer
export function colorAviso(estado) {
  return estado === 'vencida' ? 'danger' : 'warning'
}

// La API entrega la fecha de una atención como AAAA-MM-DDTHH:mm:ss: se muestra solo el día
export function soloFecha(fecha) {
  return fecha ? String(fecha).slice(0, 10) : '-'
}
FIN_UTILS_VACUNAS_JS
mkdir -p "$(dirname 'src/utils/vacunas.test.js')"
cat > 'src/utils/vacunas.test.js' <<'FIN_UTILS_VACUNAS_TEST_JS'
import { describe, it, expect } from 'vitest'
import { describirVencimiento, colorAviso, soloFecha } from './vacunas'

describe('describirVencimiento', () => {
  it('describe una vacuna por vencer', () => {
    expect(describirVencimiento(20)).toBe('vence en 20 días')
    expect(describirVencimiento(1)).toBe('vence en 1 día')
  })

  it('describe una vacuna que vence hoy', () => {
    expect(describirVencimiento(0)).toBe('vence hoy')
  })

  it('describe una vacuna ya vencida', () => {
    expect(describirVencimiento(-5)).toBe('venció hace 5 días')
    expect(describirVencimiento(-1)).toBe('venció hace 1 día')
  })
})

describe('colorAviso', () => {
  it('rojo si está vencida y amarillo si está por vencer', () => {
    expect(colorAviso('vencida')).toBe('danger')
    expect(colorAviso('por vencer')).toBe('warning')
  })
})

describe('soloFecha', () => {
  it('deja solo el día de una fecha con hora', () => {
    expect(soloFecha('2026-12-06T10:30:00')).toBe('2026-12-06')
  })

  it('usa un guion si no hay fecha', () => {
    expect(soloFecha(null)).toBe('-')
  })
})
FIN_UTILS_VACUNAS_TEST_JS

echo "Actualizando archivos existentes..."
mkdir -p "$(dirname 'src/App.jsx')"
cat > 'src/App.jsx' <<'FIN_APP_JSX'
import { BrowserRouter, Routes, Route } from 'react-router-dom'
import { AuthProvider } from './context/AuthContext'
import { UsuariosProvider } from './context/UsuariosContext'
import { CategoriasProvider } from './context/CategoriasContext'
import { ServiciosProvider } from './context/ServiciosContext'
import { CitasProvider } from './context/CitasContext'
import { MascotasProvider } from './context/MascotasContext'
import { ClinicoProvider } from './context/ClinicoContext'
import RutaProtegida from './components/templates/RutaProtegida'
import Inicio from './pages/Inicio'
import Servicios from './pages/Servicios'
import DetalleServicio from './pages/DetalleServicio'
import Categorias from './pages/Categorias'
import Categoria from './pages/Categoria'
import Ofertas from './pages/Ofertas'
import Blog from './pages/Blog'
import DetalleBlog from './pages/DetalleBlog'
import Nosotros from './pages/Nosotros'
import Contacto from './pages/Contacto'
import SolicitarCita from './pages/SolicitarCita'
import CitaConfirmada from './pages/CitaConfirmada'
import MisCitas from './pages/MisCitas'
import MisMascotas from './pages/MisMascotas'
import Comprobante from './pages/Comprobante'
import HistorialMascota from './pages/HistorialMascota'
import AdminPacientes from './pages/AdminPacientes'
import AdminPaciente from './pages/AdminPaciente'
import AdminAvisos from './pages/AdminAvisos'
import Login from './pages/Login'
import Registro from './pages/Registro'
import AdminDashboard from './pages/AdminDashboard'
import AdminServicios from './pages/AdminServicios'
import AdminServicioForm from './pages/AdminServicioForm'
import AdminCitas from './pages/AdminCitas'
import AdminCita from './pages/AdminCita'
import AdminCriticos from './pages/AdminCriticos'
import AdminReportes from './pages/AdminReportes'
import AdminPerfil from './pages/AdminPerfil'
import Perfil from './pages/Perfil'
import AdminCategorias from './pages/AdminCategorias'
import AdminUsuarios from './pages/AdminUsuarios'
import AdminUsuarioForm from './pages/AdminUsuarioForm'
import AdminUsuarioHistorial from './pages/AdminUsuarioHistorial'
import NoEncontrada from './pages/NoEncontrada'

// Roles que pueden entrar a cada grupo de rutas
const PERSONAL = ['administrador', 'recepcionista', 'veterinario']
const GESTION_CITAS = ['administrador', 'recepcionista']
const SOLO_ADMIN = ['administrador']

// Atajo: exige sesión y, si se indican roles, que el usuario tenga uno de ellos
function protegida(pagina, roles = null) {
  return <RutaProtegida roles={roles}>{pagina}</RutaProtegida>
}

export default function App() {
  return (
    <BrowserRouter>
      <AuthProvider>
        <UsuariosProvider>
          <CategoriasProvider>
            <ServiciosProvider>
              <MascotasProvider>
              <CitasProvider>
              <ClinicoProvider>
                <Routes>
                  {/* Rutas públicas */}
                  <Route path="/" element={<Inicio />} />
                  <Route path="/servicios" element={<Servicios />} />
                  <Route path="/servicios/:id" element={<DetalleServicio />} />
                  <Route path="/categorias" element={<Categorias />} />
                  <Route path="/categorias/:nombre" element={<Categoria />} />
                  <Route path="/ofertas" element={<Ofertas />} />
                  <Route path="/blog" element={<Blog />} />
                  <Route path="/blog/:id" element={<DetalleBlog />} />
                  <Route path="/nosotros" element={<Nosotros />} />
                  <Route path="/contacto" element={<Contacto />} />
                  <Route path="/login" element={<Login />} />
                  <Route path="/registro" element={<Registro />} />

                  {/* Rutas que exigen sesión (cualquier rol) */}
                  <Route path="/solicitar-cita/:servicioId?" element={protegida(<SolicitarCita />)} />
                  <Route path="/cita-confirmada/:id" element={protegida(<CitaConfirmada />)} />
                  <Route path="/mis-citas" element={protegida(<MisCitas />)} />
                  <Route path="/mis-mascotas" element={protegida(<MisMascotas />, ['dueno'])} />
                  <Route path="/mis-mascotas/:id/historial" element={protegida(<HistorialMascota />, ['dueno'])} />
                  <Route path="/comprobante/:id" element={protegida(<Comprobante />)} />
                  <Route path="/perfil" element={protegida(<Perfil />)} />

                  {/* Panel: administrador y recepcionista */}
                  <Route path="/admin" element={protegida(<AdminDashboard />, PERSONAL)} />
                  <Route path="/admin/citas" element={protegida(<AdminCitas />, GESTION_CITAS)} />
                  <Route path="/admin/citas/:id" element={protegida(<AdminCita />, GESTION_CITAS)} />
                  <Route path="/admin/pacientes" element={protegida(<AdminPacientes />, PERSONAL)} />
                  <Route path="/admin/pacientes/:id" element={protegida(<AdminPaciente />, PERSONAL)} />
                  <Route path="/admin/avisos" element={protegida(<AdminAvisos />, PERSONAL)} />
                  <Route path="/admin/criticos" element={protegida(<AdminCriticos />, GESTION_CITAS)} />
                  <Route path="/admin/reportes" element={protegida(<AdminReportes />, PERSONAL)} />
                  <Route path="/admin/perfil" element={protegida(<AdminPerfil />, PERSONAL)} />

                  {/* Panel: solo administrador */}
                  <Route path="/admin/servicios" element={protegida(<AdminServicios />, SOLO_ADMIN)} />
                  <Route path="/admin/servicios/nuevo" element={protegida(<AdminServicioForm />, SOLO_ADMIN)} />
                  <Route path="/admin/servicios/:id/editar" element={protegida(<AdminServicioForm />, SOLO_ADMIN)} />
                  <Route path="/admin/categorias" element={protegida(<AdminCategorias />, SOLO_ADMIN)} />
                  <Route path="/admin/usuarios" element={protegida(<AdminUsuarios />, SOLO_ADMIN)} />
                  <Route path="/admin/usuarios/nuevo" element={protegida(<AdminUsuarioForm />, SOLO_ADMIN)} />
                  <Route path="/admin/usuarios/:id/editar" element={protegida(<AdminUsuarioForm />, SOLO_ADMIN)} />
                  <Route path="/admin/usuarios/:id/historial" element={protegida(<AdminUsuarioHistorial />, SOLO_ADMIN)} />

                  {/* "*" coincide con cualquier dirección que no calce con las demás */}
                  <Route path="*" element={<NoEncontrada />} />
                </Routes>
              </ClinicoProvider>
              </CitasProvider>
              </MascotasProvider>
            </ServiciosProvider>
          </CategoriasProvider>
        </UsuariosProvider>
      </AuthProvider>
    </BrowserRouter>
  )
}
FIN_APP_JSX
mkdir -p "$(dirname 'src/components/organisms/FormularioMascota.jsx')"
cat > 'src/components/organisms/FormularioMascota.jsx' <<'FIN_COMPONENTS_ORGANISMS_FORMULARIOMASCOTA_JSX'
import { useState } from 'react'
import CampoFormulario from '../molecules/CampoFormulario'
import Boton from '../atoms/Boton'
import { validarMascota, validarSeleccion } from '../../utils/validaciones'
import { fechaHoy } from '../../utils/filtros'

const ESPECIES = [
  { valor: 'perro', etiqueta: 'Perro' },
  { valor: 'gato', etiqueta: 'Gato' },
  { valor: 'conejo', etiqueta: 'Conejo' },
  { valor: 'ave', etiqueta: 'Ave / Otra' },
]

const SEXOS = [
  { valor: 'macho', etiqueta: 'Macho' },
  { valor: 'hembra', etiqueta: 'Hembra' },
]

// mascota: si viene, el formulario edita esa mascota; si no, registra una nueva.
// duenos: solo el personal lo entrega (lista de clientes) y entonces debe elegir de quién es la mascota.
export default function FormularioMascota({ mascota = null, duenos = null, onEnviar, onCancelar, errorGeneral = '', hoy = fechaHoy() }) {
  const editando = mascota !== null
  const pideDueno = duenos !== null && !editando
  const [valores, setValores] = useState({
    duenoId: '',
    nombre: mascota?.nombre ?? '',
    especie: mascota?.especie ?? '',
    raza: mascota?.raza ?? '',
    sexo: mascota?.sexo ?? '',
    fechaNacimiento: mascota?.fechaNacimiento ?? '',
    observaciones: mascota?.observaciones ?? '',
  })
  const [errores, setErrores] = useState({})

  const cambiar = (campo) => (nuevoValor) => setValores({ ...valores, [campo]: nuevoValor })

  function manejarEnvio(evento) {
    evento.preventDefault()
    const nuevosErrores = {
      duenoId: pideDueno ? validarSeleccion(valores.duenoId, 'el dueño') : '',
      nombre: validarMascota(valores.nombre),
      especie: validarSeleccion(valores.especie, 'la especie'),
      fechaNacimiento: valores.fechaNacimiento > hoy ? 'La fecha de nacimiento no puede ser futura.' : '',
    }
    setErrores(nuevosErrores)

    if (Object.values(nuevosErrores).some((m) => m !== '')) {
      return
    }

    onEnviar({
      ...(pideDueno ? { duenoId: valores.duenoId } : {}),
      nombre: valores.nombre.trim(),
      especie: valores.especie,
      raza: valores.raza.trim(),
      sexo: valores.sexo,
      fechaNacimiento: valores.fechaNacimiento,
      observaciones: valores.observaciones.trim(),
    })
  }

  return (
    <form onSubmit={manejarEnvio} noValidate className="card card-body shadow-sm mb-4">
      <h2 className="h5">{editando ? 'Editar mascota' : 'Registrar mascota'}</h2>
      {errorGeneral !== '' && (
        <div className="alert alert-danger" role="alert">
          {errorGeneral}
        </div>
      )}
      {pideDueno && (
        <CampoFormulario
          id="masc-dueno"
          etiqueta="Dueño"
          tipo="select"
          valor={valores.duenoId}
          onCambio={cambiar('duenoId')}
          error={errores.duenoId}
          opciones={duenos.map((d) => ({ valor: String(d.id), etiqueta: `${d.nombre} (${d.correo})` }))}
        />
      )}
      <div className="row">
        <div className="col-md-6">
          <CampoFormulario id="masc-nombre" etiqueta="Nombre" valor={valores.nombre} onCambio={cambiar('nombre')} error={errores.nombre} placeholder="Ej: Cachulo" />
        </div>
        <div className="col-md-6">
          <CampoFormulario id="masc-especie" etiqueta="Especie" tipo="select" valor={valores.especie} onCambio={cambiar('especie')} error={errores.especie} opciones={ESPECIES} />
        </div>
      </div>
      <div className="row">
        <div className="col-md-4">
          <CampoFormulario id="masc-raza" etiqueta="Raza (opcional)" valor={valores.raza} onCambio={cambiar('raza')} />
        </div>
        <div className="col-md-4">
          <CampoFormulario id="masc-sexo" etiqueta="Sexo (opcional)" tipo="select" valor={valores.sexo} onCambio={cambiar('sexo')} opciones={SEXOS} />
        </div>
        <div className="col-md-4">
          <CampoFormulario id="masc-nacimiento" etiqueta="Fecha de nacimiento (opcional)" tipo="date" valor={valores.fechaNacimiento} onCambio={cambiar('fechaNacimiento')} error={errores.fechaNacimiento} />
        </div>
      </div>
      <CampoFormulario id="masc-observaciones" etiqueta="Observaciones (opcional)" tipo="textarea" valor={valores.observaciones} onCambio={cambiar('observaciones')} placeholder="Alergias, carácter, cuidados especiales..." />
      <div className="d-flex gap-2">
        <Boton tipo="submit">{editando ? 'Guardar cambios' : 'Registrar mascota'}</Boton>
        {onCancelar && (
          <Boton variante="secondary" onClick={onCancelar}>
            Cancelar
          </Boton>
        )}
      </div>
    </form>
  )
}
FIN_COMPONENTS_ORGANISMS_FORMULARIOMASCOTA_JSX
mkdir -p "$(dirname 'src/components/organisms/FormularioMascota.test.jsx')"
cat > 'src/components/organisms/FormularioMascota.test.jsx' <<'FIN_COMPONENTS_ORGANISMS_FORMULARIOMASCOTA_TEST_JSX'
import { describe, it, expect, vi } from 'vitest'
import { render, screen } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import FormularioMascota from './FormularioMascota'

describe('FormularioMascota', () => {
  it('muestra los errores y no envía si falta el nombre y la especie', async () => {
    const onEnviar = vi.fn()
    render(<FormularioMascota onEnviar={onEnviar} />)

    await userEvent.click(screen.getByRole('button', { name: /registrar mascota/i }))

    expect(screen.getAllByRole('alert').length).toBeGreaterThanOrEqual(2)
    expect(onEnviar).not.toHaveBeenCalled()
  })

  it('envía los datos de la mascota nueva cuando todo es válido', async () => {
    const onEnviar = vi.fn()
    render(<FormularioMascota onEnviar={onEnviar} />)

    await userEvent.type(screen.getByLabelText('Nombre'), '  Rocky ')
    await userEvent.selectOptions(screen.getByLabelText('Especie'), 'perro')
    await userEvent.type(screen.getByLabelText(/raza/i), 'Mestizo')
    await userEvent.selectOptions(screen.getByLabelText(/sexo/i), 'macho')
    await userEvent.click(screen.getByRole('button', { name: /registrar mascota/i }))

    expect(onEnviar).toHaveBeenCalledWith({
      nombre: 'Rocky',
      especie: 'perro',
      raza: 'Mestizo',
      sexo: 'macho',
      fechaNacimiento: '',
      observaciones: '',
    })
  })

  it('rechaza una fecha de nacimiento futura', async () => {
    const onEnviar = vi.fn()
    render(<FormularioMascota onEnviar={onEnviar} hoy="2026-10-14" />)

    await userEvent.type(screen.getByLabelText('Nombre'), 'Rocky')
    await userEvent.selectOptions(screen.getByLabelText('Especie'), 'perro')
    await userEvent.type(screen.getByLabelText(/fecha de nacimiento/i), '2030-01-01')
    await userEvent.click(screen.getByRole('button', { name: /registrar mascota/i }))

    expect(screen.getByText(/no puede ser futura/i)).toBeInTheDocument()
    expect(onEnviar).not.toHaveBeenCalled()
  })

  it('al editar, parte con los datos de la mascota y cambia el texto del botón', () => {
    const mascota = { id: 1, nombre: 'Michi', especie: 'gato', raza: 'Siamés', sexo: 'hembra', fechaNacimiento: '2022-08-02' }
    render(<FormularioMascota mascota={mascota} onEnviar={() => {}} />)

    expect(screen.getByLabelText('Nombre')).toHaveValue('Michi')
    expect(screen.getByRole('button', { name: /guardar cambios/i })).toBeInTheDocument()
  })

  it('avisa a la página cuando se cancela', async () => {
    const onCancelar = vi.fn()
    render(<FormularioMascota onEnviar={() => {}} onCancelar={onCancelar} />)

    await userEvent.click(screen.getByRole('button', { name: /cancelar/i }))

    expect(onCancelar).toHaveBeenCalledTimes(1)
  })
  describe('cuando el personal crea la ficha de un cliente', () => {
    const duenos = [
      { id: 4, nombre: 'Juan Pérez', correo: 'juan@correo.cl' },
      { id: 8, nombre: 'Ana Soto', correo: 'ana@correo.cl' },
    ]

    it('exige elegir el dueño', async () => {
      const onEnviar = vi.fn()
      render(<FormularioMascota duenos={duenos} onEnviar={onEnviar} />)

      await userEvent.type(screen.getByLabelText('Nombre'), 'Rocky')
      await userEvent.selectOptions(screen.getByLabelText('Especie'), 'perro')
      await userEvent.click(screen.getByRole('button', { name: /registrar mascota/i }))

      expect(screen.getByText('Selecciona el dueño.')).toBeInTheDocument()
      expect(onEnviar).not.toHaveBeenCalled()
    })

    it('envía el dueño elegido junto con los datos de la mascota', async () => {
      const onEnviar = vi.fn()
      render(<FormularioMascota duenos={duenos} onEnviar={onEnviar} />)

      await userEvent.selectOptions(screen.getByLabelText('Dueño'), '8')
      await userEvent.type(screen.getByLabelText('Nombre'), 'Rocky')
      await userEvent.selectOptions(screen.getByLabelText('Especie'), 'perro')
      await userEvent.click(screen.getByRole('button', { name: /registrar mascota/i }))

      expect(onEnviar.mock.calls[0][0]).toMatchObject({ duenoId: '8', nombre: 'Rocky', especie: 'perro' })
    })

    it('al editar una ficha no permite cambiar el dueño', () => {
      render(<FormularioMascota mascota={{ id: 1, nombre: 'Rocky', especie: 'perro' }} duenos={duenos} onEnviar={() => {}} />)
      expect(screen.queryByLabelText('Dueño')).not.toBeInTheDocument()
    })
  })
})
FIN_COMPONENTS_ORGANISMS_FORMULARIOMASCOTA_TEST_JSX
mkdir -p "$(dirname 'src/components/templates/PlantillaAdmin.jsx')"
cat > 'src/components/templates/PlantillaAdmin.jsx' <<'FIN_COMPONENTS_TEMPLATES_PLANTILLAADMIN_JSX'
import { useNavigate, useLocation } from 'react-router-dom'
import LayoutPrincipal from './LayoutPrincipal'
import MenuAdmin from '../organisms/MenuAdmin'
import Boton from '../atoms/Boton'
import { useAuth } from '../../context/AuthContext'
import { esPersonal, esAdministrador } from '../../utils/permisos'

// Cada enlace del menú lateral indica qué roles lo ven (sin "roles": todo el personal)
const ENLACES_ADMIN = [
  { ruta: '/admin', texto: 'Dashboard' },
  { ruta: '/admin/citas', texto: 'Solicitudes de cita', roles: ['administrador', 'recepcionista'] },
  { ruta: '/admin/pacientes', texto: 'Pacientes' },
  { ruta: '/admin/avisos', texto: 'Avisos de vacunas' },
  { ruta: '/admin/criticos', texto: 'Servicios críticos', roles: ['administrador', 'recepcionista'] },
  { ruta: '/admin/servicios', texto: 'Servicios', roles: ['administrador'] },
  { ruta: '/admin/categorias', texto: 'Categorías', roles: ['administrador'] },
  { ruta: '/admin/usuarios', texto: 'Usuarios', roles: ['administrador'] },
  { ruta: '/admin/reportes', texto: 'Reportes' },
  { ruta: '/admin/perfil', texto: 'Perfil' },
]

// roles: lista de roles que pueden ver la página (si no se indica, todo el personal)
export default function PlantillaAdmin({ children, soloAdministrador = false, roles = null }) {
  const navigate = useNavigate()
  const ubicacion = useLocation()
  const { usuario } = useAuth()

  if (!esPersonal(usuario)) {
    return (
      <LayoutPrincipal>
        <div className="alert alert-warning" role="alert">
          <h1 className="h4">Acceso restringido</h1>
          <p className="mb-0">Esta sección es solo para el personal de la clínica. Inicia sesión con una cuenta autorizada.</p>
        </div>
        <Boton onClick={() => navigate('/login')}>Ingresar</Boton>
      </LayoutPrincipal>
    )
  }

  if (soloAdministrador && !esAdministrador(usuario)) {
    return (
      <LayoutPrincipal>
        <div className="alert alert-warning" role="alert">
          <h1 className="h4">Acceso restringido</h1>
          <p className="mb-0">Esta sección es solo para el administrador.</p>
        </div>
        <Boton onClick={() => navigate('/admin')}>Volver al dashboard</Boton>
      </LayoutPrincipal>
    )
  }

  if (roles !== null && !roles.includes(usuario.rol)) {
    return (
      <LayoutPrincipal>
        <div className="alert alert-warning" role="alert">
          <h1 className="h4">Acceso restringido</h1>
          <p className="mb-0">Esta sección no está disponible para tu perfil.</p>
        </div>
        <Boton onClick={() => navigate('/admin')}>Volver al dashboard</Boton>
      </LayoutPrincipal>
    )
  }

  const enlaces = ENLACES_ADMIN.filter((e) => !e.roles || e.roles.includes(usuario.rol))

  return (
    <LayoutPrincipal>
      <div className="row g-4">
        <aside className="col-12 col-md-3 col-xl-2">
          <MenuAdmin enlaces={enlaces} rutaActual={ubicacion.pathname} onNavegar={navigate} />
        </aside>
        <section className="col-12 col-md-9 col-xl-10">{children}</section>
      </div>
    </LayoutPrincipal>
  )
}
FIN_COMPONENTS_TEMPLATES_PLANTILLAADMIN_JSX
mkdir -p "$(dirname 'src/pages/MisMascotas.jsx')"
cat > 'src/pages/MisMascotas.jsx' <<'FIN_PAGES_MISMASCOTAS_JSX'
// Página: MisMascotas (ruta "/mis-mascotas"). El dueño registra, edita y elimina a sus mascotas.
import { useState } from 'react'
import { useNavigate } from 'react-router-dom'
import LayoutPrincipal from '../components/templates/LayoutPrincipal'
import FormularioMascota from '../components/organisms/FormularioMascota'
import TablaMascotas from '../components/organisms/TablaMascotas'
import BannerAvisosVacunas from '../components/organisms/BannerAvisosVacunas'
import Boton from '../components/atoms/Boton'
import { useMascotas } from '../context/MascotasContext'
import { useClinico } from '../context/ClinicoContext'
import { useTituloPagina } from '../hooks/useTituloPagina'

export default function MisMascotas() {
  const navigate = useNavigate()
  const { mascotas, cargando, crear, actualizar, eliminar } = useMascotas()
  const { avisos } = useClinico()
  // null = sin formulario, 'nueva' = registrar, o la mascota que se está editando
  const [modo, setModo] = useState(null)
  const [error, setError] = useState('')
  useTituloPagina('Mis mascotas')

  async function guardar(datos) {
    const resultado = modo === 'nueva' ? await crear(datos) : await actualizar(modo.id, datos)
    if (!resultado.ok) {
      setError(resultado.error)
      return
    }
    setError('')
    setModo(null)
  }

  async function borrar(mascota) {
    setError('')
    const resultado = await eliminar(mascota.id)
    if (!resultado.ok) {
      setError(resultado.error)
    }
  }

  return (
    <LayoutPrincipal>
      <div className="d-flex justify-content-between align-items-center mb-3">
        <h1 className="h2 text-primary mb-0">Mis mascotas</h1>
        {modo === null && <Boton onClick={() => setModo('nueva')}>Registrar mascota</Boton>}
      </div>

      <BannerAvisosVacunas avisos={avisos} />

      {modo !== null && (
        <FormularioMascota
          key={modo === 'nueva' ? 'nueva' : modo.id}
          mascota={modo === 'nueva' ? null : modo}
          onEnviar={guardar}
          onCancelar={() => {
            setModo(null)
            setError('')
          }}
          errorGeneral={error}
        />
      )}

      {modo === null && error !== '' && (
        <div className="alert alert-danger" role="alert">
          {error}
        </div>
      )}

      {cargando ? (
        <p role="status">Cargando tus mascotas...</p>
      ) : (
        <TablaMascotas
          mascotas={mascotas}
          onEditar={(m) => setModo(m)}
          onEliminar={borrar}
          onHistorial={(m) => navigate(`/mis-mascotas/${m.id}/historial`)}
        />
      )}
    </LayoutPrincipal>
  )
}
FIN_PAGES_MISMASCOTAS_JSX
mkdir -p "$(dirname 'src/utils/permisos.js')"
cat > 'src/utils/permisos.js' <<'FIN_UTILS_PERMISOS_JS'
// Quién puede qué. Estas funciones solo deciden qué se muestra en pantalla:
// los permisos reales los vuelve a verificar siempre el servidor.

// El personal de la clínica: administrador, recepcionista y veterinario
export function esPersonal(usuario) {
  return usuario?.rol === 'administrador' || usuario?.rol === 'recepcionista' || usuario?.rol === 'veterinario'
}

export function esAdministrador(usuario) {
  return usuario?.rol === 'administrador'
}

// Confirmar, proponer otro horario y cancelar citas
export function gestionaCitas(usuario) {
  return usuario?.rol === 'administrador' || usuario?.rol === 'recepcionista'
}

// Crear y editar las fichas de los pacientes (datos de la mascota y su dueño, sin lo clínico)
export function gestionaFichas(usuario) {
  return usuario?.rol === 'administrador' || usuario?.rol === 'recepcionista'
}

// Ver y registrar información clínica
export function esClinico(usuario) {
  return usuario?.rol === 'administrador' || usuario?.rol === 'veterinario'
}

export function etiquetaRol(rol) {
  const etiquetas = {
    administrador: 'Administrador',
    recepcionista: 'Recepcionista',
    veterinario: 'Veterinario',
    dueno: 'Dueño de mascota',
  }
  return etiquetas[rol] ?? rol
}
FIN_UTILS_PERMISOS_JS
mkdir -p "$(dirname 'src/utils/permisos.test.js')"
cat > 'src/utils/permisos.test.js' <<'FIN_UTILS_PERMISOS_TEST_JS'
import { describe, it, expect } from 'vitest'
import { esPersonal, esAdministrador, gestionaCitas, gestionaFichas, esClinico, etiquetaRol } from './permisos'

describe('esPersonal', () => {
  it('es verdadero para el administrador, la recepcionista y el veterinario', () => {
    expect(esPersonal({ rol: 'administrador' })).toBe(true)
    expect(esPersonal({ rol: 'recepcionista' })).toBe(true)
    expect(esPersonal({ rol: 'veterinario' })).toBe(true)
  })

  it('es falso para un dueño de mascota', () => {
    expect(esPersonal({ rol: 'dueno' })).toBe(false)
  })

  it('es falso si nadie inició sesión (null)', () => {
    expect(esPersonal(null)).toBe(false)
  })
})

describe('esAdministrador', () => {
  it('es verdadero solo para el administrador', () => {
    expect(esAdministrador({ rol: 'administrador' })).toBe(true)
    expect(esAdministrador({ rol: 'recepcionista' })).toBe(false)
  })
})

describe('gestionaCitas', () => {
  it('lo hacen el administrador y la recepcionista, no el veterinario ni el dueño', () => {
    expect(gestionaCitas({ rol: 'administrador' })).toBe(true)
    expect(gestionaCitas({ rol: 'recepcionista' })).toBe(true)
    expect(gestionaCitas({ rol: 'veterinario' })).toBe(false)
    expect(gestionaCitas({ rol: 'dueno' })).toBe(false)
  })
})

describe('gestionaFichas', () => {
  it('lo hacen el administrador y la recepción, no el veterinario ni el dueño', () => {
    expect(gestionaFichas({ rol: 'administrador' })).toBe(true)
    expect(gestionaFichas({ rol: 'recepcionista' })).toBe(true)
    expect(gestionaFichas({ rol: 'veterinario' })).toBe(false)
    expect(gestionaFichas({ rol: 'dueno' })).toBe(false)
    expect(gestionaFichas(null)).toBe(false)
  })
})

describe('esClinico', () => {
  it('lo son el veterinario y el administrador, no la recepcionista', () => {
    expect(esClinico({ rol: 'veterinario' })).toBe(true)
    expect(esClinico({ rol: 'administrador' })).toBe(true)
    expect(esClinico({ rol: 'recepcionista' })).toBe(false)
    expect(esClinico(null)).toBe(false)
  })
})

describe('etiquetaRol', () => {
  it('devuelve el nombre legible de cada rol', () => {
    expect(etiquetaRol('administrador')).toBe('Administrador')
    expect(etiquetaRol('veterinario')).toBe('Veterinario')
    expect(etiquetaRol('dueno')).toBe('Dueño de mascota')
  })

  it('devuelve el mismo texto si el rol no se conoce', () => {
    expect(etiquetaRol('otro')).toBe('otro')
  })
})
FIN_UTILS_PERMISOS_TEST_JS

echo
echo "PASO 7 (frontend): listo. Revisa con: git status -sb"
echo "Siguiente: npm run build && npm run test:run 2>&1 | tail -6   (deben pasar 222 pruebas)"
