use chrono::{DateTime, Utc};
use sqlx::{FromRow, PgPool, postgres::PgPoolOptions};
use uuid::Uuid;

use crate::business::{InsertOutcome, Lap, RaceRepository, RepositoryError, StoredLap};

/// Identifica el candado que ordena las escrituras de vueltas.
const WRITE_LOCK: i64 = 7_401;

pub struct PgRaceRepository {
    pool: PgPool,
}

/// Forma de la fila. Se queda aquí para que renombrar una columna no llegue al negocio.
#[derive(FromRow)]
struct LapRow {
    id: Uuid,
    pilot_id: String,
    track_id: String,
    lap_ms: i64,
    recorded_at: DateTime<Utc>,
    updated_at: DateTime<Utc>,
}

impl From<LapRow> for StoredLap {
    fn from(row: LapRow) -> Self {
        StoredLap {
            lap: Lap {
                id: row.id,
                pilot_id: row.pilot_id,
                track_id: row.track_id,
                lap_ms: row.lap_ms,
                recorded_at: row.recorded_at,
            },
            updated_at: row.updated_at,
        }
    }
}

fn technical(error: sqlx::Error) -> RepositoryError {
    RepositoryError(error.to_string())
}

impl PgRaceRepository {
    pub async fn connect(url: &str) -> Result<Self, sqlx::Error> {
        let pool = PgPoolOptions::new()
            .max_connections(10)
            .connect(url)
            .await?;
        sqlx::migrate!().run(&pool).await?;
        Ok(Self { pool })
    }
}

impl RaceRepository for PgRaceRepository {
    async fn insert_laps(&self, laps: &[Lap]) -> Result<Vec<InsertOutcome>, RepositoryError> {
        let mut tx = self.pool.begin().await.map_err(technical)?;
        // Sin este candado, una transacción lenta podría confirmar un updated_at
        // anterior a un cursor que el móvil ya guardó, y ese cambio se perdería.
        sqlx::query("SELECT pg_advisory_xact_lock($1)")
            .bind(WRITE_LOCK)
            .execute(&mut *tx)
            .await
            .map_err(technical)?;

        let mut outcomes = Vec::with_capacity(laps.len());
        for lap in laps {
            // La clave primaria garantiza la unicidad aunque haya varias instancias.
            let inserted = sqlx::query(
                "INSERT INTO laps (id, pilot_id, track_id, lap_ms, recorded_at, updated_at)
                 VALUES ($1, $2, $3, $4, $5, clock_timestamp())
                 ON CONFLICT (id) DO NOTHING",
            )
            .bind(lap.id)
            .bind(&lap.pilot_id)
            .bind(&lap.track_id)
            .bind(lap.lap_ms)
            .bind(lap.recorded_at)
            .execute(&mut *tx)
            .await
            .map_err(technical)?
            .rows_affected();

            outcomes.push(if inserted == 1 {
                InsertOutcome::Created
            } else {
                let row: LapRow = sqlx::query_as("SELECT * FROM laps WHERE id = $1")
                    .bind(lap.id)
                    .fetch_one(&mut *tx)
                    .await
                    .map_err(technical)?;
                InsertOutcome::AlreadyExists(StoredLap::from(row).lap)
            });
        }
        tx.commit().await.map_err(technical)?;
        Ok(outcomes)
    }

    async fn best_laps(&self, track_id: &str) -> Result<Vec<StoredLap>, RepositoryError> {
        // Elegir la mejor vuelta por piloto en SQL evita traer todo el historial.
        // El orden entre pilotos y los puntos los pone el negocio.
        let rows: Vec<LapRow> = sqlx::query_as(
            "SELECT DISTINCT ON (pilot_id) * FROM laps
             WHERE track_id = $1
             ORDER BY pilot_id, lap_ms, recorded_at, id",
        )
        .bind(track_id)
        .fetch_all(&self.pool)
        .await
        .map_err(technical)?;
        Ok(rows.into_iter().map(Into::into).collect())
    }
}
