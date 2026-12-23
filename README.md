# Runner

**Working title** — endless runner 3D para Android, desarrollado con Godot 4.7.2.

## Dirección visual

- Personaje principal modelado con geometría 3D low-poly, silueta cuidada y animación procedural.
- Entornos 2.5D: fondos y vegetación en pixel art, presentados en planos con perspectiva y profundidad.
- Texturas con filtrado nearest-neighbour para conservar los píxeles.
- Efecto retro de pantalla muy sutil: muestreo de píxeles, scanlines y dithering. La resolución real de renderizado no se reduce.
- Renderizador GL Compatibility para favorecer la compatibilidad móvil.

## Primera versión jugable

- Runner infinito de tres carriles.
- Cambiar de carril, saltar y deslizarse.
- Obstáculos de suelo y barreras elevadas.
- Monedas, distancia y velocidad progresiva.
- Controles táctiles, gestos y teclado.
- Cámara de seguimiento, iluminación, niebla, movimiento ambiental y animación procedural del personaje.

## Controles

| Acción | Teclado | Pantalla |
|---|---|---|
| Cambiar de carril | A / D o flechas | Botones laterales o deslizar |
| Saltar | Espacio / W / ↑ | Botón SALTAR o gesto hacia arriba |
| Deslizarse | S / ↓ / Shift | Botón DESLIZAR o gesto hacia abajo |
| Pausar | Esc | Botón de pausa |

## Abrir el proyecto

1. Instala Godot 4.7.2.
2. Importa la carpeta del repositorio desde el Project Manager.
3. Abre scenes/main.tscn y ejecuta el proyecto.

## APK Android

Cada push a main y cada ejecución manual de Runner Android APK valida el proyecto y genera un APK debug como artefacto de GitHub Actions.

## Pendiente de evolución

El título, la identidad definitiva, los personajes finales, los biomas, la música y los efectos de sonido están abiertos. El personaje de esta primera versión se construye proceduralmente como placeholder visual; no representa todavía el diseño final.
