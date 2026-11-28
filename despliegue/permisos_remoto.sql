-- permisos_remoto.sql  -  AccessQR, Fase 7
--
-- Concede a la cuenta de la aplicacion unicamente EXECUTE sobre los
-- procedimientos y SELECT sobre las cuatro vistas. Nunca recibe SELECT,
-- INSERT, UPDATE ni DELETE sobre las tablas: eso es el RNF01.
--
-- ANTES DE EJECUTARLO reemplacen los dos marcadores:
--   BASE_REMOTA    por el nombre real de la base en el servidor
--                  (en alwaysdata es algo como micuenta_accessqr)
--   USUARIO_APP    por el usuario de aplicacion creado en el panel
--                  (en alwaysdata es algo como micuenta_app)
--
-- En alwaysdata el usuario NO se crea con CREATE USER: se crea en el panel,
-- en Bases de datos > MySQL > Usuarios, con el permiso "Sin privilegios".
-- Este archivo solo agrega los permisos finos que el panel no ofrece.

GRANT EXECUTE ON `BASE_REMOTA`.* TO 'USUARIO_APP'@'%';

GRANT SELECT ON `BASE_REMOTA`.`v_usuarios`            TO 'USUARIO_APP'@'%';
GRANT SELECT ON `BASE_REMOTA`.`v_usuarios_pendientes` TO 'USUARIO_APP'@'%';
GRANT SELECT ON `BASE_REMOTA`.`v_usuarios_dentro`     TO 'USUARIO_APP'@'%';
GRANT SELECT ON `BASE_REMOTA`.`v_administradores`     TO 'USUARIO_APP'@'%';

FLUSH PRIVILEGES;

-- Comprobacion: debe listar solo EXECUTE y los cuatro SELECT de vistas.
SHOW GRANTS FOR 'USUARIO_APP'@'%';
