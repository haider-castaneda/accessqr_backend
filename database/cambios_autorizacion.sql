-- cambios_autorizacion.sql  -  AccessQR
--
-- Agrega la autorizacion de tratamiento de datos personales (Ley 1581 de 2012).
-- El mismo archivo sirve para la base local y para la del servidor: no nombra
-- ninguna base, se aplica sobre la que este seleccionada al ejecutarlo.
--
-- Se puede correr dos veces sin romper nada.
--
-- IMPORTANTE: la linea SET NAMES de abajo no es decorativa. El servidor corre
-- MariaDB 11.8, cuya intercalacion por defecto es utf8mb4_uca1400_ai_ci,
-- mientras que las tablas usan utf8mb4_general_ci. Sin fijarla, los parametros
-- de los procedimientos nuevos nacerian con la intercalacion equivocada y
-- volveria a aparecer el error 1267 al comparar documento con p_documento.

SET NAMES utf8mb4 COLLATE utf8mb4_general_ci;


-- ---------------------------------------------------------------- 1. columna
-- Una fecha y no un si/no: la ley exige poder demostrar CUANDO se autorizo.

ALTER TABLE usuarios
  ADD COLUMN IF NOT EXISTS fecha_autorizacion DATETIME DEFAULT NULL AFTER fecha_registro;


-- ------------------------------------------------------------- 2. disparador
-- La autorizacion deja de ser una casilla del formulario y pasa a ser una
-- condicion que la base impone: ningun usuario normal entra sin ella, venga
-- la insercion de donde venga.

DROP TRIGGER IF EXISTS trg_usuarios_bi;
DELIMITER $$
CREATE TRIGGER trg_usuarios_bi BEFORE INSERT ON usuarios FOR EACH ROW BEGIN
  IF NEW.tipo_usuario = 'visitante' THEN
    IF NEW.motivo_visita IS NULL OR TRIM(NEW.motivo_visita) = '' THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El visitante debe tener un motivo de visita';
    END IF;

  ELSEIF NEW.tipo_usuario IN ('administrador','celador') THEN
    IF NEW.contrasena_hash IS NULL OR TRIM(NEW.contrasena_hash) = '' THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El personal requiere contrasena';
    END IF;
    IF NEW.estado <> 'activo' THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El personal se crea en estado activo';
    END IF;
    SET NEW.motivo_visita = NULL;
    SET NEW.revisado = 0;
    SET NEW.fecha_autorizacion = NULL;

  ELSE
    IF NEW.telefono IS NULL OR TRIM(NEW.telefono) = '' THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El usuario requiere telefono';
    END IF;
    IF NEW.contrasena_hash IS NULL OR TRIM(NEW.contrasena_hash) = '' THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El usuario requiere contrasena';
    END IF;
    IF NEW.estado <> 'pendiente' THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Todo usuario nuevo debe quedar pendiente';
    END IF;
    IF NEW.fecha_autorizacion IS NULL THEN
      SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Debe autorizar el tratamiento de datos personales';
    END IF;
    SET NEW.motivo_visita = NULL;
    SET NEW.revisado = 0;
  END IF;

  SET NEW.token_qr = NULL;
END$$
DELIMITER ;


-- ------------------------------------------------- 3. sp_registrar_usuario
-- Parametro nuevo al final: p_autoriza. La fecha la pone la base, no la
-- aplicacion, para que no se pueda falsear desde afuera.

DROP PROCEDURE IF EXISTS sp_registrar_usuario;
DELIMITER $$
CREATE PROCEDURE sp_registrar_usuario (
  IN p_nombre VARCHAR(100),
  IN p_documento VARCHAR(20),
  IN p_tipo_documento VARCHAR(5),
  IN p_telefono VARCHAR(25),
  IN p_contrasena_hash VARCHAR(250),
  IN p_tipo_usuario VARCHAR(20),
  IN p_autoriza TINYINT(1))
