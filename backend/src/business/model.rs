//! Entidades del dominio. No derivan Serialize: la forma del JSON es asunto de
//! presentation/, y así cambiar la API no obliga a tocar el negocio.

use chrono::{DateTime, Utc};
use uuid::Uuid;

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Lap {
    /// Lo crea el móvil al cruzar la meta, incluso sin conexión.
    pub id: Uuid,
    pub pilot_id: String,
    pub track_id: String,
    pub lap_ms: i64,
    pub recorded_at: DateTime<Utc>,
}

/// Vuelta ya guardada; `updated_at` lo pone el servidor.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct StoredLap {
    pub lap: Lap,
    pub updated_at: DateTime<Utc>,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct LeaderboardEntry {
    pub position: u32,
    pub pilot_id: String,
    pub best_lap_ms: i64,
    pub points: u32,
    /// Último momento en que pudo cambiar esta fila, incluida su posición.
    pub changed_at: DateTime<Utc>,
}
