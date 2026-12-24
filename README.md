# Carrera de Trineo

Juego arcade de trineos sobre hielo, jugable sin conexión. Guarda cada vuelta en el
teléfono y la sincroniza con un backend en Rust que reparte puntos estilo F1.
Personajes, circuitos y arte son originales.

[![Ver el video de la app en funcionamiento](docs/demo.jpg)](docs/demo.mp4)

- **Video (1:37):** [docs/demo.mp4](docs/demo.mp4). App real en el simulador de iPhone 17: carrera,
  guardado sin servidor, sincronización y puntos.
- **Validación para las tiendas:** [docs/VALIDACION.md](docs/VALIDACION.md)
- **Privacidad:** [PRIVACIDAD.md](PRIVACIDAD.md)

```
carrera-de-trineo/
├── docker-compose.yml        PostgreSQL + backend
├── docs/                     video y validación
├── art/
│   ├── build_art.py          modela y renderiza todo con Blender
│   ├── build_icon.py         icono de la app
│   └── trineo_*.glb          modelos 3D exportados
├── backend/
│   ├── migrations/           esquema SQL
│   └── src/
│       ├── main.rs           une las tres capas
│       ├── presentation/     HTTP y JSON (axum)
│       ├── business/         reglas, RaceService y trait RaceRepository
│       └── persistence/      PgRaceRepository (sqlx)
└── mobile/
    ├── assets/sprites/       imágenes generadas por Blender
    ├── lib/
    │   ├── domain/           pilotos y circuitos
    │   ├── data/             SQLite, sincronización, estado
    │   ├── game/             simulación y dibujo de la carrera
    │   └── ui/               inicio y clasificación
    ├── integration_test/     recorrido completo y grabación del video
    └── test/
```

## Arrancar

```bash
docker compose up -d --build          # API en http://127.0.0.1:8090
cd mobile && flutter run              # simulador de iOS o emulador de Android
```

Con un teléfono físico en la misma red wifi:

```bash
API_BIND=0.0.0.0 docker compose up -d
flutter run --dart-define=API_URL=http://IP_DE_TU_EQUIPO:8090
```

## Pruebas

```bash
cd backend && cargo test              # sin PostgreSQL
cd mobile && flutter test             # sin teléfono ni servidor
```

Recorrido completo en un simulador encendido, con un backend desechable que arranca apagado
(también graba la pantalla):

```bash
cd mobile && ./integration_test/video.sh UDID_DEL_SIMULADOR /tmp/demo.mp4
```

## Por qué cada regla vive en su capa

| Regla | Dónde | Motivo |
|---|---|---|
| Mínimo de 40 000 ms, puntos, orden y desempate | `business/` | Son el juego. Valen igual por `/laps`, por lote o por otra entrada futura |
| Reintento o choque de UUID | `business/` decide | La base de datos solo informa de que el id ya existía |
| Unicidad del UUID | clave primaria en `persistence/` | Solo la base de datos puede garantizarla con peticiones simultáneas |
| Códigos 201, 200, 409, 422 | `presentation/` | El negocio no sabe qué es HTTP |
| `sync_status` | SQLite del móvil | Es asunto del teléfono; el servidor no lo conoce |

Una prueba falla si `business/` importa `axum` o `sqlx`.

## API

| Ruta | Respuesta |
|---|---|
| `POST /laps` | 201 nueva, 200 repetida, 409 mismo id con otros datos, 422 inválida |
| `POST /sync/batch` | 200 con un resultado por vuelta: `created`, `duplicate` o `rejected` |
| `GET /leaderboard?track_id=&updated_after=` | Filas que cambiaron y `next_cursor` |

`next_cursor` es el valor que se envía como `updated_after` la siguiente vez. Si un piloto
baja de puesto porque lo adelantaron, su fila también se incluye.

## Blender

Blender no se ejecuta dentro del teléfono: genera los modelos y las imágenes, y Flutter
dibuja la carrera en perspectiva con ellas. Para rehacer el arte:

```bash
/Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup -P art/build_art.py
```

## Antes de publicarlo

La API no tiene usuarios ni autenticación: cualquiera que la alcance puede registrar
vueltas a nombre de otro piloto. También hacen falta HTTPS y una contraseña propia en
`POSTGRES_PASSWORD`.
