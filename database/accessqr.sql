-- phpMyAdmin SQL Dump
-- version 5.2.3
-- https://www.phpmyadmin.net/
--
-- Servidor: 127.0.0.1
-- Tiempo de generación: 09-12-2026 a las 23:49:41
-- Versión del servidor: 10.11.19-MariaDB
-- Versión de PHP: 8.5.13

SET SQL_MODE = "NO_AUTO_VALUE_ON_ZERO";
START TRANSACTION;
SET time_zone = "+00:00";


/*!40101 SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT */;
/*!40101 SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS */;
/*!40101 SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION */;
/*!40101 SET NAMES utf8mb4 */;

--
-- Base de datos: `accessqr`
--

DELIMITER $$
--
-- Procedimientos
--
DROP PROCEDURE IF EXISTS `sp_aprobar_usuario`$$
CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_aprobar_usuario` (IN `p_id_usuario` INT, IN `p_token` VARCHAR(250), IN `p_id_admin` INT)   BEGIN
  IF fn_es_admin(p_id_admin) = 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Solo un administrador activo puede aprobar usuarios';
  END IF;
  IF p_token IS NULL OR TRIM(p_token) = '' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Falta el token_qr generado por la aplicacion';
  END IF;
  UPDATE usuarios SET estado = 'activo', token_qr = p_token
   WHERE id_usuario = p_id_usuario AND estado = 'pendiente';
  IF ROW_COUNT() = 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El usuario no existe o no esta pendiente';
  END IF;
  SELECT id_usuario, nombre, token_qr FROM usuarios WHERE id_usuario = p_id_usuario;
END$$

DROP PROCEDURE IF EXISTS `sp_cambiar_estado`$$
CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_cambiar_estado` (IN `p_id_usuario` INT, IN `p_estado` VARCHAR(20), IN `p_id_admin` INT)   BEGIN
  IF fn_es_admin(p_id_admin) = 0 THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Solo un administrador activo puede cambiar estados';
  END IF;
  IF p_estado NOT IN ('activo','inactivo') THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Estado invalido: use activo o inactivo';
  END IF;
  IF p_id_usuario = p_id_admin AND p_estado = 'inactivo' THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'No puedes desactivar tu propia cuenta';
  END IF;
 
  UPDATE usuarios SET estado = p_estado
   WHERE id_usuario = p_id_usuario
     AND tipo_usuario NOT IN ('administrador','celador');
 
  IF ROW_COUNT() = 0 THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'El usuario no existe, es personal o ya tenia ese estado';
  END IF;
END$$

DROP PROCEDURE IF EXISTS `sp_convertir_visitante`$$
CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_convertir_visitante` (IN `p_documento` VARCHAR(20), IN `p_nombre` VARCHAR(100), IN `p_tipo_documento` VARCHAR(5), IN `p_telefono` VARCHAR(25), IN `p_contrasena_hash` VARCHAR(250), IN `p_tipo_usuario` VARCHAR(20), IN `p_autoriza` TINYINT(1))   BEGIN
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

DROP PROCEDURE IF EXISTS `sp_crear_admin`$$
CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_crear_admin` (IN `p_usuario_login` VARCHAR(50), IN `p_hash` VARCHAR(250), IN `p_nombre` VARCHAR(100), IN `p_rol` VARCHAR(20), IN `p_id_admin` INT)   BEGIN
  IF fn_es_admin(p_id_admin) = 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Solo un administrador activo puede crear cuentas';
  END IF;
  IF p_rol NOT IN ('administrador','celador') THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Rol invalido: use administrador o celador';
  END IF;
  INSERT INTO usuarios (nombre, documento, tipo_documento, contrasena_hash, tipo_usuario, estado)
  VALUES (p_nombre, p_usuario_login, 'CC', p_hash, p_rol, 'activo');
  SELECT LAST_INSERT_ID() AS id_admin;
END$$

