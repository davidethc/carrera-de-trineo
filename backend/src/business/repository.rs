//! Puerto de salida: el negocio declara QUÉ necesita guardar y leer.
//! persistence/ decide CÓMO. La dependencia apunta hacia el negocio.

use std::{fmt, future::Future};

use super::model::{Lap, StoredLap};

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum InsertOutcome {
    Created,
    /// El id ya existía. Devuelve lo guardado para que el negocio juzgue si es
    /// un reintento legítimo o un choque de ids.
    AlreadyExists(Lap),
}

/// Error técnico ya traducido: el negocio no conoce los tipos de sqlx.
#[derive(Debug)]
pub struct RepositoryError(pub String);

impl fmt::Display for RepositoryError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(&self.0)
    }
}

pub trait RaceRepository: Send + Sync + 'static {
    /// Inserta todo o nada, sin sobrescribir ids existentes. Devuelve un
    /// resultado por vuelta, en el mismo orden.
    fn insert_laps(
        &self,
        laps: &[Lap],
    ) -> impl Future<Output = Result<Vec<InsertOutcome>, RepositoryError>> + Send;

    /// La mejor vuelta de cada piloto en el circuito, sin orden garantizado.
    /// A igual tiempo, la que se registró antes.
    fn best_laps(
        &self,
        track_id: &str,
    ) -> impl Future<Output = Result<Vec<StoredLap>, RepositoryError>> + Send;
}
