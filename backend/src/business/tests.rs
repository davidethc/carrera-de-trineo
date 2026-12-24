use chrono::Duration;
use uuid::Uuid;

use super::{
    memory::{InMemoryRepository, tick},
    *,
};

fn service() -> RaceService<InMemoryRepository> {
    RaceService::new(InMemoryRepository::default())
}

fn lap(pilot: &str, lap_ms: i64) -> Lap {
    Lap {
        id: Uuid::new_v4(),
        pilot_id: pilot.into(),
        track_id: "bahia-aurora".into(),
        lap_ms,
        recorded_at: tick(0),
    }
}

async fn table(s: &RaceService<InMemoryRepository>) -> Vec<(u32, String, i64, u32)> {
    s.leaderboard("bahia-aurora", None)
        .await
        .unwrap()
        .into_iter()
        .map(|e| (e.position, e.pilot_id, e.best_lap_ms, e.points))
        .collect()
}

#[tokio::test]
async fn el_minimo_es_inclusivo() {
    let s = service();
    assert!(matches!(
        s.register_lap(lap("nilo", 39_999)).await,
        Err(RaceError::Invalid(_))
    ));
    assert!(s.register_lap(lap("nilo", 40_000)).await.unwrap());
}

#[tokio::test]
async fn repetir_el_mismo_uuid_no_duplica() {
    let s = service();
    let mut l = lap("nilo", 50_000);
    l.recorded_at += Duration::nanoseconds(1_234); // más fino que PostgreSQL
    assert!(s.register_lap(l.clone()).await.unwrap());
    assert!(!s.register_lap(l).await.unwrap());
    assert_eq!(table(&s).await.len(), 1);
}

#[tokio::test]
async fn el_mismo_uuid_con_otros_datos_es_conflicto() {
    let s = service();
    let original = lap("nilo", 50_000);
    s.register_lap(original.clone()).await.unwrap();
    let altered = Lap {
        lap_ms: 41_000,
        ..original
    };
    assert!(matches!(
        s.register_lap(altered).await,
        Err(RaceError::Conflict)
    ));
    assert_eq!(table(&s).await[0].2, 50_000);
}

#[tokio::test]
async fn una_vuelta_mala_no_bloquea_el_lote() {
    let s = service();
    let good = lap("nilo", 50_000);
    let result = s
        .sync_batch(vec![lap("brasa", 10), good.clone(), good, lap("", 50_000)])
        .await
        .unwrap();
    assert!(matches!(result[0], LapStatus::Rejected(_)));
    assert_eq!(result[1], LapStatus::Created);
    assert_eq!(result[2], LapStatus::Duplicate);
    assert!(matches!(result[3], LapStatus::Rejected(_)));
}

#[tokio::test]
async fn limita_el_tamano_del_lote() {
    let laps = (0..501).map(|_| lap("nilo", 50_000)).collect();
    assert!(matches!(
        service().sync_batch(laps).await,
        Err(RaceError::Invalid(_))
    ));
}

#[tokio::test]
async fn clasifica_por_mejor_tiempo_y_reparte_puntos() {
    let s = service();
    for (pilot, ms) in [
        ("nilo", 60_000),
        ("brasa", 55_000),
        ("nilo", 50_000),
        ("bruma", 58_000),
    ] {
        s.register_lap(lap(pilot, ms)).await.unwrap();
    }
    assert_eq!(
        table(&s).await,
        [
            (1, "nilo".into(), 50_000, 25),
            (2, "brasa".into(), 55_000, 18),
            (3, "bruma".into(), 58_000, 15),
        ]
    );
}

#[tokio::test]
async fn en_empate_gana_quien_lo_marco_antes() {
    let s = service();
    let late = Lap {
        recorded_at: tick(9),
        ..lap("brasa", 50_000)
    };
    s.register_lap(late).await.unwrap();
    s.register_lap(lap("nilo", 50_000)).await.unwrap(); // llega tarde, se corrió antes
    assert_eq!(table(&s).await[0].1, "nilo");
}

#[tokio::test]
async fn el_cursor_incluye_a_los_adelantados_y_omite_al_resto() {
    let s = service();
    s.register_lap(lap("nilo", 50_000)).await.unwrap(); // tick 1
    s.register_lap(lap("brasa", 60_000)).await.unwrap(); // tick 2
    s.register_lap(lap("bruma", 55_000)).await.unwrap(); // tick 3: adelanta a brasa

    let delta = s.leaderboard("bahia-aurora", Some(tick(2))).await.unwrap();
    let rows: Vec<_> = delta
        .iter()
        .map(|e| (e.position, e.pilot_id.as_str()))
        .collect();
    assert_eq!(rows, [(2, "bruma"), (3, "brasa")]);

    let none = s.leaderboard("bahia-aurora", Some(tick(3))).await.unwrap();
    assert!(none.is_empty());
}

/// Convierte la regla de arquitectura en una prueba que falla si se rompe.
#[test]
fn el_negocio_no_importa_axum_ni_sqlx() {
    let dir = concat!(env!("CARGO_MANIFEST_DIR"), "/src/business");
    for file in std::fs::read_dir(dir).unwrap() {
        let path = file.unwrap().path();
        let code = std::fs::read_to_string(&path).unwrap();
        for krate in ["axum", "sqlx"] {
            let used = code.lines().any(|line| {
                let line = line.trim();
                !line.starts_with("//")
                    && (line.contains(&format!("{krate}::"))
                        || line.contains(&format!("use {krate}")))
            });
            assert!(!used, "{} usa {krate}", path.display());
        }
    }
}
