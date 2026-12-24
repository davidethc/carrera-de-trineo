use axum::{
    Json,
    http::StatusCode,
    response::{IntoResponse, Response},
};
use serde_json::json;

use crate::business::RaceError;

/// Envoltorio que da a cada error de negocio su código HTTP. El negocio no sabe
/// qué es un 422.
pub struct ApiError(pub RaceError);

impl IntoResponse for ApiError {
    fn into_response(self) -> Response {
        let (status, message) = match self.0 {
            RaceError::Invalid(reason) => (StatusCode::UNPROCESSABLE_ENTITY, reason),
            RaceError::Conflict => (
                StatusCode::CONFLICT,
                "ese id ya pertenece a otra vuelta".into(),
            ),
            RaceError::Repository(cause) => {
                // El detalle va al registro, nunca al cliente.
                eprintln!("error de persistencia: {cause}");
                (StatusCode::INTERNAL_SERVER_ERROR, "error interno".into())
            }
        };
        (status, Json(json!({ "error": message }))).into_response()
    }
}
