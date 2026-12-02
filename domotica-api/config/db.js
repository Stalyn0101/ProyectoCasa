const sql = require('mssql');

const config = {
  server: 'localhost',
  database: 'DomoticaDB',
  user: 'sa',
  password: '12345',
  port: 1433,
  options: {
    encrypt: false,
    trustServerCertificate: true,
    enableArithAbort: true
  }
};

let pool;
async function getPool() {
  if (!pool) {
    try {
      pool = await sql.connect(config);
      console.log('✅ Conectado a SQL Server (DomoticaDB)');
    } catch (error) {
      console.error('❌ Error conectando a SQL Server:', error.message);
      throw error;
    }
  }
  return pool;
}

module.exports = { getPool, sql };
