//! Puntuación estilo F1. Vive en negocio porque es una regla del juego:
//! ni la base de datos ni el móvil deben decidir cuántos puntos vale un puesto.

const POINTS: [u32; 10] = [25, 18, 15, 12, 10, 8, 6, 4, 2, 1];

/// `position` empieza en 1. Del undécimo en adelante no se puntúa.
pub fn for_position(position: usize) -> u32 {
    position
        .checked_sub(1)
        .and_then(|index| POINTS.get(index))
        .copied()
        .unwrap_or(0)
}

#[cfg(test)]
mod tests {
    use super::for_position;

    #[test]
    fn reparte_los_puntos_de_f1() {
        let points: Vec<u32> = (1..=11).map(for_position).collect();
        assert_eq!(points, [25, 18, 15, 12, 10, 8, 6, 4, 2, 1, 0]);
        assert_eq!(for_position(0), 0);
    }
}
