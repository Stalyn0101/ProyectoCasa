#include <Arduino.h>
#include <WiFi.h>
#include <WiFiClientSecure.h>
#include <PubSubClient.h>
#include <time.h>

// ================== CONFIGURACIÓN ==================
const char* WIFI_SSID = "FIDEL";
const char* WIFI_PASS = "CALDERON@2026";

const char* MQTT_HOST = "dc661442.ala.us-east-1.emqxsl.com";
const int   MQTT_PORT = 8883;
const char* MQTT_USER = "casa_domotica";
const char* MQTT_PASS = "123456";
const char* CLIENT_ID = "esp32-casa";

// true = valida el certificado (recomendado). false = solo para pruebas rápidas.
const bool VERIFICAR_CERTIFICADO = true;

// true  = el LED/relé se enciende con HIGH (LEDs normales)
// false = el módulo de relés se activa con LOW (muchos módulos de relés)
const bool ACTIVO_ALTO = true;

const char* CERTIFICADO_CA = R"EOF(
-----BEGIN CERTIFICATE-----
MIIDjjCCAnagAwIBAgIQAzrx5qcRqaC7KGSxHQn65TANBgkqhkiG9w0BAQsFADBh
MQswCQYDVQQGEwJVUzEVMBMGA1UEChMMRGlnaUNlcnQgSW5jMRkwFwYDVQQLExB3
d3cuZGlnaWNlcnQuY29tMSAwHgYDVQQDExdEaWdpQ2VydCBHbG9iYWwgUm9vdCBH
MjAeFw0xMzA4MDExMjAwMDBaFw0zODAxMTUxMjAwMDBaMGExCzAJBgNVBAYTAlVT
MRUwEwYDVQQKEwxEaWdpQ2VydCBJbmMxGTAXBgNVBAsTEHd3dy5kaWdpY2VydC5j
b20xIDAeBgNVBAMTF0RpZ2lDZXJ0IEdsb2JhbCBSb290IEcyMIIBIjANBgkqhkiG
9w0BAQEFAAOCAQ8AMIIBCgKCAQEAuzfNNNx7a8myaJCtSnX/RrohCgiN9RlUyfuI
2/Ou8jqJkTx65qsGGmvPrC3oXgkkRLpimn7Wo6h+4FR1IAWsULecYxpsMNzaHxmx
1x7e/dfgy5SDN67sH0NO3Xss0r0upS/kqbitOtSZpLYl6ZtrAGCSYP9PIUkY92eQ
q2EGnI/yuum06ZIya7XzV+hdG82MHauVBJVJ8zUtluNJbd134/tJS7SsVQepj5Wz
tCO7TG1F8PapspUwtP1MVYwnSlcUfIKdzXOS0xZKBgyMUNGPHgm+F6HmIcr9g+UQ
vIOlCsRnKPZzFBQ9RnbDhxSJITRNrw9FDKZJobq7nMWxM4MphQIDAQABo0IwQDAP
BgNVHRMBAf8EBTADAQH/MA4GA1UdDwEB/wQEAwIBhjAdBgNVHQ4EFgQUTiJUIBiV
5uNu5g/6+rkS7QYXjzkwDQYJKoZIhvcNAQELBQADggEBAGBnKJRvDkhj6zHd6mcY
1Yl9PMWLSn/pvtsrF9+wX3N3KjITOYFnQoQj8kVnNeyIv/iPsGEMNKSuIEyExtv4
NeF22d+mQrvHRAiGfzZ0JFrabA0UWTW98kndth/Jsw1HKj2ZL7tcu7XUIOGZX1NG
Fdtom/DzMNU+MeKNhJ7jitralj41E6Vf8PlwUHBHQRFXGU7Aj64GxJUTFy8bJZ91
8rGOmaFvE7FBcf6IKshPECBV1/MUReXgRPTqh5Uykw7+U0b6LJ3/iyK5S9kJRaTe
pLiaWN0bfVKfjllDiIGknibVb63dDcY3fe0Dkhvld1927jyNxF1WW6LZZm6zNTfl
MrY=
-----END CERTIFICATE-----
)EOF";

// ------------------------------------------------------------
// ZONAS: cada "luz" de la app es una zona con uno o varios pines.
// Las zonas pueden compartir pines (patio incluye los de entrada).
// Cada orden actúa solo sobre los pines de su zona; la última orden manda.
// Una zona se reporta como encendida cuando TODOS sus pines están encendidos.
// ------------------------------------------------------------
const int NUM_LUCES = 10;

struct Zona {
  const char* nombre;
  uint8_t cantidad;
  uint8_t pines[8];
};

