//! Contrato JSON con el móvil, separado del dominio para poder evolucionar aparte.

use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use uuid::Uuid;

use crate::business::{Lap, LapStatus, LeaderboardEntry};

#[derive(Deserialize)]
pub struct LapRequest {
    pub id: Uuid,
    pub pilot_id: String,
    pub track_id: String,
    pub lap_ms: i64,
    pub recorded_at: DateTime<Utc>,
}

impl From<LapRequest> for Lap {
    fn from(r: LapRequest) -> Self {
        Lap {
            id: r.id,
            pilot_id: r.pilot_id,
            track_id: r.track_id,
            lap_ms: r.lap_ms,
            recorded_at: r.recorded_at,
        }
    }
}

#[derive(Deserialize)]
pub struct BatchRequest {
    pub laps: Vec<LapRequest>,
}

#[derive(Serialize)]
pub struct LapResult {
    pub id: Uuid,
    pub status: &'static str,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub reason: Option<String>,
}

impl LapResult {
    pub fn new(id: Uuid, status: LapStatus) -> Self {
        let (status, reason) = match status {
            LapStatus::Created => ("created", None),
            LapStatus::Duplicate => ("duplicate", None),
            LapStatus::Rejected(reason) => ("rejected", Some(reason)),
        };
        Self { id, status, reason }
    }
}

#[derive(Serialize)]
pub struct BatchResponse {
    pub results: Vec<LapResult>,
}

#[derive(Deserialize)]
pub struct LeaderboardQuery {
    pub track_id: String,
    pub updated_after: Option<DateTime<Utc>>,
}

#[derive(Serialize)]
pub struct EntryResponse {
    pub position: u32,
    pub pilot_id: String,
    pub best_lap_ms: i64,
    pub points: u32,
    pub changed_at: DateTime<Utc>,
}

impl From<LeaderboardEntry> for EntryResponse {
    fn from(e: LeaderboardEntry) -> Self {
        Self {
            position: e.position,
            pilot_id: e.pilot_id,
            best_lap_ms: e.best_lap_ms,
            points: e.points,
            changed_at: e.changed_at,
        }
    }
}

#[derive(Serialize)]
pub struct LeaderboardResponse {
    pub track_id: String,
    pub entries: Vec<EntryResponse>,
    /// Valor que el móvil debe enviar como `updated_after` la próxima vez.
    pub next_cursor: Option<DateTime<Utc>>,
}
