import 'dart:convert';
import 'dart:ui';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

// ============================================================
// COLORES Y AJUSTES RÁPIDOS
// ============================================================
const Color azulMarino = Color(0xFF0D2B6B);
const Color colorFondo = Color(0xFFEAF1FB);

const double tamanoSello = 130; // tamaño del sello
const double escalaLlama = 1.1; // 1.0 = normal, más alto = más grande
const double margenSuperiorLlama = 110; // baja o sube la llama
const double espacioInferior = 12; // separación con el borde de abajo

void main() {
  runApp(const MiApp());
}

class MiApp extends StatelessWidget {
  const MiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'mi_app',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: azulMarino),
      ),
      home: const LoginPage(),
    );
  }
}

// ============================================================
// CONEXIÓN CON LA API
// ============================================================
class ApiResultado {
  final bool ok;
  final String mensaje;
  final Map<String, dynamic> datos;

  ApiResultado({
    required this.ok,
    required this.mensaje,
    required this.datos,
  });
}

class ApiService {
  // Si pruebas en un celular físico, pon aquí la IP de tu PC. Ejemplo: '192.168.1.15'
  static const String ipPc = '';

  static String get baseUrl {
    if (ipPc.isNotEmpty) return 'http://$ipPc:3000/api/auth';
    if (kIsWeb) return 'http://localhost:3000/api/auth';
    return 'http://10.0.2.2:3000/api/auth'; // emulador Android
  }

  static Future<ApiResultado> _post(
    String ruta,
    Map<String, dynamic> cuerpo,
  ) async {
    try {
      final resp = await http
          .post(
            Uri.parse('$baseUrl/$ruta'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(cuerpo),
          )
          .timeout(const Duration(seconds: 10));

      Map<String, dynamic> datos = {};
      if (resp.body.isNotEmpty) {
        datos = jsonDecode(resp.body) as Map<String, dynamic>;
      }

      return ApiResultado(
        ok: resp.statusCode >= 200 && resp.statusCode < 300,
        mensaje: (datos['mensaje'] ?? 'Respuesta inesperada del servidor')
            .toString(),
        datos: datos,
      );
    } catch (e) {
      return ApiResultado(
        ok: false,
        mensaje:
            'No se pudo conectar con el servidor. Verifica que la API esté encendida.',
        datos: {},
      );
    }
  }

  static Future<ApiResultado> login(String email, String password) {
    return _post('login', {'email': email, 'password': password});
  }

  static Future<ApiResultado> registrar(
    String nombre,
    String email,
    String password,
  ) {
    return _post('register', {
      'nombre': nombre,
      'email': email,
      'password': password,
    });
  }

  static Future<ApiResultado> pedirCodigo(String email) {
    return _post('forgot-password', {'email': email});
  }

  static Future<ApiResultado> cambiarPassword(
    String email,
    String codigo,
    String password,
  ) {
    return _post('reset-password', {
      'email': email,
      'codigo': codigo,
      'password': password,
    });
  }
}

// ============================================================
// WIDGETS COMPARTIDOS
// ============================================================
void mostrarMensaje(BuildContext context, String texto, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(texto),
      backgroundColor: error ? Colors.red.shade700 : azulMarino,
    ),
  );
}

InputDecoration decoracionCampo({
  required String hint,
  required IconData icono,
  Widget? sufijo,
}) {
  return InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(color: Colors.blueGrey.shade300),
    prefixIcon: Icon(icono, color: Colors.blue.shade400),
    suffixIcon: sufijo,
    filled: true,
    fillColor: Colors.white.withOpacity(0.95),
    contentPadding: const EdgeInsets.symmetric(vertical: 16),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide.none,
    ),
    errorStyle: const TextStyle(color: Colors.red),
  );
}

