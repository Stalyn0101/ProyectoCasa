const express = require('express');
const router = express.Router();
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const crypto = require('crypto');
const { getPool, sql } = require('../config/db');
const { enviarCodigo } = require('../config/mail');

const JWT_SECRET = 'clave_secreta_super_segura_domotica_2026';

// RUTA 1: Registrar usuario (POST /api/auth/register)
router.post('/register', async (req, res) => {
  const { nombre, email, password } = req.body;

  if (!nombre || !email || !password) {
    return res.status(400).json({ mensaje: 'Todos los campos son obligatorios' });
  }

  if (password.length < 6) {
    return res.status(400).json({ mensaje: 'La contraseña debe tener mínimo 6 caracteres' });
  }

  try {
    const pool = await getPool();

    const existe = await pool.request()
      .input('Email', sql.VarChar, email)
      .query('SELECT Id FROM Usuarios WHERE Email = @Email');

    if (existe.recordset.length > 0) {
      return res.status(400).json({ mensaje: 'El correo ya está registrado' });
    }

    const salt = await bcrypt.genSalt(10);
    const passwordHash = await bcrypt.hash(password, salt);

    await pool.request()
      .input('Nombre', sql.VarChar, nombre)
      .input('Email', sql.VarChar, email)
      .input('Password', sql.VarChar, passwordHash)
      .query('INSERT INTO Usuarios (Nombre, Email, Password) VALUES (@Nombre, @Email, @Password)');

    res.status(201).json({ mensaje: 'Usuario registrado con éxito' });

  } catch (error) {
    console.error(error);
    res.status(500).json({ mensaje: 'Error en el servidor', error: error.message });
  }
});

// RUTA 2: Iniciar sesión (POST /api/auth/login)
router.post('/login', async (req, res) => {
  const { email, password } = req.body;

  if (!email || !password) {
    return res.status(400).json({ mensaje: 'Ingresa correo y contraseña' });
  }

  try {
    const pool = await getPool();

    const resultado = await pool.request()
      .input('Email', sql.VarChar, email)
      .query('SELECT Id, Nombre, Email, Password FROM Usuarios WHERE Email = @Email');

    if (resultado.recordset.length === 0) {
      return res.status(401).json({ mensaje: 'Correo o contraseña incorrectos' });
    }

    const usuario = resultado.recordset[0];

    const passwordValida = await bcrypt.compare(password, usuario.Password);
    if (!passwordValida) {
      return res.status(401).json({ mensaje: 'Correo o contraseña incorrectos' });
    }

    const token = jwt.sign(
      { id: usuario.Id, email: usuario.Email },
      JWT_SECRET,
      { expiresIn: '7d' }
    );

    res.json({
      mensaje: 'Login exitoso',
      token,
      usuario: {
        id: usuario.Id,
        nombre: usuario.Nombre,
        email: usuario.Email
      }
    });

  } catch (error) {
    console.error(error);
    res.status(500).json({ mensaje: 'Error en el servidor', error: error.message });
  }
});

// RUTA 3: Pedir código de recuperación (POST /api/auth/forgot-password)
router.post('/forgot-password', async (req, res) => {
  const { email } = req.body;

  if (!email) {
    return res.status(400).json({ mensaje: 'Ingresa tu correo' });
  }

  try {
    const pool = await getPool();

    const usuario = await pool.request()
      .input('Email', sql.VarChar, email)
      .query('SELECT Id FROM Usuarios WHERE Email = @Email');

    if (usuario.recordset.length > 0) {
      const codigo = String(crypto.randomInt(100000, 1000000));
      const codigoHash = await bcrypt.hash(codigo, 10);

      // Invalida códigos anteriores de este correo
      await pool.request()
        .input('Email', sql.VarChar, email)
        .query('UPDATE CodigosRecuperacion SET Usado = 1 WHERE Email = @Email AND Usado = 0');

      await pool.request()
        .input('Email', sql.VarChar, email)
        .input('Hash', sql.VarChar, codigoHash)
        .query(`INSERT INTO CodigosRecuperacion (Email, CodigoHash, Expira)
                VALUES (@Email, @Hash, DATEADD(MINUTE, 15, GETDATE()))`);

      await enviarCodigo(email, codigo);
    }

    // Misma respuesta exista o no el correo (no revela qué correos están registrados)
    res.json({ mensaje: 'Si el correo está registrado, te enviamos un código de 6 dígitos' });

  } catch (error) {
    console.error(error);
    res.status(500).json({ mensaje: 'No se pudo enviar el código', error: error.message });
  }
});

// RUTA 4: Cambiar contraseña con el código (POST /api/auth/reset-password)
router.post('/reset-password', async (req, res) => {
  const { email, codigo, password } = req.body;

  if (!email || !codigo || !password) {
    return res.status(400).json({ mensaje: 'Todos los campos son obligatorios' });
  }

  if (password.length < 6) {
    return res.status(400).json({ mensaje: 'La contraseña debe tener mínimo 6 caracteres' });
  }

  try {
    const pool = await getPool();

    const registro = await pool.request()
      .input('Email', sql.VarChar, email)
      .query(`SELECT TOP 1 Id, CodigoHash FROM CodigosRecuperacion
              WHERE Email = @Email AND Usado = 0 AND Expira > GETDATE() AND Intentos < 5
              ORDER BY Id DESC`);

    if (registro.recordset.length === 0) {
      return res.status(400).json({ mensaje: 'Código inválido o vencido. Pide uno nuevo' });
    }

    const fila = registro.recordset[0];

    const codigoValido = await bcrypt.compare(String(codigo), fila.CodigoHash);
    if (!codigoValido) {
      await pool.request()
        .input('Id', sql.Int, fila.Id)
        .query('UPDATE CodigosRecuperacion SET Intentos = Intentos + 1 WHERE Id = @Id');
      return res.status(400).json({ mensaje: 'Código incorrecto' });
    }

    const salt = await bcrypt.genSalt(10);
    const passwordHash = await bcrypt.hash(password, salt);

    await pool.request()
      .input('Email', sql.VarChar, email)
      .input('Password', sql.VarChar, passwordHash)
      .query('UPDATE Usuarios SET Password = @Password WHERE Email = @Email');

    await pool.request()
      .input('Id', sql.Int, fila.Id)
      .query('UPDATE CodigosRecuperacion SET Usado = 1 WHERE Id = @Id');

    res.json({ mensaje: 'Contraseña actualizada. Ya puedes iniciar sesión' });

  } catch (error) {
    console.error(error);
    res.status(500).json({ mensaje: 'Error en el servidor', error: error.message });
  }
});

module.exports = router;