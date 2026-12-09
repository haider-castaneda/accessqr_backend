"""
generar_semilla.py  -  AccessQR, Fase 7

Genera el archivo datos_demo.sql con datos FICTICIOS para el servidor publico.
No toca ninguna base de datos: solo escribe un archivo .sql que luego se importa.

Las contrasenas se cifran con bcrypt, el mismo metodo del proyecto (seguridad.py),
asi que nunca quedan escritas en texto plano dentro del archivo.

Uso, dentro de la carpeta del backend y con el entorno virtual activo:

    python despliegue/generar_semilla.py
"""

import secrets

import bcrypt


def cifrar(texto):
    """Mismo algoritmo que seguridad.cifrar_contrasena()."""
    return bcrypt.hashpw(texto.encode('utf-8'), bcrypt.gensalt()).decode('utf-8')


def token():
    """Mismo generador que qr_util.generar_token()."""
    return secrets.token_hex(16)


# --------------------------------------------------------------------------
# Personal del sistema. Estas dos cuentas son las que se usan en la demo.
# Cambien las contrasenas antes de generar el archivo.
# --------------------------------------------------------------------------
ADMIN = {
    'nombre': 'Administrador de Demostracion',
    'documento': '100000001',
    'tipo_documento': 'CC',
    'contrasena': 'Demo.Admin.2026',
}

CELADOR = {
    'nombre': 'Celador de Porteria',
    'documento': '100000002',
    'rol': 'celador',
    'contrasena': 'Demo.Celador.2026',
}

# Visitante que el celador registra en la porteria. No lleva contrasena:
# el visitante no inicia sesion, solo queda su paso documentado.
VISITANTE = {
    'nombre': 'Rosa Elena Nino',
    'documento': '300000001',
    'tipo_documento': 'CC',
    'motivo': 'Reunion con la coordinacion academica',
}

# --------------------------------------------------------------------------
# Usuarios ficticios. Ningun dato corresponde a una persona real.
# estado: 'activo'     -> queda revisado, aprobado y con QR
#         'pendiente'  -> queda esperando revision del celador
#         'revisado'   -> revisado por el celador, sin aprobar todavia
#         'rechazado'  -> rechazado por la administracion
# dentro: True -> se le registra una entrada, aparece en "Dentro ahora"
# --------------------------------------------------------------------------
USUARIOS = [
    {'nombre': 'Ana Maria Rojas',      'documento': '200000001', 'tipo_documento': 'CC',
     'telefono': '3000000001', 'tipo_usuario': 'aprendiz',    'estado': 'activo',    'dentro': True},
    {'nombre': 'Carlos Andres Pena',   'documento': '200000002', 'tipo_documento': 'TI',
     'telefono': '3000000002', 'tipo_usuario': 'aprendiz',    'estado': 'activo',    'dentro': True},
    {'nombre': 'Diana Lucia Vargas',   'documento': '200000003', 'tipo_documento': 'CC',
     'telefono': '3000000003', 'tipo_usuario': 'instructor',  'estado': 'activo',    'dentro': False},
    {'nombre': 'Esteban Quintero',     'documento': '200000004', 'tipo_documento': 'CC',
     'telefono': '3000000004', 'tipo_usuario': 'empleado',    'estado': 'activo',    'dentro': False},
    {'nombre': 'Fabiola Herrera',      'documento': '200000005', 'tipo_documento': 'CE',
     'telefono': '3000000005', 'tipo_usuario': 'miembro',     'estado': 'activo',    'dentro': False},
    {'nombre': 'Gabriel Osorio',       'documento': '200000006', 'tipo_documento': 'TI',
     'telefono': '3000000006', 'tipo_usuario': 'aprendiz',    'estado': 'revisado',  'dentro': False},
    {'nombre': 'Helena Castillo',      'documento': '200000007', 'tipo_documento': 'CC',
     'telefono': '3000000007', 'tipo_usuario': 'instructor',  'estado': 'pendiente', 'dentro': False},
    {'nombre': 'Ivan Dario Mesa',      'documento': '200000008', 'tipo_documento': 'CC',
     'telefono': '3000000008', 'tipo_usuario': 'aprendiz',    'estado': 'pendiente', 'dentro': False},
    {'nombre': 'Julieta Ramirez',      'documento': '200000009', 'tipo_documento': 'TI',
     'telefono': '3000000009', 'tipo_usuario': 'aprendiz',    'estado': 'rechazado', 'dentro': False},
]