class EtiquetaCampo extends StatelessWidget {
  final String texto;
  const EtiquetaCampo(this.texto, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        texto,
        style: const TextStyle(
          color: azulMarino,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class BotonPrincipal extends StatelessWidget {
  final String texto;
  final bool cargando;
  final VoidCallback onPressed;

  const BotonPrincipal({
    super.key,
    required this.texto,
    required this.cargando,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton(
        onPressed: cargando ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: azulMarino,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: cargando
            ? const SizedBox(
                height: 22,
                width: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Text(
                texto,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
      ),
    );
  }
}

// Pantalla base: llama de fondo, título + sello, tarjeta de cristal y pie de la ESPOCH
class AuthLayout extends StatelessWidget {
  final String titulo;
  final Widget tarjeta;
  final bool mostrarAtras;

  const AuthLayout({
    super.key,
    required this.titulo,
    required this.tarjeta,
    this.mostrarAtras = false,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: colorFondo,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Llama: completa, centrada y a todo color
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.only(top: margenSuperiorLlama),
              child: Align(
                alignment: Alignment.topCenter,
                child: Transform.scale(
                  scale: escalaLlama,
                  alignment: Alignment.topCenter,
                  child: Image.asset(
                    'assets/images/images.jpg',
                    width: double.infinity,
                    fit: BoxFit.fitWidth,
                    color: colorFondo,
                    colorBlendMode: BlendMode.multiply,
                  ),
                ),
              ),
            ),
          ),

          // Contenido
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints:
                        BoxConstraints(minHeight: constraints.maxHeight),
                    child: IntrinsicHeight(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 12,
                        ),
                        child: Column(
                          children: [
                            _encabezado(context),
                            const Spacer(),
                            _tarjetaCristal(),
                            const SizedBox(height: 16),
                            _pieEspoch(),
                            const SizedBox(height: espacioInferior),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _encabezado(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (mostrarAtras)
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back_ios_new, color: azulMarino),
          ),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Mi Casa Domótica',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: azulMarino,
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  titulo,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: azulMarino,
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        _sello(),
      ],
    );
  }

  Widget _sello() {
    return Container(
      width: tamanoSello,
      height: tamanoSello,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.25),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipOval(
        child: Image.asset(
          'assets/images/sello_espcoh.jpg',
          fit: BoxFit.cover,
          filterQuality: FilterQuality.high,
        ),
      ),
    );
  }

  Widget _tarjetaCristal() {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 3, sigmaY: 3),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.55),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.white.withOpacity(0.8)),
              ),
              child: tarjeta,
            ),
          ),
        ),
      ),
    );
  }

  Widget _pieEspoch() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.88),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.12),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.add, color: Color(0xFF2F5BFF), size: 48),
          SizedBox(width: 10),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ESCUELA SUPERIOR',
                  style: TextStyle(
                    fontFamily: 'Times New Roman',
                    fontFamilyFallback: ['Times', 'serif'],
                    color: azulMarino,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.2,
                  ),
                ),
                Text(
                  'POLITÉCNICA',
                  style: TextStyle(
                    fontFamily: 'Times New Roman',
                    fontFamilyFallback: ['Times', 'serif'],
                    color: azulMarino,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.2,
                  ),
                ),
                Text(
                  'DE CHIMBORAZO',
                  style: TextStyle(
                    fontFamily: 'Times New Roman',
                    fontFamilyFallback: ['Times', 'serif'],
                    color: azulMarino,
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// PANTALLA: INICIAR SESIÓN
// ============================================================
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _ocultarPassword = true;
  bool _cargando = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _iniciarSesion() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _cargando = true);

    final resultado = await ApiService.login(
      _emailController.text.trim(),
      _passwordController.text,
    );

    if (!mounted) return;
    setState(() => _cargando = false);

    if (resultado.ok) {
      final usuario = resultado.datos['usuario'] as Map<String, dynamic>;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => HomePage(
            nombre: usuario['nombre'].toString(),
            email: usuario['email'].toString(),
            token: resultado.datos['token'].toString(),
          ),
        ),
      );
    } else {
      mostrarMensaje(context, resultado.mensaje, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      titulo: 'Iniciar sesión',
      tarjeta: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const EtiquetaCampo('Correo electrónico'),
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: decoracionCampo(
                hint: 'usuario@correo.com',
                icono: Icons.mail_outline,
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Ingresa tu correo';
                }
                if (!value.contains('@')) {
                  return 'Correo no válido';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            const EtiquetaCampo('Contraseña'),
            TextFormField(
              controller: _passwordController,
              obscureText: _ocultarPassword,
              decoration: decoracionCampo(
                hint: '••••••••',
                icono: Icons.lock_outline,
                sufijo: IconButton(
                  icon: Icon(
                    _ocultarPassword
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    color: Colors.blueGrey,
                  ),
                  onPressed: () {
                    setState(() => _ocultarPassword = !_ocultarPassword);
                  },
                ),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Ingresa tu contraseña';
                }
                if (value.length < 6) {
                  return 'Mínimo 6 caracteres';
                }
                return null;
              },
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const ForgotPasswordPage(),
                    ),
                  );
                },
                child: const Text(
                  '¿Olvidaste tu contraseña?',
                  style: TextStyle(color: azulMarino, fontSize: 12),
                ),
              ),
            ),
            const SizedBox(height: 4),
            BotonPrincipal(
              texto: 'Ingresar',
              cargando: _cargando,
              onPressed: _iniciarSesion,
            ),
            const SizedBox(height: 12),
            Center(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text(
                    '¿No tienes cuenta? ',
                    style: TextStyle(color: azulMarino, fontSize: 13),
                  ),
                  GestureDetector(
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const RegisterPage(),
                        ),
                      );
                    },
                    child: const Text(
                      'Regístrate gratis',
                      style: TextStyle(
                        color: azulMarino,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// PANTALLA: CREAR CUENTA
// ============================================================
class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _nombreController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmarController = TextEditingController();
  bool _ocultarPassword = true;
  bool _cargando = false;

  @override
  void dispose() {
    _nombreController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmarController.dispose();
    super.dispose();
  }

  Future<void> _registrar() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _cargando = true);

    final resultado = await ApiService.registrar(
      _nombreController.text.trim(),
      _emailController.text.trim(),
      _passwordController.text,
    );

    if (!mounted) return;
    setState(() => _cargando = false);

    if (resultado.ok) {
      Navigator.of(context).pop();
      mostrarMensaje(context, 'Cuenta creada. Ya puedes iniciar sesión');
    } else {
      mostrarMensaje(context, resultado.mensaje, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      titulo: 'Crear cuenta',
      mostrarAtras: true,
      tarjeta: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const EtiquetaCampo('Nombre completo'),
            TextFormField(
              controller: _nombreController,
              textCapitalization: TextCapitalization.words,
              decoration: decoracionCampo(
                hint: 'Tu nombre',
                icono: Icons.person_outline,
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Ingresa tu nombre';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            const EtiquetaCampo('Correo electrónico'),
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: decoracionCampo(
                hint: 'usuario@correo.com',
                icono: Icons.mail_outline,
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Ingresa tu correo';
                }
                if (!value.contains('@')) {
                  return 'Correo no válido';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            const EtiquetaCampo('Contraseña'),
            TextFormField(
              controller: _passwordController,
              obscureText: _ocultarPassword,
              decoration: decoracionCampo(
                hint: 'Mínimo 6 caracteres',
                icono: Icons.lock_outline,
                sufijo: IconButton(
                  icon: Icon(
                    _ocultarPassword
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    color: Colors.blueGrey,
                  ),
                  onPressed: () {
                    setState(() => _ocultarPassword = !_ocultarPassword);
                  },
                ),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Ingresa tu contraseña';
                }
                if (value.length < 6) {
                  return 'Mínimo 6 caracteres';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            const EtiquetaCampo('Confirmar contraseña'),
            TextFormField(
              controller: _confirmarController,
              obscureText: _ocultarPassword,
              decoration: decoracionCampo(
                hint: 'Repite tu contraseña',
                icono: Icons.lock_reset_outlined,
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Confirma tu contraseña';
                }
                if (value != _passwordController.text) {
                  return 'Las contraseñas no coinciden';
                }
                return null;
              },
            ),
            const SizedBox(height: 20),
            BotonPrincipal(
              texto: 'Crear cuenta',
              cargando: _cargando,
              onPressed: _registrar,
            ),
            const SizedBox(height: 12),
            Center(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text(
                    '¿Ya tienes cuenta? ',
                    style: TextStyle(color: azulMarino, fontSize: 13),
                  ),
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: const Text(
                      'Inicia sesión',
                      style: TextStyle(
                        color: azulMarino,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// PANTALLA: RECUPERAR CONTRASEÑA
// ============================================================
class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _formEmailKey = GlobalKey<FormState>();
  final _formCodigoKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _codigoController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmarController = TextEditingController();

  int _paso = 0; // 0 = pedir código, 1 = ingresar código y nueva contraseña
  bool _ocultarPassword = true;
  bool _cargando = false;

  @override
  void dispose() {
    _emailController.dispose();
    _codigoController.dispose();
    _passwordController.dispose();
    _confirmarController.dispose();
    super.dispose();
  }

  Future<void> _enviarCodigo() async {
    if (_paso == 0 && !_formEmailKey.currentState!.validate()) return;

    setState(() => _cargando = true);

    final resultado =
        await ApiService.pedirCodigo(_emailController.text.trim());

    if (!mounted) return;
    setState(() => _cargando = false);

    if (resultado.ok) {
      setState(() => _paso = 1);
      mostrarMensaje(context, resultado.mensaje);
    } else {
      mostrarMensaje(context, resultado.mensaje, error: true);
    }
  }

  Future<void> _cambiarPassword() async {
    if (!_formCodigoKey.currentState!.validate()) return;

    setState(() => _cargando = true);

    final resultado = await ApiService.cambiarPassword(
      _emailController.text.trim(),
      _codigoController.text.trim(),
      _passwordController.text,
    );

    if (!mounted) return;
    setState(() => _cargando = false);

    if (resultado.ok) {
      Navigator.of(context).pop();
      mostrarMensaje(context, resultado.mensaje);
    } else {
      mostrarMensaje(context, resultado.mensaje, error: true);
    }
  }

  Widget _pasoCorreo() {
    return Form(
      key: _formEmailKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Escribe tu correo y te enviaremos un código de 6 dígitos para cambiar tu contraseña.',
            style: TextStyle(color: azulMarino, fontSize: 13),
          ),
          const SizedBox(height: 16),
          const EtiquetaCampo('Correo electrónico'),
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            decoration: decoracionCampo(
              hint: 'usuario@correo.com',
              icono: Icons.mail_outline,
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Ingresa tu correo';
              }
              if (!value.contains('@')) {
                return 'Correo no válido';
              }
              return null;
            },
          ),
          const SizedBox(height: 20),
          BotonPrincipal(
            texto: 'Enviar código',
            cargando: _cargando,
            onPressed: _enviarCodigo,
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(
                'Volver a iniciar sesión',
                style: TextStyle(color: azulMarino, fontSize: 13),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pasoCodigo() {
    return Form(
      key: _formCodigoKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Enviamos un código a ${_emailController.text.trim()}. Vence en 15 minutos.',
            style: const TextStyle(color: azulMarino, fontSize: 13),
          ),
          const SizedBox(height: 16),
          const EtiquetaCampo('Código de 6 dígitos'),
          TextFormField(
            controller: _codigoController,
            keyboardType: TextInputType.number,
            maxLength: 6,
            decoration: decoracionCampo(
              hint: '123456',
              icono: Icons.pin_outlined,
            ).copyWith(counterText: ''),
            validator: (value) {
              if (value == null || value.trim().length != 6) {
                return 'Ingresa los 6 dígitos';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          const EtiquetaCampo('Nueva contraseña'),
          TextFormField(
            controller: _passwordController,
            obscureText: _ocultarPassword,
            decoration: decoracionCampo(
              hint: 'Mínimo 6 caracteres',
              icono: Icons.lock_outline,
              sufijo: IconButton(
                icon: Icon(
                  _ocultarPassword
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  color: Colors.blueGrey,
                ),
                onPressed: () {
                  setState(() => _ocultarPassword = !_ocultarPassword);
                },
              ),
            ),
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Ingresa tu nueva contraseña';
              }
              if (value.length < 6) {
                return 'Mínimo 6 caracteres';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          const EtiquetaCampo('Confirmar contraseña'),
          TextFormField(
            controller: _confirmarController,
            obscureText: _ocultarPassword,
            decoration: decoracionCampo(
              hint: 'Repite tu contraseña',
              icono: Icons.lock_reset_outlined,
            ),
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Confirma tu contraseña';
              }
              if (value != _passwordController.text) {
                return 'Las contraseñas no coinciden';
              }
              return null;
            },
          ),
          const SizedBox(height: 20),
          BotonPrincipal(
            texto: 'Cambiar contraseña',
            cargando: _cargando,
            onPressed: _cambiarPassword,
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: _cargando ? null : _enviarCodigo,
              child: const Text(
                'Reenviar código',
                style: TextStyle(color: azulMarino, fontSize: 13),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      titulo: 'Recuperar acceso',
      mostrarAtras: true,
      tarjeta: _paso == 0 ? _pasoCorreo() : _pasoCodigo(),
    );
  }
}

// ============================================================
// PANTALLA: INICIO (después de iniciar sesión)
// ============================================================
class HomePage extends StatelessWidget {
  final String nombre;
  final String email;
  final String token;

  const HomePage({
    super.key,
    required this.nombre,
    required this.email,
    required this.token,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: colorFondo,
      appBar: AppBar(
        backgroundColor: azulMarino,
        foregroundColor: Colors.white,
        title: const Text('Mi Casa Domótica'),
        actions: [
          IconButton(
            tooltip: 'Cerrar sesión',
            icon: const Icon(Icons.logout),
            onPressed: () {
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const LoginPage()),
                (route) => false,
              );
            },
          ),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.home_rounded, size: 80, color: azulMarino),
              const SizedBox(height: 16),
              Text(
                '¡Bienvenido, $nombre!',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: azulMarino,
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                email,
                style: const TextStyle(color: Colors.blueGrey, fontSize: 15),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