const Zona ZONAS[NUM_LUCES] = {
  {"Luz sala 1",       1, {13}},                         // 1
  {"Luz sala 2",       1, {14}},                         // 2
  {"Luz cocina",       1, {16}},                         // 3
  {"Luz comedor",      1, {17}},                         // 4
  {"Luz dormitorio 1", 1, {25}},                         // 5
  {"Luz dormitorio 2", 1, {26}},                         // 6
  {"Luz pasillo",      1, {27}},                         // 7
  {"Luz jardin",       2, {4, 5}},                       // 8
  {"Luz entrada",      2, {15, 2}},                      // 9
  {"Luz patio",        7, {15, 2, 4, 18, 19, 21, 22}}    // 10
};
// ===================================================

const char* TOPIC_DISPONIBLE = "casa/esp32/estado";

WiFiClientSecure wifiClient;
PubSubClient mqtt(wifiClient);

bool estadoPin[40];                 // estado real de cada pin (por número de GPIO)
bool ultimoPublicado[NUM_LUCES];
bool yaPublicado[NUM_LUCES];

unsigned long ultimoIntentoMqtt = 0;
unsigned long ultimoIntentoWifi = 0;
unsigned long ultimoLatido = 0;
unsigned long ultimoResync = 0;
unsigned long tReportarEstados = 0;
bool reportarPendiente = false;

// ---------- Control de pines ----------
void ponerPin(int pin, bool encender) {
  estadoPin[pin] = encender;
  digitalWrite(pin, (encender == ACTIVO_ALTO) ? HIGH : LOW);
}

bool zonaEncendida(int z) {
  for (int i = 0; i < ZONAS[z].cantidad; i++) {
    if (!estadoPin[ZONAS[z].pines[i]]) return false;
  }
  return true;
}

void aplicarZona(int z, bool encender) {
  for (int i = 0; i < ZONAS[z].cantidad; i++) {
    ponerPin(ZONAS[z].pines[i], encender);
  }
}

// Enciende solo las zonas de la lista ("1,2,3,9" o "0" = ninguna) y apaga el resto
void aplicarEscena(const String& lista) {
  bool deseado[40];
  for (int i = 0; i < 40; i++) deseado[i] = false;

  int inicio = 0;
  while (inicio < (int)lista.length()) {
    int coma = lista.indexOf(',', inicio);
    if (coma < 0) coma = lista.length();
    int numero = lista.substring(inicio, coma).toInt();
    if (numero >= 1 && numero <= NUM_LUCES) {
      const Zona& zona = ZONAS[numero - 1];
      for (int i = 0; i < zona.cantidad; i++) deseado[zona.pines[i]] = true;
    }
    inicio = coma + 1;
  }

  // Aplica el resultado final de una vez (sin parpadeos intermedios)
  for (int z = 0; z < NUM_LUCES; z++) {
    for (int i = 0; i < ZONAS[z].cantidad; i++) {
      int pin = ZONAS[z].pines[i];
      ponerPin(pin, deseado[pin]);
    }
  }
}

// ---------- Reporte de estados ----------
// Publica el estado de una zona (con "retain": el broker lo recuerda para la app)
void publicarEstado(int z, bool forzar) {
  if (!mqtt.connected()) return;
  bool actual = zonaEncendida(z);
  if (!forzar && yaPublicado[z] && ultimoPublicado[z] == actual) return;

  String topic = "casa/luces/" + String(z + 1) + "/estado";
  if (mqtt.publish(topic.c_str(), actual ? "ON" : "OFF", true)) {
    ultimoPublicado[z] = actual;
    yaPublicado[z] = true;
  }
}

// Como las zonas comparten pines, un cambio puede afectar a otras zonas
void publicarCambios() {
  for (int z = 0; z < NUM_LUCES; z++) publicarEstado(z, false);
}

void publicarTodos() {
  for (int z = 0; z < NUM_LUCES; z++) publicarEstado(z, true);
}

// ---------- Órdenes que llegan por MQTT ----------
// casa/luces/N/set (ON/OFF), casa/luces/todas/set (ON/OFF), casa/luces/escena/set ("1,2,9" o "0")
void alRecibir(char* topic, byte* payload, unsigned int length) {
  String t = String(topic);
  String mensaje = "";
  for (unsigned int i = 0; i < length; i++) mensaje += (char)payload[i];
  mensaje.trim();
  mensaje.toUpperCase();

  Serial.printf("Recibido: %s = %s\n", topic, mensaje.c_str());

  const String prefijo = "casa/luces/";
  const String sufijo  = "/set";
  if (!t.startsWith(prefijo) || !t.endsWith(sufijo)) return;

  String id = t.substring(prefijo.length(), t.length() - sufijo.length());

  if (id == "escena") {
    aplicarEscena(mensaje);
    publicarCambios();
    return;
  }

  bool encender = (mensaje == "ON" || mensaje == "1");
  bool apagar   = (mensaje == "OFF" || mensaje == "0");
  if (!encender && !apagar) return;

  if (id == "todas") {
    for (int z = 0; z < NUM_LUCES; z++) aplicarZona(z, encender);
  } else {
    int numero = id.toInt();
    if (numero < 1 || numero > NUM_LUCES) return;
    aplicarZona(numero - 1, encender);
    Serial.printf("%s -> %s\n", ZONAS[numero - 1].nombre, encender ? "ON" : "OFF");
  }

  publicarCambios();
}

