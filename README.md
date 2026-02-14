# ds-propplacer (Mejorado)

Sistema de colocación de objetos (Prop Placer) para **RSG-Core** (RedM). Esta versión mejorada incluye adaptación automática al suelo, rotación completa en 3 ejes y una interfaz de usuario optimizada.

## 🚀 Características Nuevas
- **Adaptación al Suelo:** Los objetos ahora detectan el suelo automáticamente al aparecer.
- **Snap to Ground:** Presiona **G** para ajustar instantáneamente el objeto al nivel del suelo.
- **Rotación Completa:** Control total sobre Pitch (inclinación), Roll (balanceo) y Heading (giro).
- **Optimización:** Sistema de carga de objetos por distancia mejorado para mayor rendimiento.
- **Compatibilidad:** Soporte integrado para `ox_lib` (menús y notificaciones) y `rsg-core`.

## 🛠️ Instalación
1. Asegúrate de tener [RSG-Core](https://github.com/RSG-Framework/rsg-core) y [oxmysql](https://github.com/overextended/oxmysql).
2. Importa el archivo `ds_props table.sql` en tu base de datos.
3. Configura los permisos en `config.lua` (Grupos de admin, SteamID o CitizenID).
4. Añade `ensure ds-propplacer` a tu `server.cfg`.

## 🎮 Controles (Modo Colocación)
| Acción | Tecla / Control |
| :--- | :--- |
| **Confirmar** | Mantener [ENTER] |
| **Cancelar** | Mantener [BACKSPACE] |
| **Girar (Heading)** | Flechas Izquierda / Derecha |
| **Subir / Bajer** | Flechas Arriba / Abajo |
| **Ajustar al Suelo** | **G** |
| **Inclinación (Pitch)** | **R** / **F** |
| **Balanceo (Roll)** | **Q** / **E** |

## 📜 Comandos
- `/placeprop [tipo] [modelo]` — Inicia el modo colocación (Ej: `/placeprop barril p_barrel01x`).
- `/proplist` — Abre un menú interactivo (requiere `ox_lib`) para gestionar objetos.
- `/listprops` — Lista los objetos en la consola F8.
- `/delprop [ID]` — Elimina un objeto por su ID.
- `/removelastprop` — Elimina el último objeto que colocaste.

## ⚙️ Configuración
Edita `config.lua` para definir quién tiene acceso al comando:
- `Config.AdminGroups`: Grupos de RSG-Core (admin, god, etc).
- `Config.AllowedSteamIDs`: Lista de Steam IDs permitidos.
- `Config.ServerOwnerCitizenId`: CitizenID específico del dueño.

---
*Mejorado por Manus para una mejor experiencia en RedM.*
