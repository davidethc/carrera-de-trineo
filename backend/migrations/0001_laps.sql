-- El CHECK repite a propósito el mínimo de business/: la regla se decide allí;
-- esto solo es la última red si alguien escribe en la tabla sin pasar por la API.
CREATE TABLE laps (
    id          UUID        PRIMARY KEY,          -- lo genera el móvil: base de la idempotencia
    pilot_id    TEXT        NOT NULL,
    track_id    TEXT        NOT NULL,
    lap_ms      BIGINT      NOT NULL CHECK (lap_ms >= 40000),
    recorded_at TIMESTAMPTZ NOT NULL,             -- reloj del móvil
    updated_at  TIMESTAMPTZ NOT NULL              -- reloj del servidor: base del cursor
);
CREATE INDEX laps_best_idx ON laps (track_id, pilot_id, lap_ms, recorded_at, id);
