//! Capa de presentación: traduce HTTP/JSON a llamadas al negocio y de vuelta.
//! Aquí se eligen los códigos de estado, pero no se decide si una vuelta vale.

mod dto;
mod error;
mod handlers;

use std::sync::Arc;

use axum::{
    Router,
    routing::{get, post},
};

use crate::business::{RaceRepository, RaceService};

/// Es genérico sobre el repositorio para probar las rutas sin PostgreSQL.
pub fn router<R: RaceRepository>(service: Arc<RaceService<R>>) -> Router {
    Router::new()
        .route("/health", get(|| async { "ok" }))
        .route("/laps", post(handlers::create_lap::<R>))
        .route("/sync/batch", post(handlers::sync_batch::<R>))
        .route("/leaderboard", get(handlers::leaderboard::<R>))
        .with_state(service)
}

#[cfg(test)]
mod tests;
