-- datos_demo.sql  -  AccessQR
-- Datos FICTICIOS para el entorno publico de demostracion.
-- Generado por despliegue/generar_semilla.py
--
-- Este archivo no inserta nada directamente en la tabla usuarios salvo
-- el primer administrador: todo lo demas pasa por los procedimientos
-- almacenados, para que los disparadores validen cada cambio de estado.

SET NAMES utf8mb4;

-- 1. Primer administrador.
--    Es el unico INSERT directo: sp_crear_admin exige un administrador
--    activo que lo autorice, y todavia no existe ninguno.
INSERT INTO usuarios (nombre, documento, tipo_documento, contrasena_hash, tipo_usuario, estado)
VALUES ('Administrador de Demostracion', '100000001', 'CC', '$2b$12$2zHunAAaQ2iURO2/PC0x4.0MYLw.wI5yDyEDHgXWoX8.1fMUlf8HW', 'administrador', 'activo');
SET @admin := LAST_INSERT_ID();

-- 2. Celador, creado por el administrador a traves del procedimiento.
CALL sp_crear_admin('100000002', '$2b$12$1S2QCk8gBv2cMh3LvhTqdO528bz/06FLga8.hH2EGr0QGTSWrbfZW', 'Celador de Porteria', 'celador', @admin);
SELECT id_usuario INTO @celador FROM usuarios WHERE documento = '100000002';

-- 3. Usuarios ficticios. Todos entran como pendientes, igual que en el
--    formulario publico, y de ahi avanzan segun el estado que les toque.

--    Ana Maria Rojas (aprendiz, activo)
CALL sp_registrar_usuario('Ana Maria Rojas', '200000001', 'CC', '3000000001', '$2b$12$CAg9cF/q9w1U5nPT/nr9YO0475YEC63gDbxdyjHuCW719RYybu5jO', 'aprendiz');
SELECT id_usuario INTO @u FROM usuarios WHERE documento = '200000001';
CALL sp_marcar_revisado(@u, @celador);
CALL sp_aprobar_usuario(@u, '9b48b6e3ea89aa9b113669e217a7676a', @admin);
SELECT token_qr INTO @qr FROM usuarios WHERE id_usuario = @u;
CALL sp_registrar_movimiento(@qr, @celador);

--    Carlos Andres Pena (aprendiz, activo)
CALL sp_registrar_usuario('Carlos Andres Pena', '200000002', 'TI', '3000000002', '$2b$12$CAg9cF/q9w1U5nPT/nr9YO0475YEC63gDbxdyjHuCW719RYybu5jO', 'aprendiz');
SELECT id_usuario INTO @u FROM usuarios WHERE documento = '200000002';
CALL sp_marcar_revisado(@u, @celador);
CALL sp_aprobar_usuario(@u, '847b1b2930b6fce442e5df44308e5d23', @admin);
SELECT token_qr INTO @qr FROM usuarios WHERE id_usuario = @u;
CALL sp_registrar_movimiento(@qr, @celador);

--    Diana Lucia Vargas (instructor, activo)
CALL sp_registrar_usuario('Diana Lucia Vargas', '200000003', 'CC', '3000000003', '$2b$12$CAg9cF/q9w1U5nPT/nr9YO0475YEC63gDbxdyjHuCW719RYybu5jO', 'instructor');
SELECT id_usuario INTO @u FROM usuarios WHERE documento = '200000003';
CALL sp_marcar_revisado(@u, @celador);
CALL sp_aprobar_usuario(@u, 'fc56fb68cf04bc90760cbc8df1bd3fed', @admin);

--    Esteban Quintero (empleado, activo)
CALL sp_registrar_usuario('Esteban Quintero', '200000004', 'CC', '3000000004', '$2b$12$CAg9cF/q9w1U5nPT/nr9YO0475YEC63gDbxdyjHuCW719RYybu5jO', 'empleado');
SELECT id_usuario INTO @u FROM usuarios WHERE documento = '200000004';
CALL sp_marcar_revisado(@u, @celador);
CALL sp_aprobar_usuario(@u, 'b69cf317fa31cb8a944f9c8d9f202041', @admin);

--    Fabiola Herrera (miembro, activo)
CALL sp_registrar_usuario('Fabiola Herrera', '200000005', 'CE', '3000000005', '$2b$12$CAg9cF/q9w1U5nPT/nr9YO0475YEC63gDbxdyjHuCW719RYybu5jO', 'miembro');
SELECT id_usuario INTO @u FROM usuarios WHERE documento = '200000005';
CALL sp_marcar_revisado(@u, @celador);
CALL sp_aprobar_usuario(@u, 'bd19c47a7ba5abcfe734106acc6d162c', @admin);

--    Gabriel Osorio (aprendiz, revisado)
CALL sp_registrar_usuario('Gabriel Osorio', '200000006', 'TI', '3000000006', '$2b$12$CAg9cF/q9w1U5nPT/nr9YO0475YEC63gDbxdyjHuCW719RYybu5jO', 'aprendiz');
SELECT id_usuario INTO @u FROM usuarios WHERE documento = '200000006';
CALL sp_marcar_revisado(@u, @celador);

--    Helena Castillo (instructor, pendiente)
CALL sp_registrar_usuario('Helena Castillo', '200000007', 'CC', '3000000007', '$2b$12$CAg9cF/q9w1U5nPT/nr9YO0475YEC63gDbxdyjHuCW719RYybu5jO', 'instructor');
SELECT id_usuario INTO @u FROM usuarios WHERE documento = '200000007';

--    Ivan Dario Mesa (aprendiz, pendiente)
CALL sp_registrar_usuario('Ivan Dario Mesa', '200000008', 'CC', '3000000008', '$2b$12$CAg9cF/q9w1U5nPT/nr9YO0475YEC63gDbxdyjHuCW719RYybu5jO', 'aprendiz');
SELECT id_usuario INTO @u FROM usuarios WHERE documento = '200000008';

--    Julieta Ramirez (aprendiz, rechazado)
CALL sp_registrar_usuario('Julieta Ramirez', '200000009', 'TI', '3000000009', '$2b$12$CAg9cF/q9w1U5nPT/nr9YO0475YEC63gDbxdyjHuCW719RYybu5jO', 'aprendiz');
SELECT id_usuario INTO @u FROM usuarios WHERE documento = '200000009';
CALL sp_rechazar_usuario(@u, @admin);

-- 4. Visitante registrado por el celador en la porteria.
CALL sp_registrar_visitante('Rosa Elena Nino', '300000001', 'CC', 'Reunion con la coordinacion academica', @celador);

-- 5. Comprobacion. Debe devolver una fila por cada estado sembrado.
SELECT estado, tipo_usuario, COUNT(*) AS total
  FROM usuarios GROUP BY estado, tipo_usuario ORDER BY estado, tipo_usuario;
SELECT COUNT(*) AS movimientos FROM registros;
