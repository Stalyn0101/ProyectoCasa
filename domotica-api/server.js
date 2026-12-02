const express = require('express');
const cors = require('cors');
const { getPool } = require('./config/db');
const { initDb } = require('./config/initDb');

const authRoutes = require('./routes/auth');

const app = express();
const PORT = 3000;

app.use(cors());
app.use(express.json());

getPool()
  .then(() => initDb())
  .catch(err => console.log('Revisar configuración de SQL Server:', err.message));

app.get('/api/test', async (req, res) => {
  try {
    const pool = await getPool();
    const result = await pool.request().query('SELECT DB_NAME() AS BaseActual, GETDATE() AS FechaServidor');
    res.json({
      estado: 'OK',
      datos: result.recordset
    });
  } catch (error) {
    res.status(500).json({ estado: 'ERROR', detalle: error.message });
  }
});

app.use('/api/auth', authRoutes);

app.listen(PORT, '0.0.0.0', () => {
  console.log(`🚀 Servidor API corriendo en http://localhost:${PORT}`);
});