use std::sync::Arc;

use axum::{
    Json,
    extract::{Query, State},
    http::StatusCode,
};

use super::{
    dto::{
        BatchRequest, BatchResponse, LapRequest, LapResult, LeaderboardQuery, LeaderboardResponse,
    },
    error::ApiError,
};
use crate::business::{LapStatus, RaceRepository, RaceService};

type Service<R> = State<Arc<RaceService<R>>>;

/// 201 si es nueva, 200 si es un reintento: ambos son éxito para el cliente.
pub async fn create_lap<R: RaceRepository>(
    State(service): Service<R>,
    Json(body): Json<LapRequest>,
) -> Result<(StatusCode, Json<LapResult>), ApiError> {
    let id = body.id;
    let created = service.register_lap(body.into()).await.map_err(ApiError)?;
    let (code, status) = if created {
        (StatusCode::CREATED, LapStatus::Created)
    } else {
        (StatusCode::OK, LapStatus::Duplicate)
    };
    Ok((code, Json(LapResult::new(id, status))))
}

pub async fn sync_batch<R: RaceRepository>(
    State(service): Service<R>,
    Json(body): Json<BatchRequest>,
) -> Result<Json<BatchResponse>, ApiError> {
    let ids: Vec<_> = body.laps.iter().map(|lap| lap.id).collect();
    let laps = body.laps.into_iter().map(Into::into).collect();
    let statuses = service.sync_batch(laps).await.map_err(ApiError)?;
    let results = ids
        .into_iter()
        .zip(statuses)
        .map(|(id, status)| LapResult::new(id, status))
        .collect();
    Ok(Json(BatchResponse { results }))
}

pub async fn leaderboard<R: RaceRepository>(
    State(service): Service<R>,
    Query(query): Query<LeaderboardQuery>,
) -> Result<Json<LeaderboardResponse>, ApiError> {
    let entries = service
        .leaderboard(&query.track_id, query.updated_after)
        .await
        .map_err(ApiError)?;
    // Si no hubo cambios se devuelve el mismo cursor que llegó.
    let next_cursor = entries
        .iter()
        .map(|e| e.changed_at)
        .max()
        .or(query.updated_after);
    Ok(Json(LeaderboardResponse {
        track_id: query.track_id,
        entries: entries.into_iter().map(Into::into).collect(),
        next_cursor,
    }))
}
