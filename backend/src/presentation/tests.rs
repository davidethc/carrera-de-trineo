//! Pruebas del contrato HTTP con el repositorio en memoria.

use std::sync::Arc;

use axum::{
    Router,
    body::Body,
    http::{Request, StatusCode},
};
use http_body_util::BodyExt;
use serde_json::{Value, json};
use tower::ServiceExt;

use super::router;
use crate::business::{RaceService, memory::InMemoryRepository};

fn app() -> Router {
    router(Arc::new(RaceService::new(InMemoryRepository::default())))
}

async fn call(app: &Router, method: &str, uri: &str, body: Value) -> (StatusCode, Value) {
    let request = Request::builder()
        .method(method)
        .uri(uri)
        .header("content-type", "application/json")
        .body(Body::from(body.to_string()))
        .unwrap();
    let response = app.clone().oneshot(request).await.unwrap();
    let status = response.status();
    let bytes = response.into_body().collect().await.unwrap().to_bytes();
    (
        status,
        serde_json::from_slice(&bytes).unwrap_or(Value::Null),
    )
}

fn lap(id: u8, pilot: &str, ms: i64) -> Value {
    json!({
        "id": format!("00000000-0000-4000-8000-0000000000{id:02}"),
        "pilot_id": pilot, "track_id": "bahia-aurora",
        "lap_ms": ms, "recorded_at": "2026-12-23T20:00:00.123Z"
    })
}

#[tokio::test]
async fn codigos_de_post_laps() {
    let app = app();
    let codes = [
        (lap(1, "nilo", 50_000), 201),
        (lap(1, "nilo", 50_000), 200),
        (lap(1, "nilo", 51_000), 409),
        (lap(2, "nilo", 39_999), 422),
    ];
    for (body, expected) in codes {
        assert_eq!(call(&app, "POST", "/laps", body).await.0.as_u16(), expected);
    }
}

#[tokio::test]
async fn sincroniza_y_descarga_solo_cambios() {
    let app = app();
    let body = json!({ "laps": [lap(1, "nilo", 50_000), lap(2, "brasa", 1)] });
    let (status, reply) = call(&app, "POST", "/sync/batch", body).await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(reply["results"][0]["status"], "created");
    assert_eq!(reply["results"][1]["status"], "rejected");

    let (_, full) = call(
        &app,
        "GET",
        "/leaderboard?track_id=bahia-aurora",
        Value::Null,
    )
    .await;
    assert_eq!(full["entries"][0]["points"], 25);
    let cursor = full["next_cursor"].as_str().unwrap();

    let uri = format!("/leaderboard?track_id=bahia-aurora&updated_after={cursor}");
    let (_, delta) = call(&app, "GET", &uri, Value::Null).await;
    assert_eq!(delta["entries"], json!([]));
    assert_eq!(delta["next_cursor"], cursor);
}
