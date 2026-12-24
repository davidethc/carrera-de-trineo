//! Casos de uso. Las invariantes viven aquí para que se cumplan igual si la
//! vuelta llega por POST /laps, por un lote o por una entrada futura.

use chrono::{DateTime, SubsecRound, Utc};

use super::{
    model::{Lap, LeaderboardEntry},
    points,
    repository::{InsertOutcome, RaceRepository, RepositoryError},
};

/// Ningún circuito se puede completar por debajo: sería trampa o dato corrupto.
pub const MIN_LAP_MS: i64 = 40_000;
pub const MAX_BATCH: usize = 500;
const MAX_ID_LEN: usize = 64;

#[derive(Debug)]
pub enum RaceError {
    Invalid(String),
    /// Mismo UUID con datos distintos: no es un reintento, es otra vuelta.
    Conflict,
    Repository(RepositoryError),
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum LapStatus {
    Created,
    /// Reintento de una vuelta ya guardada. Para el móvil cuenta como éxito.
    Duplicate,
    Rejected(String),
}

pub struct RaceService<R> {
    repository: R,
}

impl<R: RaceRepository> RaceService<R> {
    pub fn new(repository: R) -> Self {
        Self { repository }
    }

    /// Devuelve `true` si la vuelta es nueva y `false` si era un reintento.
    pub async fn register_lap(&self, lap: Lap) -> Result<bool, RaceError> {
        let lap = normalize(lap);
        validate(&lap).map_err(RaceError::Invalid)?;
        let outcomes = self
            .repository
            .insert_laps(std::slice::from_ref(&lap))
            .await
            .map_err(RaceError::Repository)?;
        match outcomes.into_iter().next() {
            Some(InsertOutcome::Created) => Ok(true),
            Some(InsertOutcome::AlreadyExists(saved)) if saved == lap => Ok(false),
            Some(InsertOutcome::AlreadyExists(_)) => Err(RaceError::Conflict),
            None => Err(RaceError::Repository(RepositoryError(
                "el repositorio no devolvió resultado".into(),
            ))),
        }
    }

    /// Una vuelta inválida no bloquea a las demás: si lo hiciera, un solo dato
    /// corrupto dejaría al móvil sin poder sincronizar nunca.
    pub async fn sync_batch(&self, laps: Vec<Lap>) -> Result<Vec<LapStatus>, RaceError> {
        if laps.len() > MAX_BATCH {
            return Err(RaceError::Invalid(format!(
                "el lote admite como máximo {MAX_BATCH} vueltas"
            )));
        }
        let laps: Vec<Lap> = laps.into_iter().map(normalize).collect();
        let checks: Vec<Result<(), String>> = laps.iter().map(validate).collect();
        let valid: Vec<Lap> = laps
            .iter()
            .zip(&checks)
            .filter(|(_, check)| check.is_ok())
            .map(|(lap, _)| lap.clone())
            .collect();

        let outcomes = if valid.is_empty() {
            Vec::new()
        } else {
            self.repository
                .insert_laps(&valid)
                .await
                .map_err(RaceError::Repository)?
        };
        if outcomes.len() != valid.len() {
            return Err(RaceError::Repository(RepositoryError(
                "el repositorio devolvió resultados incompletos".into(),
            )));
        }

        let mut outcomes = outcomes.into_iter();
        Ok(laps
            .iter()
            .zip(checks)
            .map(|(lap, check)| match check {
                Err(reason) => LapStatus::Rejected(reason),
                Ok(()) => match outcomes.next() {
                    Some(InsertOutcome::AlreadyExists(saved)) if saved != *lap => {
                        LapStatus::Rejected("ese id ya pertenece a otra vuelta".into())
                    }
                    Some(InsertOutcome::AlreadyExists(_)) => LapStatus::Duplicate,
                    _ => LapStatus::Created,
                },
            })
            .collect())
    }

    /// Clasificación ordenada. Con `updated_after`, solo las filas que cambiaron.
    pub async fn leaderboard(
        &self,
        track_id: &str,
        updated_after: Option<DateTime<Utc>>,
    ) -> Result<Vec<LeaderboardEntry>, RaceError> {
        validate_id("track_id", track_id).map_err(RaceError::Invalid)?;
        let mut best = self
            .repository
            .best_laps(track_id)
            .await
            .map_err(RaceError::Repository)?;
        // Desempate: gana quien marcó antes el tiempo; luego, orden estable.
        best.sort_by(|a, b| {
            (a.lap.lap_ms, a.lap.recorded_at, &a.lap.pilot_id).cmp(&(
                b.lap.lap_ms,
                b.lap.recorded_at,
                &b.lap.pilot_id,
            ))
        });

        // Un piloto baja de puesto cuando alguien lo adelanta, aunque él no haya
        // corrido. Por eso cada fila hereda la fecha más reciente de las que
        // tiene por encima: sin esto, el móvil se quedaría con puestos viejos.
        let mut changed_at = DateTime::<Utc>::MIN_UTC;
        let entries = best.into_iter().enumerate().map(|(index, stored)| {
            changed_at = changed_at.max(stored.updated_at);
            LeaderboardEntry {
                position: index as u32 + 1,
                pilot_id: stored.lap.pilot_id,
                best_lap_ms: stored.lap.lap_ms,
                points: points::for_position(index + 1),
                changed_at,
            }
        });
        Ok(entries
            .filter(|entry| updated_after.is_none_or(|after| entry.changed_at > after))
            .collect())
    }
}

/// PostgreSQL guarda microsegundos. Sin recortar, un reintento con nanosegundos
/// parecería una vuelta distinta.
fn normalize(mut lap: Lap) -> Lap {
    lap.recorded_at = lap.recorded_at.trunc_subsecs(6);
    lap
}

fn validate(lap: &Lap) -> Result<(), String> {
    if lap.lap_ms < MIN_LAP_MS {
        return Err(format!("lap_ms debe ser al menos {MIN_LAP_MS}"));
    }
    validate_id("pilot_id", &lap.pilot_id)?;
    validate_id("track_id", &lap.track_id)
}

fn validate_id(field: &str, value: &str) -> Result<(), String> {
    let ok = !value.is_empty()
        && value.len() <= MAX_ID_LEN
        && value
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || b == b'-' || b == b'_');
    if ok {
        Ok(())
    } else {
        Err(format!(
            "{field} debe tener de 1 a {MAX_ID_LEN} letras, números, '-' o '_'"
        ))
    }
}
