//! Repositorio en memoria, solo para pruebas. Cumple el mismo contrato que el
//! de PostgreSQL, con un reloj propio para que los cursores sean predecibles.

use std::{collections::HashMap, sync::Mutex};

use chrono::{DateTime, Utc};

use super::{InsertOutcome, Lap, RaceRepository, RepositoryError, StoredLap};

#[derive(Default)]
pub struct InMemoryRepository {
    laps: Mutex<Vec<StoredLap>>,
}

/// Instante del servidor tras la escritura número `n`.
pub fn tick(n: i64) -> DateTime<Utc> {
    DateTime::from_timestamp(1_800_000_000 + n, 0).unwrap()
}

impl RaceRepository for InMemoryRepository {
    async fn insert_laps(&self, laps: &[Lap]) -> Result<Vec<InsertOutcome>, RepositoryError> {
        let mut saved = self.laps.lock().unwrap();
        Ok(laps
            .iter()
            .map(|lap| match saved.iter().find(|s| s.lap.id == lap.id) {
                Some(existing) => InsertOutcome::AlreadyExists(existing.lap.clone()),
                None => {
                    let updated_at = tick(saved.len() as i64 + 1);
                    saved.push(StoredLap {
                        lap: lap.clone(),
                        updated_at,
                    });
                    InsertOutcome::Created
                }
            })
            .collect())
    }

    async fn best_laps(&self, track_id: &str) -> Result<Vec<StoredLap>, RepositoryError> {
        let mut best: HashMap<String, StoredLap> = HashMap::new();
        for s in self.laps.lock().unwrap().iter() {
            if s.lap.track_id != track_id {
                continue;
            }
            let key = |x: &StoredLap| (x.lap.lap_ms, x.lap.recorded_at, x.lap.id);
            match best.get(&s.lap.pilot_id) {
                Some(current) if key(current) <= key(s) => {}
                _ => {
                    best.insert(s.lap.pilot_id.clone(), s.clone());
                }
            }
        }
        Ok(best.into_values().collect())
    }
}
