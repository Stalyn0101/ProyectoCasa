const nodemailer = require('nodemailer');

// Para enviar correos reales con Gmail:
// 1) Activa la verificación en 2 pasos en tu cuenta de Google
// 2) Crea una "Contraseña de aplicación" y pégala en MAIL_PASS
// Si los dejas vacíos, el código se muestra en la consola del servidor (modo prueba).
const MAIL_USER = '';
const MAIL_PASS = '';

async function enviarCodigo(destino, codigo) {
  if (!MAIL_USER || !MAIL_PASS) {
    console.log(`📧 [MODO PRUEBA] Código de recuperación para ${destino}: ${codigo}`);
    return;
  }

  const transporter = nodemailer.createTransport({
    service: 'gmail',
    auth: { user: MAIL_USER, pass: MAIL_PASS }
  });

  await transporter.sendMail({
    from: `"Mi Casa Domótica" <${MAIL_USER}>`,
    to: destino,
    subject: 'Código para recuperar tu contraseña',
    text: `Tu código de recuperación es: ${codigo}\n\nVence en 15 minutos. Si no lo pediste, ignora este mensaje.`
  });
}

module.exports = { enviarCodigo };