DROP PROCEDURE IF EXISTS `sp_estado_admin`$$
CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_estado_admin` (IN `p_id_objetivo` INT, IN `p_estado` VARCHAR(20), IN `p_id_admin` INT)   BEGIN
  IF fn_es_admin(p_id_admin) = 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Solo un administrador activo puede cambiar estados';
  END IF;
  IF p_estado NOT IN ('activo','inactivo') THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Estado invalido: use activo o inactivo';
  END IF;
  IF p_id_objetivo = p_id_admin AND p_estado = 'inactivo' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'No puedes desactivar tu propia cuenta';
  END IF;
  UPDATE usuarios SET estado = p_estado
   WHERE id_usuario = p_id_objetivo AND tipo_usuario IN ('administrador','celador');
  IF ROW_COUNT() = 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'No existe esa cuenta de personal o ya tenia ese estado';
  END IF;
END$$

DROP PROCEDURE IF EXISTS `sp_historial`$$
CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_historial` (IN `p_desde` DATE, IN `p_hasta` DATE, IN `p_documento` VARCHAR(20))   BEGIN
  SELECT r.id_registro, u.nombre, u.documento, u.tipo_usuario,
         r.tipo_movimiento, r.fecha_hora,
         p.nombre AS atendido_por
    FROM registros r
    JOIN usuarios u ON u.id_usuario = r.persona_id
    LEFT JOIN usuarios p ON p.id_usuario = r.registrado_por
   WHERE r.fecha_hora >= p_desde
     AND r.fecha_hora < DATE_ADD(p_hasta, INTERVAL 1 DAY)
     AND (p_documento IS NULL OR p_documento = ''
          OR u.documento = p_documento)
   ORDER BY r.fecha_hora DESC, r.id_registro DESC;
END$$

DROP PROCEDURE IF EXISTS `sp_indicadores`$$
CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_indicadores` ()   BEGIN
  SELECT (SELECT COUNT(*) FROM v_usuarios_dentro) AS personas_dentro,
         (SELECT COUNT(*) FROM usuarios WHERE estado = 'pendiente') AS pendientes,
         (SELECT COUNT(*) FROM registros WHERE fecha_hora >= CURDATE()) AS movimientos_hoy;
END$$

DROP PROCEDURE IF EXISTS `sp_marcar_revisado`$$
CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_marcar_revisado` (IN `p_id_usuario` INT, IN `p_id_admin` INT)   BEGIN
  IF fn_es_staff(p_id_admin) = 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Celador o administrador no valido o inactivo';
  END IF;
  UPDATE usuarios SET revisado = 1 WHERE id_usuario = p_id_usuario AND estado = 'pendiente';
  IF ROW_COUNT() = 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El usuario no existe, no esta pendiente o ya estaba revisado';
  END IF;
END$$

DROP PROCEDURE IF EXISTS `sp_obtener_admin`$$
CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_admin` (IN `p_usuario_login` VARCHAR(50))   BEGIN
  SELECT id_usuario AS id_admin, nombre, tipo_usuario AS rol, estado, contrasena_hash
    FROM usuarios
   WHERE documento = p_usuario_login AND tipo_usuario IN ('administrador','celador');
END$$

DROP PROCEDURE IF EXISTS `sp_obtener_token`$$
CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_token` (IN `p_id_usuario` INT)   BEGIN
  SELECT token_qr
    FROM usuarios
   WHERE id_usuario = p_id_usuario
     AND estado = 'activo'
     AND tipo_usuario <> 'visitante'
     AND token_qr IS NOT NULL;
END$$

DROP PROCEDURE IF EXISTS `sp_obtener_usuario_login`$$
CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_usuario_login` (IN `p_documento` VARCHAR(20))   BEGIN
  SELECT id_usuario, nombre, tipo_usuario, estado, contrasena_hash
    FROM usuarios
   WHERE documento = p_documento
     AND tipo_usuario NOT IN ('visitante','administrador','celador');
END$$

DROP PROCEDURE IF EXISTS `sp_reabrir_usuario`$$
CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_reabrir_usuario` (IN `p_id_usuario` INT, IN `p_id_admin` INT)   BEGIN
  IF fn_es_admin(p_id_admin) = 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Solo un administrador activo puede reabrir usuarios';
  END IF;
  UPDATE usuarios SET estado = 'pendiente' WHERE id_usuario = p_id_usuario AND estado = 'rechazado';
  IF ROW_COUNT() = 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El usuario no existe o no esta rechazado';
  END IF;
