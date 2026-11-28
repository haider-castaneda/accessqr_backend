"""
preparar_volcado.py  -  AccessQR, Fase 7

Lee database/accessqr.sql (el volcado del entorno local, tal como lo exporta
phpMyAdmin) y escribe database/accessqr_estructura.sql, que es el que se
importa en el servidor publico.

Tres diferencias entre los dos archivos:

  1. Sin clausulas DEFINER=`root`@`localhost`. Ese usuario no existe en el
     servidor remoto y la importacion fallaria. Al quitarlas, cada rutina
     queda a nombre del usuario que hace la importacion.

  2. Sin CREATE DATABASE ni USE. En el hospedaje la base ya viene creada y
     con otro nombre, asi que el archivo se importa dentro de ella.

  3. Sin ningun INSERT de datos. El volcado local contiene documentos y
     telefonos de personas reales, y este archivo va a un servidor publico.
     Los datos de demostracion los genera generar_semilla.py.

Lo que NO se toca: las clausulas SQL SECURITY DEFINER de las cuatro vistas.
Son las que permiten que la cuenta de la aplicacion lea las vistas sin tener
permiso de lectura sobre las tablas. Si se borraran, se caeria el RNF01.

Uso, desde la carpeta del backend:

    python despliegue/preparar_volcado.py
"""

import pathlib
import re
import sys

ENTRADA = pathlib.Path('database/accessqr.sql')
SALIDA = pathlib.Path('database/accessqr_estructura.sql')

if not ENTRADA.exists():
    sys.exit('No encuentro {}. Ejecute el script desde la carpeta del backend.'.format(ENTRADA))

texto = ENTRADA.read_text(encoding='utf-8')

# 1. Quitar DEFINER=`usuario`@`host`
texto = re.sub(r'DEFINER=`[^`]+`@`[^`]+`\s*', '', texto)

# 2. Quitar la creacion y seleccion de la base
texto = '\n'.join(
    linea for linea in texto.split('\n')
    if not linea.startswith('CREATE DATABASE IF NOT EXISTS `accessqr`')
    and not linea.startswith('USE `accessqr`')
)

# 3. Quitar los INSERT de datos de las dos tablas
for tabla in ('registros', 'usuarios'):
    texto = re.sub(r'INSERT INTO `' + tabla + r'` \([^;]*?;\n', '', texto, flags=re.S)

# 4. Los contadores arrancan en 1
texto = re.sub(r'AUTO_INCREMENT=\d+', 'AUTO_INCREMENT=1', texto)

# --- Comprobaciones antes de escribir -------------------------------------
problemas = []
if 'DEFINER=`' in texto:
    problemas.append('quedaron clausulas DEFINER')
if texto.count('SQL SECURITY DEFINER') != 4:
    problemas.append('las cuatro vistas deben conservar SQL SECURITY DEFINER')
if '$2b$12$' in texto:
    problemas.append('quedaron hashes de contrasenas')
if re.search(r'INSERT INTO `(usuarios|registros)`', texto):
    problemas.append('quedaron INSERT de datos')

esperado = {'CREATE PROCEDURE': 18, 'CREATE FUNCTION': 3,
            'CREATE TRIGGER': 3, 'CREATE TABLE `usuarios`': 1}
for patron, cuantos in esperado.items():
    if texto.count(patron) != cuantos:
        problemas.append('se esperaban {} de "{}" y hay {}'.format(
            cuantos, patron, texto.count(patron)))

if problemas:
    sys.exit('El archivo NO se escribio. Revise:\n  - ' + '\n  - '.join(problemas))

SALIDA.write_text(texto, encoding='utf-8')

print('Escrito: {}'.format(SALIDA))
print('  procedimientos  18')
print('  funciones        3')
print('  disparadores     3')
print('  vistas           4')
print('  datos            0 filas')
