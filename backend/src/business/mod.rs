//! Capa de negocio: reglas de la carrera, sin HTTP ni SQL.
//! No importa axum ni sqlx, y por eso se prueba en milisegundos sin PostgreSQL.

mod model;
mod points;
mod repository;
mod service;

pub use model::{Lap, LeaderboardEntry, StoredLap};
pub use repository::{InsertOutcome, RaceRepository, RepositoryError};
pub use service::{LapStatus, RaceError, RaceService};

#[cfg(test)]
pub mod memory;
#[cfg(test)]
mod tests;