CONTRASENA_USUARIOS = 'Demo.Usuario.2026'

LINEAS = []


def w(texto=''):
    LINEAS.append(texto)


w('-- datos_demo.sql  -  AccessQR')
w('-- Datos FICTICIOS para el entorno publico de demostracion.')
w('-- Generado por despliegue/generar_semilla.py')
w('--')
w('-- Este archivo no inserta nada directamente en la tabla usuarios salvo')
w('-- el primer administrador: todo lo demas pasa por los procedimientos')
w('-- almacenados, para que los disparadores validen cada cambio de estado.')
w('')
w('SET NAMES utf8mb4;')
w('')
w('-- 1. Primer administrador.')
w('--    Es el unico INSERT directo: sp_crear_admin exige un administrador')
w('--    activo que lo autorice, y todavia no existe ninguno.')
w('INSERT INTO usuarios (nombre, documento, tipo_documento, contrasena_hash, tipo_usuario, estado)')
w("VALUES ('{nombre}', '{documento}', '{tipo_documento}', '{hash}', 'administrador', 'activo');".format(
    nombre=ADMIN['nombre'], documento=ADMIN['documento'],
    tipo_documento=ADMIN['tipo_documento'], hash=cifrar(ADMIN['contrasena'])))
w('SET @admin := LAST_INSERT_ID();')
w('')
w('-- 2. Celador, creado por el administrador a traves del procedimiento.')
w("CALL sp_crear_admin('{documento}', '{hash}', '{nombre}', '{rol}', @admin);".format(
    documento=CELADOR['documento'], hash=cifrar(CELADOR['contrasena']),
    nombre=CELADOR['nombre'], rol=CELADOR['rol']))
w("SELECT id_usuario INTO @celador FROM usuarios WHERE documento = '{}';".format(CELADOR['documento']))
w('')
w('-- 3. Usuarios ficticios. Todos entran como pendientes, igual que en el')
w('--    formulario publico, y de ahi avanzan segun el estado que les toque.')

hash_usuarios = cifrar(CONTRASENA_USUARIOS)

for i, u in enumerate(USUARIOS, start=1):
    w('')
    w('--    {nombre} ({tipo_usuario}, {estado})'.format(**u))
    w("CALL sp_registrar_usuario('{nombre}', '{documento}', '{tipo_documento}', "
      "'{telefono}', '{hash}', '{tipo_usuario}', 1);".format(hash=hash_usuarios, **u))
    w("SELECT id_usuario INTO @u FROM usuarios WHERE documento = '{}';".format(u['documento']))

    if u['estado'] in ('revisado', 'activo'):
        w('CALL sp_marcar_revisado(@u, @celador);')
    if u['estado'] == 'activo':
        w("CALL sp_aprobar_usuario(@u, '{}', @admin);".format(token()))
    if u['estado'] == 'rechazado':
        w('CALL sp_rechazar_usuario(@u, @admin);')
    if u['dentro']:
        w("SELECT token_qr INTO @qr FROM usuarios WHERE id_usuario = @u;")
        w('CALL sp_registrar_movimiento(@qr, @celador);')

w('')
w('-- 4. Visitante registrado por el celador en la porteria.')
w("CALL sp_registrar_visitante('{nombre}', '{documento}', '{tipo_documento}', "
  "'{motivo}', @celador);".format(**VISITANTE))
w('')
w('-- 5. Comprobacion. Debe devolver una fila por cada estado sembrado.')
w('SELECT estado, tipo_usuario, COUNT(*) AS total')
w('  FROM usuarios GROUP BY estado, tipo_usuario ORDER BY estado, tipo_usuario;')
w('SELECT COUNT(*) AS movimientos FROM registros;')
w('')

with open('despliegue/datos_demo.sql', 'w', encoding='utf-8') as archivo:
    archivo.write('\n'.join(LINEAS))

print('Escrito: despliegue/datos_demo.sql')
print()
print('Credenciales de la demostracion (guárdenlas, no quedan en el .sql):')
print('  Administrador  usuario {:<12} contraseña {}'.format(ADMIN['documento'], ADMIN['contrasena']))
print('  Celador        usuario {:<12} contraseña {}'.format(CELADOR['documento'], CELADOR['contrasena']))
print('  Usuarios       documento 200000001 .. 200000009, contraseña {}'.format(CONTRASENA_USUARIOS))