END$$

DROP PROCEDURE IF EXISTS `sp_rechazar_usuario`$$
CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_rechazar_usuario` (IN `p_id_usuario` INT, IN `p_id_admin` INT)   BEGIN
  IF fn_es_admin(p_id_admin) = 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Solo un administrador activo puede rechazar usuarios';
  END IF;
  UPDATE usuarios SET estado = 'rechazado' WHERE id_usuario = p_id_usuario AND estado = 'pendiente';
  IF ROW_COUNT() = 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El usuario no existe o no esta pendiente';
  END IF;
END$$

DROP PROCEDURE IF EXISTS `sp_registrar_movimiento`$$
CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_registrar_movimiento` (IN `p_token_qr` VARCHAR(250), IN `p_id_personal` INT)   BEGIN
  DECLARE v_id INT DEFAULT NULL;
  DECLARE v_sig VARCHAR(10);
  DECLARE v_ultima DATETIME DEFAULT NULL;
 
  IF fn_es_staff(p_id_personal) = 0 THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Celador o administrador no valido o inactivo';
  END IF;
 
  SELECT id_usuario INTO v_id FROM usuarios
   WHERE token_qr = p_token_qr AND estado = 'activo';
  IF v_id IS NULL THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'QR no valido o usuario no activo';
  END IF;
 
  SELECT fecha_hora INTO v_ultima FROM registros
   WHERE persona_id = v_id
   ORDER BY fecha_hora DESC, id_registro DESC LIMIT 1;
  IF v_ultima IS NOT NULL
     AND TIMESTAMPDIFF(SECOND, v_ultima, NOW()) < 10 THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Ese movimiento ya se registro hace unos segundos';
  END IF;
 
  SET v_sig = fn_siguiente_movimiento(v_id);
  INSERT INTO registros (persona_id, registrado_por, tipo_movimiento)
  VALUES (v_id, p_id_personal, v_sig);
 
  SELECT u.nombre, u.documento, u.tipo_usuario,
         r.tipo_movimiento, r.fecha_hora
    FROM registros r JOIN usuarios u ON u.id_usuario = r.persona_id
   WHERE r.id_registro = LAST_INSERT_ID();
END$$

DROP PROCEDURE IF EXISTS `sp_registrar_usuario`$$
CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_registrar_usuario` (IN `p_nombre` VARCHAR(100), IN `p_documento` VARCHAR(20), IN `p_tipo_documento` VARCHAR(5), IN `p_telefono` VARCHAR(25), IN `p_contrasena_hash` VARCHAR(250), IN `p_tipo_usuario` VARCHAR(20), IN `p_autoriza` TINYINT(1))   BEGIN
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

DROP PROCEDURE IF EXISTS `sp_registrar_visitante`$$
CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_registrar_visitante` (IN `p_nombre` VARCHAR(100), IN `p_documento` VARCHAR(20), IN `p_tipo_documento` VARCHAR(5), IN `p_motivo` VARCHAR(100), IN `p_id_personal` INT)   BEGIN
  DECLARE v_id INT DEFAULT NULL;
  DECLARE v_tipo VARCHAR(20) DEFAULT NULL;
  DECLARE v_sig VARCHAR(10);
 
  IF fn_es_staff(p_id_personal) = 0 THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Celador o administrador no valido o inactivo';
  END IF;
 
  SELECT id_usuario, tipo_usuario INTO v_id, v_tipo
    FROM usuarios WHERE documento = p_documento;
 
  IF v_id IS NULL THEN
    INSERT INTO usuarios (nombre, documento, tipo_documento,
                          tipo_usuario, motivo_visita, estado)
    VALUES (p_nombre, p_documento, p_tipo_documento, 'visitante',
            p_motivo, 'activo');
    SET v_id = LAST_INSERT_ID();
  ELSEIF v_tipo <> 'visitante' THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Ese documento pertenece a un usuario registrado';
  ELSEIF fn_siguiente_movimiento(v_id) = 'entrada' THEN
    IF p_motivo IS NULL OR TRIM(p_motivo) = '' THEN
      SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'El visitante debe tener un motivo de visita';
    END IF;
    UPDATE usuarios SET motivo_visita = p_motivo,
           estado = 'activo' WHERE id_usuario = v_id;
  END IF;
 
  SET v_sig = fn_siguiente_movimiento(v_id);
  INSERT INTO registros (persona_id, registrado_por, tipo_movimiento)
  VALUES (v_id, p_id_personal, v_sig);
 
  SELECT u.id_usuario, u.nombre, r.tipo_movimiento, r.fecha_hora
    FROM registros r JOIN usuarios u ON u.id_usuario = r.persona_id
   WHERE r.id_registro = LAST_INSERT_ID();
