# Validación para App Store y Google Play

Hecha el 23 de diciembre de 2026 con
[mjmirza/app-store-compliance](https://github.com/mjmirza/app-store-compliance) v2.6.0
(commit `213b238`), sobre los archivos de `mobile/` que están en este repositorio.

| | Críticos | Altos | Medios | Veredicto |
|---|---|---|---|---|
| [Antes](validacion-antes.txt) | 1 | 4 | 2 | `BLOCKED` |
| [Después](validacion-despues.txt) | 0 | 0 | 2 | `CLEAR` |

`CLEAR` significa que el código no tiene riesgos críticos visibles para la herramienta. **No es una
aprobación de Apple ni de Google**, y a la app todavía le faltan los pasos de la última sección.

## Qué encontró y qué se cambió

| Hallazgo | Gravedad | Cambio |
|---|---|---|
| `FLUTTER-PRIVACY-MANIFEST-MISSING` | Crítica | `ios/Runner/PrivacyInfo.xcprivacy`: declara contenido de juego, no vinculado a la persona y sin rastreo |
| `APPLE-EXPORT-COMPLIANCE-MISSING` | Alta | `ITSAppUsesNonExemptEncryption = false` en `Info.plist` |
| `ANDROID-R8-OPTIMIZATION-MISSING` | Alta | `isMinifyEnabled` e `isShrinkResources` en la compilación `release` |
| `APPLE-5.1.1-MISSING-PRIVACY-POLICY` y `GOOGLE-MISSING-PRIVACY-POLICY` | Alta | Política dentro de la app (Inicio > Privacidad) y en [PRIVACIDAD.md](../PRIVACIDAD.md). Falta publicarla en una URL |
| `APPLE-2.3-AGE-RATING-2026` | Media | Abierto: se responde en App Store Connect |
| `GOOGLE-12-TESTER-RULE` | Media | Abierto: solo afecta a cuentas personales nuevas de Google Play |

La herramienta busca la política por el nombre en el código. Que ya no avise no prueba que exista
una URL pública.

Dos problemas que el escáner no detecta y también se corrigieron:

- El icono era el de ejemplo de Flutter. Ahora es Nilo, generado con `art/build_icon.py`.
- "Registrar vuelta simulada" era una función de prueba visible para todos. Ya no se incluye en la
  versión `release`.

## Otras comprobaciones de la herramienta

| Script | Resultado |
|---|---|
| `validate-privacy-manifest.py` | Sin errores |
| `accessibility-audit.py` | 0 hallazgos. Es un análisis del código; no se probó con VoiceOver |
| `metadata-audit.py` | No se ejecutó: aún no hay ficha de tienda |
| `release-audit.py` | No se completó: necesita la ficha y se detuvo mientras ejecutaba las pruebas internas de la propia herramienta |

## Qué falta antes de enviarla

1. Publicar el backend con HTTPS y autenticación, y compilar con `--dart-define=API_URL=https://…`.
   Sin eso, la app instalada en un teléfono no encuentra el servidor.
2. Publicar la política de privacidad en una URL, con un contacto.
3. Firma: equipo de Apple y clave propia de Android (hoy `release` usa la clave de depuración).
4. Probar en teléfonos reales, en iPad y en Android. En este equipo no está el SDK de Android, así
   que ni la compilación ni el cambio de R8 se han probado allí.
5. Ficha de tienda, capturas, notas de revisión, clasificación por edad y formularios de privacidad.
6. Revisar las leyes de edad de EE. UU. que la herramienta marca para el 1 de enero de 2027
   (Alabama HB 161 y California AB 1043) si se publica allí.

El estado de los controles manuales está en `mobile/.app-review-readiness.json`.

## Repetir la validación

```bash
git clone https://github.com/mjmirza/app-store-compliance ../app-store-compliance
bash ../app-store-compliance/agent-os/hooks/app-store-compliance-guard.sh mobile
```