// Al arrancar enciende cada zona un instante, para comprobar el cableado
void probarLeds() {
  for (int z = 0; z < NUM_LUCES; z++) {
    aplicarZona(z, true);
    delay(150);
    aplicarZona(z, false);
  }
}

// ---------- WiFi ----------
void conectarWifi() {
  if (WiFi.status() == WL_CONNECTED) return;

  Serial.print("Conectando a WiFi");
  WiFi.mode(WIFI_STA);
  WiFi.setAutoReconnect(true);
  WiFi.begin(WIFI_SSID, WIFI_PASS);

  int intentos = 0;
  while (WiFi.status() != WL_CONNECTED && intentos < 40) {
    delay(500);
    Serial.print(".");
    intentos++;
  }

  if (WiFi.status() == WL_CONNECTED) {
    Serial.print("\nWiFi OK. IP del ESP32: ");
    Serial.println(WiFi.localIP());
  } else {
    Serial.println("\nNo se pudo conectar al WiFi. Reintentando...");
  }
}

// En el loop NO bloquea: reintenta cada 8 s sin congelar el programa
void mantenerWifi() {
  if (WiFi.status() == WL_CONNECTED) return;
  if (millis() - ultimoIntentoWifi < 8000) return;
  ultimoIntentoWifi = millis();
  Serial.println("WiFi caido, reconectando...");
  WiFi.disconnect();
  WiFi.begin(WIFI_SSID, WIFI_PASS);
}

// El certificado tiene fechas de validez, así que el ESP32 necesita la hora real
void sincronizarHora() {
  Serial.print("Sincronizando hora");
  configTime(0, 0, "pool.ntp.org", "time.nist.gov");

  time_t ahora = time(nullptr);
  int intentos = 0;
  while (ahora < 1700000000 && intentos < 30) {
    delay(500);
    Serial.print(".");
    ahora = time(nullptr);
    intentos++;
  }
  Serial.println(ahora >= 1700000000 ? " OK" : " no se pudo (se intentará igual)");
}

// ---------- MQTT ----------
void conectarMqtt() {
  if (WiFi.status() != WL_CONNECTED) return;

  Serial.print("Conectando al broker MQTT... ");

  // El último bloque es el "testamento": si el ESP32 se desconecta, el broker publica "offline"
  if (mqtt.connect(CLIENT_ID, MQTT_USER, MQTT_PASS, TOPIC_DISPONIBLE, 1, true, "offline")) {
    Serial.println("conectado");
    mqtt.publish(TOPIC_DISPONIBLE, "online", true);
    mqtt.subscribe("casa/luces/+/set");   // el + significa "cualquier número, todas o escena"

    // Reporta el estado real de las luces poco después de conectarse
    tReportarEstados = millis() + 1000;
    reportarPendiente = true;
  } else {
    Serial.printf("falló (código %d). Reintento en 5 s\n", mqtt.state());
  }
}

void setup() {
  Serial.begin(115200);
  delay(500);

  for (int i = 0; i < 40; i++) estadoPin[i] = false;
  for (int z = 0; z < NUM_LUCES; z++) {
    yaPublicado[z] = false;
    ultimoPublicado[z] = false;
    for (int i = 0; i < ZONAS[z].cantidad; i++) {
      pinMode(ZONAS[z].pines[i], OUTPUT);
      ponerPin(ZONAS[z].pines[i], false);
    }
  }
  probarLeds();

  conectarWifi();
  sincronizarHora();

  if (VERIFICAR_CERTIFICADO) {
    wifiClient.setCACert(CERTIFICADO_CA);
  } else {
    wifiClient.setInsecure();
  }

  mqtt.setServer(MQTT_HOST, MQTT_PORT);
  mqtt.setCallback(alRecibir);
  mqtt.setBufferSize(512);
  mqtt.setKeepAlive(30);

  conectarMqtt();
  ultimoIntentoMqtt = millis();
}

void loop() {
  mantenerWifi();
  if (WiFi.status() != WL_CONNECTED) return;

  if (!mqtt.connected()) {
    // Reintenta cada 5 s sin bloquear el resto del programa
    if (millis() - ultimoIntentoMqtt > 5000) {
      ultimoIntentoMqtt = millis();
      conectarMqtt();
    }
    return;
  }

  mqtt.loop();

  if (reportarPendiente && (long)(millis() - tReportarEstados) >= 0) {
    reportarPendiente = false;
    publicarTodos();
  }

  // Latido: cada 10 s repite "online" para que la app sepa que sigue vivo
  if (millis() - ultimoLatido > 10000) {
    ultimoLatido = millis();
    mqtt.publish(TOPIC_DISPONIBLE, "online", true);
  }

  // Cada 60 s repite el estado de las luces, por si a la app se le perdió algún mensaje
  if (millis() - ultimoResync > 60000) {
    ultimoResync = millis();
    publicarTodos();
  }
}