END$$

DROP PROCEDURE IF EXISTS `sp_reponer_qr`$$
CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_reponer_qr` (IN `p_id_usuario` INT, IN `p_token` VARCHAR(250))   BEGIN
  IF p_token IS NULL OR TRIM(p_token) = '' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Falta el token_qr generado por la aplicacion';
  END IF;
  UPDATE usuarios SET token_qr = p_token
   WHERE id_usuario = p_id_usuario AND estado = 'activo'
     AND tipo_usuario NOT IN ('visitante','administrador','celador');
  IF ROW_COUNT() = 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Usuario no encontrado, no activo o sin QR';
  END IF;
  SELECT id_usuario, nombre, token_qr FROM usuarios WHERE id_usuario = p_id_usuario;
END$$

DROP PROCEDURE IF EXISTS `sp_reporte`$$
CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_reporte` (IN `p_desde` DATE, IN `p_hasta` DATE)   BEGIN
  SELECT u.documento, u.nombre, u.tipo_usuario,
         SUM(r.tipo_movimiento = 'entrada') AS entradas,
         SUM(r.tipo_movimiento = 'salida')  AS salidas,
         MIN(r.fecha_hora) AS primer_movimiento,
         MAX(r.fecha_hora) AS ultimo_movimiento
    FROM registros r JOIN usuarios u ON u.id_usuario = r.persona_id
   WHERE r.fecha_hora >= p_desde AND r.fecha_hora < DATE_ADD(p_hasta, INTERVAL 1 DAY)
   GROUP BY u.id_usuario, u.documento, u.nombre, u.tipo_usuario
   ORDER BY u.nombre;
END$$

--
-- Funciones
--
DROP FUNCTION IF EXISTS `fn_es_admin`$$
CREATE DEFINER=`root`@`localhost` FUNCTION `fn_es_admin` (`p_id` INT) RETURNS TINYINT(1) READS SQL DATA BEGIN
  DECLARE v INT DEFAULT 0;
  SELECT COUNT(*) INTO v FROM usuarios
   WHERE id_usuario = p_id AND estado = 'activo' AND tipo_usuario = 'administrador';
  RETURN v > 0;
END$$

DROP FUNCTION IF EXISTS `fn_es_staff`$$
CREATE DEFINER=`root`@`localhost` FUNCTION `fn_es_staff` (`p_id` INT) RETURNS TINYINT(1) READS SQL DATA BEGIN
  DECLARE v INT DEFAULT 0;
  SELECT COUNT(*) INTO v FROM usuarios
   WHERE id_usuario = p_id AND estado = 'activo' AND tipo_usuario IN ('administrador','celador');
  RETURN v > 0;
END$$

DROP FUNCTION IF EXISTS `fn_siguiente_movimiento`$$
CREATE DEFINER=`root`@`localhost` FUNCTION `fn_siguiente_movimiento` (`p_id_usuario` INT) RETURNS VARCHAR(10) CHARSET utf8mb4 COLLATE utf8mb4_general_ci READS SQL DATA BEGIN
  DECLARE v_ultimo VARCHAR(10) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL;

  SELECT tipo_movimiento INTO v_ultimo
    FROM registros
   WHERE persona_id = p_id_usuario
   ORDER BY fecha_hora DESC, id_registro DESC
   LIMIT 1;

  IF v_ultimo = 'entrada' THEN
    RETURN 'salida';
  END IF;
  RETURN 'entrada';