BEGIN
  IF p_tipo_usuario IS NULL OR p_tipo_usuario IN ('visitante','administrador','celador') THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Tipo de usuario invalido para el registro';
  END IF;
  IF p_autoriza IS NULL OR p_autoriza <> 1 THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Debe autorizar el tratamiento de datos personales';
  END IF;
  INSERT INTO usuarios (nombre, documento, tipo_documento, telefono,
                        contrasena_hash, tipo_usuario, fecha_autorizacion)
  VALUES (p_nombre, p_documento, p_tipo_documento, p_telefono,
          p_contrasena_hash, p_tipo_usuario, NOW());
  SELECT LAST_INSERT_ID() AS id_usuario;
END$$
DELIMITER ;


-- ---------------------------------------------- 4. sp_convertir_visitante
-- Un visitante que se vuelve usuario tambien entrega sus datos: autoriza igual.

DROP PROCEDURE IF EXISTS sp_convertir_visitante;
DELIMITER $$
CREATE PROCEDURE sp_convertir_visitante (
  IN p_documento VARCHAR(20),
  IN p_nombre VARCHAR(100),
  IN p_tipo_documento VARCHAR(5),
  IN p_telefono VARCHAR(25),
  IN p_contrasena_hash VARCHAR(250),
  IN p_tipo_usuario VARCHAR(20),
  IN p_autoriza TINYINT(1))
BEGIN
  DECLARE v_id INT DEFAULT NULL;
  DECLARE v_tipo VARCHAR(20) DEFAULT NULL;

  IF p_tipo_usuario IS NULL OR p_tipo_usuario IN ('visitante','administrador','celador') THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Tipo de usuario invalido para la conversion';
  END IF;
  IF p_autoriza IS NULL OR p_autoriza <> 1 THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Debe autorizar el tratamiento de datos personales';
  END IF;
  IF p_telefono IS NULL OR TRIM(p_telefono) = ''
     OR p_contrasena_hash IS NULL OR TRIM(p_contrasena_hash) = '' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Se requieren telefono y contrasena';
  END IF;

  SELECT id_usuario, tipo_usuario INTO v_id, v_tipo FROM usuarios WHERE documento = p_documento;

  IF v_id IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'No existe un usuario con ese documento';
  END IF;
  IF v_tipo <> 'visitante' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Ese documento ya pertenece a un usuario registrado';
  END IF;
  IF fn_siguiente_movimiento(v_id) = 'salida' THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'El visitante esta adentro: el celador debe registrar su salida primero';
  END IF;

  UPDATE usuarios
     SET nombre = p_nombre, tipo_documento = p_tipo_documento, telefono = p_telefono,
         contrasena_hash = p_contrasena_hash, tipo_usuario = p_tipo_usuario,
         motivo_visita = NULL, estado = 'pendiente', fecha_autorizacion = NOW()
   WHERE id_usuario = v_id;

  SELECT id_usuario, nombre, tipo_usuario, estado FROM usuarios WHERE id_usuario = v_id;
END$$
DELIMITER ;


-- ------------------------------------------------------------ comprobacion
-- La columna debe existir, los dos procedimientos deben tener 7 parametros
-- y las rutinas deben haber quedado en utf8mb4_general_ci.

SELECT column_name, data_type
  FROM information_schema.columns
 WHERE table_schema = DATABASE() AND table_name = 'usuarios'
   AND column_name = 'fecha_autorizacion';

-- En information_schema.parameters el nombre de la rutina es specific_name:
-- routine_name solo existe en information_schema.routines.
SELECT specific_name, COUNT(*) AS parametros
  FROM information_schema.parameters
 WHERE specific_schema = DATABASE()
   AND specific_name IN ('sp_registrar_usuario','sp_convertir_visitante')
 GROUP BY specific_name;

SELECT DISTINCT database_collation
  FROM information_schema.routines
 WHERE routine_schema = DATABASE();

SELECT COUNT(*) AS procedimientos FROM information_schema.routines
 WHERE routine_schema = DATABASE() AND routine_type = 'PROCEDURE';
