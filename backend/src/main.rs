//! Punto de ensamblaje: el único sitio que conoce las tres capas a la vez.
//! presentation -> business <- persistence

mod business;
mod persistence;
mod presentation;

use std::{env, error::Error, sync::Arc};

use business::RaceService;
use persistence::PgRaceRepository;

#[tokio::main]
async fn main() -> Result<(), Box<dyn Error>> {
    let database_url = env::var("DATABASE_URL").map_err(|_| "falta la variable DATABASE_URL")?;
    let port = env::var("PORT").unwrap_or_else(|_| "8080".into());

    let repository = PgRaceRepository::connect(&database_url).await?;
    let service = Arc::new(RaceService::new(repository));

    let listener = tokio::net::TcpListener::bind(format!("0.0.0.0:{port}")).await?;
    println!("API escuchando en el puerto {port}");
    axum::serve(listener, presentation::router(service))
        .with_graceful_shutdown(shutdown())
        .await?;
    Ok(())
}

/// Docker detiene el contenedor con SIGTERM; Ctrl+C envía SIGINT.
async fn shutdown() {
    use tokio::signal::unix::{SignalKind, signal};
    let mut term = signal(SignalKind::terminate()).expect("no se pudo escuchar SIGTERM");
    tokio::select! {
        _ = term.recv() => {}
        _ = tokio::signal::ctrl_c() => {}
    }
}