END$$

DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `registros`
--

DROP TABLE IF EXISTS `registros`;
CREATE TABLE `registros` (
  `id_registro` int(11) NOT NULL,
  `persona_id` int(11) NOT NULL,
  `registrado_por` int(11) DEFAULT NULL,
  `tipo_movimiento` enum('entrada','salida') NOT NULL,
  `fecha_hora` datetime NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `registros`
--

INSERT INTO `registros` (`id_registro`, `persona_id`, `registrado_por`, `tipo_movimiento`, `fecha_hora`) VALUES
(1, 2, 3, 'entrada', '2026-11-25 14:16:17'),
(2, 2, 3, 'salida', '2026-11-25 14:16:47'),
(3, 2, 3, 'entrada', '2026-11-25 14:17:34'),
(4, 2, 3, 'salida', '2026-11-25 14:54:48'),
(5, 6, 3, 'entrada', '2026-11-25 15:00:48'),
(6, 6, 3, 'salida', '2026-11-25 15:01:34'),
(7, 2, 3, 'entrada', '2026-11-25 15:06:53'),
(8, 2, 3, 'salida', '2026-11-25 15:16:22'),
(9, 2, 3, 'entrada', '2026-11-25 15:16:37'),
(10, 2, 3, 'salida', '2026-11-25 15:28:00');

--
-- Disparadores `registros`
--
DROP TRIGGER IF EXISTS `trg_registros_bi`;
DELIMITER $$
CREATE TRIGGER `trg_registros_bi` BEFORE INSERT ON `registros` FOR EACH ROW BEGIN
  DECLARE v_estado VARCHAR(20) DEFAULT NULL;
  SELECT estado INTO v_estado FROM usuarios WHERE id_usuario = NEW.persona_id;
  IF v_estado IS NULL OR v_estado <> 'activo' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El usuario no esta activo: no puede registrar movimientos';
  END IF;
  IF NEW.tipo_movimiento <> fn_siguiente_movimiento(NEW.persona_id) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Movimiento invalido: debe alternar entrada y salida';
  END IF;
END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `usuarios`
--

DROP TABLE IF EXISTS `usuarios`;
CREATE TABLE `usuarios` (
  `id_usuario` int(11) NOT NULL,
  `nombre` varchar(100) NOT NULL,
  `documento` varchar(20) NOT NULL,
  `tipo_documento` enum('CC','TI','CE') NOT NULL DEFAULT 'CC',
  `telefono` varchar(25) DEFAULT NULL,
  `contrasena_hash` varchar(250) DEFAULT NULL,
  `tipo_usuario` enum('aprendiz','instructor','empleado','miembro','visitante','administrador','celador') NOT NULL,
  `token_qr` varchar(250) DEFAULT NULL,
  `estado` enum('pendiente','activo','inactivo','rechazado') NOT NULL DEFAULT 'pendiente',
  `fecha_registro` datetime NOT NULL DEFAULT current_timestamp(),
  `fecha_autorizacion` datetime DEFAULT NULL,
  `motivo_visita` varchar(100) DEFAULT NULL,
  `revisado` tinyint(1) NOT NULL DEFAULT 0
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `usuarios`
--

INSERT INTO `usuarios` (`id_usuario`, `nombre`, `documento`, `tipo_documento`, `telefono`, `contrasena_hash`, `tipo_usuario`, `token_qr`, `estado`, `fecha_registro`, `fecha_autorizacion`, `motivo_visita`, `revisado`) VALUES
(1, 'Administrador de demostracion', '1070998877', 'CC', NULL, '$2b$12$vPMnEJQsadhthttxqO4mrOYIfHnAmVtHSFc0HSQjDKKJWRoBUyJoW', 'administrador', NULL, 'activo', '2026-11-25 08:00:00', NULL, NULL, 0),
(2, 'Laura Martinez Rios', '1012345678', 'CC', '3124567890', '$2b$12$hGHGO/NUuYXxZLnfQDDdcOzruUIXzyz6qXucrroZrWTOw/AKc7xaC', 'aprendiz', '48fae07ec7aa6e0908cdd5147ecde2c0', 'activo', '2026-11-25 13:39:17', NULL, NULL, 1),
(3, 'Edison Lopez', '1070112233', 'CC', NULL, '$2b$12$t8br9CA1FftWXhBIyYWdUu1TpRX0CZmPZThBSH8vTzfCgjqZaqnRm', 'celador', NULL, 'activo', '2026-11-25 13:52:11', NULL, NULL, 0),
(4, 'Daniel Ospina Vega', '1033221455', 'CC', '3009988776', '$2b$12$/ritv4ffEOvv228vHOmTnuqCU1B.82YjytGUY.2N5jBNFuU794LQW', 'empleado', 'f4ea048850f4b7ee1f8c71d233786f34', 'activo', '2026-11-25 13:56:21', NULL, NULL, 1),
(5, 'Valentina Soto Arias', '1098223344', 'CC', '3157766554', '$2b$12$bYU2QhyuEHaEvZ62hDkpUuDZa1D9X8L44sQmatMd/VXR2I9iFIpmS', 'instructor', NULL, 'pendiente', '2026-11-25 14:46:38', NULL, NULL, 0),
(6, 'Jorge Ramirez Gil', '1098776554', 'CC', '3987654321', '$2b$12$QZx/Tx8SHPnsv4EZvzd3VOFlsqjAcU5sg9Uj0wDsfEdYad.002lE.', 'miembro', NULL, 'pendiente', '2026-11-25 15:00:48', NULL, NULL, 0);

--
-- Disparadores `usuarios`
--
DROP TRIGGER IF EXISTS `trg_usuarios_bi`;
DELIMITER $$
CREATE TRIGGER `trg_usuarios_bi` BEFORE INSERT ON `usuarios` FOR EACH ROW BEGIN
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
END
$$
DELIMITER ;
DROP TRIGGER IF EXISTS `trg_usuarios_bu`;
DELIMITER $$
CREATE TRIGGER `trg_usuarios_bu` BEFORE UPDATE ON `usuarios` FOR EACH ROW BEGIN
  IF NEW.tipo_usuario <> OLD.tipo_usuario THEN
    IF NOT (OLD.tipo_usuario = 'visitante'
            AND NEW.tipo_usuario NOT IN ('visitante','administrador','celador')) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Cambio de tipo de usuario no permitido';
    END IF;
  END IF;

  IF NEW.estado <> OLD.estado THEN
    IF NOT (
         (OLD.estado = 'pendiente' AND NEW.estado IN ('activo','rechazado'))
      OR (OLD.estado = 'activo'    AND NEW.estado = 'inactivo')
      OR (OLD.estado = 'inactivo'  AND NEW.estado = 'activo')
      OR (OLD.estado = 'rechazado' AND NEW.estado = 'pendiente')
      OR (OLD.estado = 'activo'    AND NEW.estado = 'pendiente'
          AND OLD.tipo_usuario = 'visitante'
          AND NEW.tipo_usuario NOT IN ('visitante','administrador','celador'))
    ) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Cambio de estado no permitido';
    END IF;

    IF OLD.estado = 'pendiente' AND NEW.estado = 'activo'
       AND NEW.tipo_usuario NOT IN ('visitante','administrador','celador')
       AND OLD.revisado = 0 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El celador debe revisar los datos antes de aprobar';
    END IF;

    IF NEW.estado IN ('pendiente','rechazado') THEN SET NEW.token_qr = NULL; END IF;
    IF NEW.estado = 'pendiente' THEN SET NEW.revisado = 0; END IF;
  END IF;

  IF NEW.estado <> 'activo' AND NEW.token_qr IS NOT NULL
     AND NOT (NEW.token_qr <=> OLD.token_qr) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Solo un usuario activo puede recibir un token_qr';
  END IF;

  IF NEW.estado = 'activo' AND NEW.tipo_usuario NOT IN ('visitante','administrador','celador')
     AND (NEW.token_qr IS NULL OR TRIM(NEW.token_qr) = '') THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Un usuario activo debe tener token_qr (lo genera la aplicacion)';
  END IF;
END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura Stand-in para la vista `v_administradores`
-- (Véase abajo para la vista actual)
--
DROP VIEW IF EXISTS `v_administradores`;
CREATE TABLE `v_administradores` (
`id_admin` int(11)
,`usuario_login` varchar(20)
,`nombre` varchar(100)
,`rol` enum('aprendiz','instructor','empleado','miembro','visitante','administrador','celador')
,`estado` enum('pendiente','activo','inactivo','rechazado')
,`fecha_creacion` datetime
);

-- --------------------------------------------------------

--
-- Estructura Stand-in para la vista `v_usuarios`
-- (Véase abajo para la vista actual)
--
DROP VIEW IF EXISTS `v_usuarios`;
CREATE TABLE `v_usuarios` (
`id_usuario` int(11)
,`nombre` varchar(100)
,`documento` varchar(20)
,`tipo_documento` enum('CC','TI','CE')
,`telefono` varchar(25)
,`tipo_usuario` enum('aprendiz','instructor','empleado','miembro','visitante','administrador','celador')
,`estado` enum('pendiente','activo','inactivo','rechazado')
,`revisado` tinyint(1)
,`motivo_visita` varchar(100)
,`fecha_registro` datetime
);

-- --------------------------------------------------------

--
-- Estructura Stand-in para la vista `v_usuarios_dentro`
-- (Véase abajo para la vista actual)
--
DROP VIEW IF EXISTS `v_usuarios_dentro`;
CREATE TABLE `v_usuarios_dentro` (
`id_usuario` int(11)
,`nombre` varchar(100)
,`documento` varchar(20)
,`tipo_usuario` enum('aprendiz','instructor','empleado','miembro','visitante','administrador','celador')
,`hora_ingreso` datetime
);

-- --------------------------------------------------------

--
-- Estructura Stand-in para la vista `v_usuarios_pendientes`
-- (Véase abajo para la vista actual)
--
DROP VIEW IF EXISTS `v_usuarios_pendientes`;
CREATE TABLE `v_usuarios_pendientes` (
`id_usuario` int(11)
,`nombre` varchar(100)
,`documento` varchar(20)
,`tipo_documento` enum('CC','TI','CE')
,`telefono` varchar(25)
,`tipo_usuario` enum('aprendiz','instructor','empleado','miembro','visitante','administrador','celador')
,`revisado` tinyint(1)
,`fecha_registro` datetime
);

--
-- Índices para tablas volcadas
--

--
-- Indices de la tabla `registros`
--
ALTER TABLE `registros`
  ADD PRIMARY KEY (`id_registro`),
  ADD KEY `idx_persona_fecha` (`persona_id`,`fecha_hora`),
  ADD KEY `idx_fecha` (`fecha_hora`),
  ADD KEY `fk_registros_personal` (`registrado_por`);

--
-- Indices de la tabla `usuarios`
--
ALTER TABLE `usuarios`
  ADD PRIMARY KEY (`id_usuario`),
  ADD UNIQUE KEY `documento` (`documento`),
  ADD UNIQUE KEY `telefono` (`telefono`),
  ADD UNIQUE KEY `token_qr` (`token_qr`);

--
-- AUTO_INCREMENT de las tablas volcadas
--

--
-- AUTO_INCREMENT de la tabla `registros`
--
ALTER TABLE `registros`
  MODIFY `id_registro` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=11;

--
-- AUTO_INCREMENT de la tabla `usuarios`
--
ALTER TABLE `usuarios`
  MODIFY `id_usuario` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=7;

-- --------------------------------------------------------

--
-- Estructura para la vista `v_administradores`
--
DROP TABLE IF EXISTS `v_administradores`;

DROP VIEW IF EXISTS `v_administradores`;
CREATE ALGORITHM=UNDEFINED DEFINER=`root`@`localhost` SQL SECURITY DEFINER VIEW `v_administradores`  AS SELECT `usuarios`.`id_usuario` AS `id_admin`, `usuarios`.`documento` AS `usuario_login`, `usuarios`.`nombre` AS `nombre`, `usuarios`.`tipo_usuario` AS `rol`, `usuarios`.`estado` AS `estado`, `usuarios`.`fecha_registro` AS `fecha_creacion` FROM `usuarios` WHERE `usuarios`.`tipo_usuario` in ('administrador','celador') ;

-- --------------------------------------------------------

--
-- Estructura para la vista `v_usuarios`
--
DROP TABLE IF EXISTS `v_usuarios`;

DROP VIEW IF EXISTS `v_usuarios`;
CREATE ALGORITHM=UNDEFINED DEFINER=`root`@`localhost` SQL SECURITY DEFINER VIEW `v_usuarios`  AS SELECT `usuarios`.`id_usuario` AS `id_usuario`, `usuarios`.`nombre` AS `nombre`, `usuarios`.`documento` AS `documento`, `usuarios`.`tipo_documento` AS `tipo_documento`, `usuarios`.`telefono` AS `telefono`, `usuarios`.`tipo_usuario` AS `tipo_usuario`, `usuarios`.`estado` AS `estado`, `usuarios`.`revisado` AS `revisado`, `usuarios`.`motivo_visita` AS `motivo_visita`, `usuarios`.`fecha_registro` AS `fecha_registro` FROM `usuarios` WHERE `usuarios`.`tipo_usuario` not in ('administrador','celador') ;

-- --------------------------------------------------------

--
-- Estructura para la vista `v_usuarios_dentro`
--
DROP TABLE IF EXISTS `v_usuarios_dentro`;

DROP VIEW IF EXISTS `v_usuarios_dentro`;
CREATE ALGORITHM=UNDEFINED DEFINER=`root`@`localhost` SQL SECURITY DEFINER VIEW `v_usuarios_dentro`  AS SELECT `u`.`id_usuario` AS `id_usuario`, `u`.`nombre` AS `nombre`, `u`.`documento` AS `documento`, `u`.`tipo_usuario` AS `tipo_usuario`, `r`.`fecha_hora` AS `hora_ingreso` FROM (`usuarios` `u` join `registros` `r` on(`r`.`persona_id` = `u`.`id_usuario`)) WHERE `r`.`tipo_movimiento` = 'entrada' AND `r`.`id_registro` = (select `r2`.`id_registro` from `registros` `r2` where `r2`.`persona_id` = `u`.`id_usuario` order by `r2`.`fecha_hora` desc,`r2`.`id_registro` desc limit 1) ;

-- --------------------------------------------------------

--
-- Estructura para la vista `v_usuarios_pendientes`
--
DROP TABLE IF EXISTS `v_usuarios_pendientes`;

DROP VIEW IF EXISTS `v_usuarios_pendientes`;
CREATE ALGORITHM=UNDEFINED DEFINER=`root`@`localhost` SQL SECURITY DEFINER VIEW `v_usuarios_pendientes`  AS SELECT `usuarios`.`id_usuario` AS `id_usuario`, `usuarios`.`nombre` AS `nombre`, `usuarios`.`documento` AS `documento`, `usuarios`.`tipo_documento` AS `tipo_documento`, `usuarios`.`telefono` AS `telefono`, `usuarios`.`tipo_usuario` AS `tipo_usuario`, `usuarios`.`revisado` AS `revisado`, `usuarios`.`fecha_registro` AS `fecha_registro` FROM `usuarios` WHERE `usuarios`.`estado` = 'pendiente' ;

--
-- Restricciones para tablas volcadas
--

--
-- Filtros para la tabla `registros`
--
ALTER TABLE `registros`
  ADD CONSTRAINT `fk_registros_personal` FOREIGN KEY (`registrado_por`) REFERENCES `usuarios` (`id_usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_registros_usuario` FOREIGN KEY (`persona_id`) REFERENCES `usuarios` (`id_usuario`) ON UPDATE CASCADE;
COMMIT;

/*!40101 SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT */;
/*!40101 SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS */;
/*!40101 SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION */;
