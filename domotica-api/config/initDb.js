const { getPool } = require('./db');

async function initDb() {
  const pool = await getPool();

  await pool.request().query(`
    IF OBJECT_ID('dbo.CodigosRecuperacion', 'U') IS NULL
    BEGIN
      CREATE TABLE dbo.CodigosRecuperacion (
        Id INT IDENTITY(1,1) PRIMARY KEY,
        Email VARCHAR(150) NOT NULL,
        CodigoHash VARCHAR(100) NOT NULL,
        Expira DATETIME NOT NULL,
        Usado BIT NOT NULL DEFAULT 0,
        Intentos INT NOT NULL DEFAULT 0,
        Creado DATETIME NOT NULL DEFAULT GETDATE()
      )
    END
  `);

  console.log('✅ Tabla CodigosRecuperacion lista');
}

module.exports = { initDb };