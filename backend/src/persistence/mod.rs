//! Capa de persistencia: lo único que sabe de PostgreSQL. No valida reglas del
//! juego ni reparte puntos; guarda y recupera lo que el negocio le pide.

mod pg_race_repository;

pub use pg_race_repository::PgRaceRepository;
