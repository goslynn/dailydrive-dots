# Daemons de perfiles de monitor para Hyprland (match por identidad EDID, no por puerto) — estado a nov. 2026

## Q0. ¿Cómo está implementado hoy el comportamiento en estos dotfiles? (lectura local, sin modificar nada)

### Takeaway
Hoy no corre ningún daemon. `conf.d/monitors.lua` reemplazó a shikane y usa la API Lua nativa de Hyprland (`hl.monitor`, `hl.on("monitor.added"/"monitor.removed")`, `hl.get_monitors()`). Apaga eDP-1 cuando hay **cualquier** cosa en el **puerto** `HDMI-A-1`, y por eso un proyector enchufado a ese puerto también apaga el panel. La API Lua ya expone `description` y `serial`, así que cambiar a un match por identidad es un cambio chico dentro de la misma función `sync()`.

### Cited Findings
- `/home/vgonz/.dotfiles/hypr/.config/hypr/conf.d/monitors.lua`: tiene una regla catch-all `hl.monitor({output="", mode="preferred", position="auto", scale="auto"})`, más eDP-1 a 2560x1600@60 escala 1.25 y HDMI-A-1 preferred escala 1.25. `external_connected()` recorre `hl.get_monitors()` buscando `m.name == "HDMI-A-1"`. `sync()` llama a `hl.monitor({output="eDP-1", disabled=external_connected(ignored)})`, que se engancha a `monitor.added` y `monitor.removed` (el segundo descarta el monitor que se está yendo) y además se ejecuta una vez al arrancar. — archivo local
- Historial git: `e97ec62` (jun. 2026) agregó shikane con perfiles por EDID. `1f29c7f` (2026-07-27) migró de hyprlang a Lua. `ef95c3c` sacó shikane con el motivo "la configuración de monitores pasó a conf.d/monitors.lua, dentro del propio Hyprland". — git log local
- El config viejo de shikane (`git show e97ec62:shikane/.config/shikane/config.toml`) identifica el **monitor personal** como `"Samsung Electric Company LS32D70xE HCNY900008"` (4K, 3840x2160@60). Tenía perfiles `home-mono` (eDP off + Samsung), `home-extend` (manual, con `shikanectl switch`) y fallbacks por puerto `HDMI-A-1`/`DP-1` (eDP off). El match por puerto en los fallbacks es justo lo que el usuario quiere dejar de tener. — git local
- Sistema: Hyprland 0.57.2 (2026-11-09). `hyprctl monitors all` muestra para eDP-1 `description: Lenovo Group Limited LEN151WQXGA`, `make: Lenovo Group Limited`, `model: LEN151WQXGA` y `serial:` **vacío**. En ese momento no había ningún externo conectado. — salida local de hyprctl
- `hyprctl monitors all -j` expone `description, make, model, serial, disabled, mirrorOf, ...`. — salida local
- Stub Lua de Hyprland 0.57.2 (`share/hypr/stubs/hl.meta.lua`): `HL.Monitor` tiene `description`, `serial`, `name`, `enabled`, `is_mirror` y `mirrors`, pero **no** `make`/`model` como campos separados. `HL.MonitorSpec` tiene `output`, `disabled`, `mirror`, `mode`, `position` y `scale`. Hay eventos `monitor.added`, `monitor.removed`, `monitor.layout_changed` y `monitor.focused`. — stub local
- `hyprctl devices` lista un switch llamado `Lid Switch`. No hay `bindl`/`switch:` en `conf.d/*.lua`, ni `HandleLidSwitch` en nix. `nix/hosts/laptop/default.nix` (líneas ~88-97) solo trata un bug de poweroff al abrir la tapa (SIGRTMIN+4). — archivos locales
- `nix/system/desktop.nix` y `nix/home/*.nix` no tienen nada de kanshi, shikane ni otro gestor de monitores. — grep local

### Inferences
- Para el objetivo del usuario alcanza con cambiar la condición de `external_connected()` por `m.description:find("LS32D70xE HCNY900008", 1, true)` (o comparar `m.serial == "HCNY900008"`). Así eDP solo se apaga con el Samsung, y cualquier otro monitor cae en la regla catch-all (`position="auto"`, extendido). Para espejar un proyector se puede emitir `hl.monitor({output=<name>, mirror="eDP-1"})` desde el mismo handler.
- Cuidado: el serial del Samsung en la descripción ("HCNY900008") es lo que lo hace único. El panel Lenovo no reporta serial, cosa común en paneles eDP.

### Gaps
- No pude ver cómo reporta el Samsung `make/model/serial` en Hyprland 0.57.2 porque no estaba conectado. El valor sale del config viejo de shikane, que lo leía por wlr-output-management.

## Q1. Capacidad NATIVA de Hyprland: reglas `desc:`, ¿alcanzan para "apagar eDP solo si está X"? ¿Y la tapa?

### Takeaway
Las reglas `hl.monitor({output="desc:..."})` configuran un monitor según su identidad. Son declarativas por salida y **no condicionales**: una regla para X no puede tocar *otra* salida (eDP). Hace falta lógica, que hoy da la API Lua (handlers de eventos), algo que en hyprlang solo se lograba con scripts externos o daemons. La tapa se maneja con `hl.bind("switch:on:Lid Switch", ..., {locked=true})`, y logind puede entrar en conflicto.

### Cited Findings
- `output` es "Output name or `desc:...` description prefix". Una regla con `output` vacío es el fallback para monitores sin regla. `disabled = true` saca al monitor del layout. Existe `mirror` ("Output name to mirror"). — [Hyprland wiki, monitors/_index.md](https://github.com/hyprwm/hyprland-wiki/blob/main/content/configuring/core/monitors/_index.md)
- "To select an output, a portname or a description (but not both) can be used". Ejemplo Lua: `hl.monitor({ output = "desc:Chimei Innolux Corporation 0x150C", ... })`. — [Hyprland wiki, output-selection.md](https://github.com/hyprwm/hyprland-wiki/blob/main/content/configuring/core/monitors/output-selection.md)
- En `hyprctl monitors all`, `description` = make + model + serial (ej. `AOC Q27G2G3R3B RTEN1HA009998`, con `serial: RTEN1HA009998`). — [Hyprland wiki, monitors/_index.md](https://github.com/hyprwm/hyprland-wiki/blob/main/content/configuring/core/monitors/_index.md)
- Switches: `hl.bind("switch:on:[switch name]", hl.dsp.exec_cmd(...), { locked = true })` y `switch:off:`. El wiki advierte: "Systemd-logind's `HandleLidSwitch` settings in `logind.conf` may conflict with Hyprland's laptop lid switch configurations", y sugiere `systemd-inhibit --what=handle-lid-switch Hyprland`. — [Hyprland wiki, binds/switches.md](https://github.com/hyprwm/hyprland-wiki/blob/main/content/configuring/core/binds/switches.md)
- Hyprland pasó a configuración Lua (PR "config/lua: init lua config manager, use lua if available", merge 2026-04-26). Según el issue de HDM, el formato hyprlang viejo "will only be kept around for a few more releases". — [PR #13817](https://github.com/hyprwm/Hyprland/pull/13817); [HDM issue #151](https://github.com/fiffeek/hyprdynamicmonitors/issues/151) (cita a hypr.land/news/26_lua)
- Bug histórico: "monitor = NAME, disable silently no-ops in 0.54.3 (Asahi)", cerrado 2026-05-07. — [Hyprland #14340](https://github.com/hyprwm/Hyprland/issues/14340)

### Inferences
- Con hyprlang puro **no** se podía expresar "eDP off solo si está X": de ahí viene la popularidad de kanshi, shikane y HDM en Hyprland. Con Lua (0.55+) sí se puede de forma nativa, y es lo que ya hace este repo, solo que con match por puerto.
- Tapa: `switch:on:Lid Switch` dispara `hl.monitor({output="eDP-1", disabled=true})` y `switch:off` la reactiva, siempre que haya otro monitor activo (si no, la pantalla queda negra). Conviene revisar qué hace logind con la tapa en docked/AC para que no suspenda.

### Gaps
- No verifiqué si `desc:` acepta comodines o regex (el wiki dice solo "description prefix"). Con Lua esto no importa, porque se compara `m.description` con `string.find`.
- No confirmé si `hl.bind` con `switch:` acepta una función Lua como acción en lugar de `hl.dsp.exec_cmd`. Hay que revisar los stubs.

## Q2. Comparativa de herramientas

### Takeaway
Para Hyprland 0.57 con config Lua, las opciones vivas son: **hyprmoncfg** (Go, la más activa, soporte Lua nativo, daemon + TUI, match por make/model/serial, tapa), **HyprDynamicMonitors** (Go, maduro, pero genera hyprlang por defecto; Lua solo con template propio; sin commits desde feb. 2026), **kanshi/shikane** (genéricos wlr-output-management, con un bug de Hyprland ≥0.56 que rompe el `exec` y el reload de kanshi) y **hyprmon** (TUI con perfiles, sin daemon automático). way-displays **no soporta Hyprland**, por declaración explícita del autor.

### Cited Findings

**kanshi** (C, Simon Ser/emersion)
- Repo canónico en gitlab.freedesktop.org. v1.9.0 (2026-01-23) agrega la directiva `...output` (cualquier cantidad de salidas) y `mode preferred`, y cambia libvarlink por vali. v1.8.0 (2025-07-22) agrega `kanshictl status` y comodines. — [kanshi releases (API)](https://gitlab.freedesktop.org/emersion/kanshi/-/releases)
- El espejo de GitHub `emersion/kanshi` está **archivado** desde 2021 (717 estrellas). Es info desactualizada y no conviene usarlo como referencia. — [GitHub emersion/kanshi](https://github.com/emersion/kanshi)
- Criterio de match: nombre de salida, o el string "fabricante modelo serial" (ej. `"Foocorp ASDF 1234"`) con glob (`"Foocorp ASDF *"`), o `*`. Directivas: `enable|disable`, `mode`, `exec` (corre al aplicarse el perfil) e `include`. — [kanshi(5)](https://gitlab.freedesktop.org/emersion/kanshi/-/raw/master/doc/kanshi.5.scd)
- Habla por wlr-output-management. **Bug en Hyprland**: desde 0.56.0, un `apply()` sin cambios reales nunca recibe `succeeded/failed`. Por eso "kanshi is effectively non-functional": los `exec` no corren y `kanshictl reload` se cuelga. Lo cerró github-actions[bot] (los usuarios ya no pueden abrir issues), no un fix confirmado. — [Hyprland #15525](https://github.com/hyprwm/Hyprland/issues/15525)
- Hay un PR abierto, "config/monitor: invalidate wlr-output-management cache on user rule writes", que apunta a desincronización entre las reglas del usuario y el estado de wlr-output-management. — [Hyprland PR #14343](https://github.com/hyprwm/Hyprland/pull/14343)
- nixpkgs: `kanshi` 1.9.0. home-manager: `services.kanshi` (existe `modules/services/kanshi.nix` en el home-manager fijado por este flake). — nix eval local / store local
- Sin mirror (wlr-output-management no lo expone). Sin GUI. Sin detección propia de tapa. — [tabla de hyprmoncfg (sesgada, del autor de una alternativa)](https://github.com/crmne/hyprmoncfg)

**shikane** (Rust, hw0lff)
- v1.1.0 (2026-05-31) y v1.1.1 (2026-06-10, "Read config.toml without write permission"). Antes, v1.0.1 en 2024-05. Mantenimiento bajo pero vivo. Repo principal en GitLab (w0lff/shikane), espejo en GitHub con 155 estrellas y último push 2026-06-20. — [CHANGELOG](https://github.com/hw0lff/shikane/blob/HEAD/CHANGELOG.md); [GitHub mirror](https://github.com/hw0lff/shikane)
- Match con `search` contra los atributos *name, vendor, model, serialnumber, description*, con tres tipos de búsqueda: regex (`/`), substring (`%`) y texto completo (`=`). Se pueden combinar hasta 5 búsquedas. Ejemplos: `"v=Company Foo"`, `"n/HDMI-[ABC]-[1-9]"`. Tiene `enable`, `exec` y `adaptive_sync`. Prueba los perfiles por "exactness" hasta que uno aplica. — [shikane(5)](https://github.com/hw0lff/shikane/tree/HEAD/docs)
- Usa wlr-output-management (`src/wlroots/om_manager.rs`), así que probablemente le afectan los mismos problemas de ack de Hyprland ≥0.56 descritos en #15525 (inferido, no reportado específicamente para shikane). — [repo](https://github.com/hw0lff/shikane)
- nixpkgs: `shikane` 1.1.1. home-manager: `services.shikane`. — nix eval / store local
- Origen y reputación: se escribió como reemplazo de kanshi en Rust, con modelo de máquina de estados y modo oneshot. — [anuncio r/rust (espejo)](https://red.127.pp.ua/r/rust/duplicates/13348ix); [libhunt](https://www.libhunt.com/posts/1207349-announcing-shikane-a-dynamic-output-configuration-tool-for-wayland-compositors)
- Este usuario ya lo usó (jun.-jul. 2026) y lo sacó por preferir una única fuente de verdad en Lua. — git local

**HyprDynamicMonitors** (Go, fiffeek)
- 368 estrellas. Última release v1.4.0 (2025-12-01). Último commit 2026-02-02 ("fix(tui): fix panic..."). Sin actividad desde entonces. — [GitHub](https://github.com/fiffeek/hyprdynamicmonitors)
- "Autorandr+Arandr for Hyprland": daemon por eventos (socket/IPC de Hyprland) con TUI. Reacciona a monitores, energía (AC/batería por UPower) y tapa (UPower `LidIsClosed` por D-Bus, se activa con `--enable-lid-events`). Requiere "Hyprland with IPC support". — [README](https://github.com/fiffeek/hyprdynamicmonitors); [lid-events.md](https://github.com/fiffeek/hyprdynamicmonitors/blob/main/docs/docs/configuration/lid-events.md)
- Match por `name` o `description`, con regex opcional (`match_description_using_regex`). Elige perfil por puntaje y, si hay empate, gana el último. Usa tags y templates Go. — [monitor-matching.md](https://github.com/fiffeek/hyprdynamicmonitors/blob/main/docs/docs/configuration/monitor-matching.md)
- Funciona **generando un archivo de config** (por defecto `~/.config/hypr/monitors.conf` en hyprlang), que el usuario incluye con `source`. Es decir, escribe reglas para Hyprland en vez de usar wlr-output-management. — [README](https://github.com/fiffeek/hyprdynamicmonitors)
- **Lua**: el issue "Hyprland switch to Lua" sigue abierto (última actividad 2026-08-05). El autor dice que se puede adaptar el template Go para que emita Lua y cambiar `destination` a `monitors.lua`, pero no hay template Lua upstream. Varios usuarios migraron a hyprmoncfg. — [issue #151](https://github.com/fiffeek/hyprdynamicmonitors/issues/151)
- nixpkgs: `hyprdynamicmonitors` 1.4.0. El flake upstream trae `nixosModules.hyprdynamicmonitors` y `homeManagerModules.hyprdynamicmonitors` (sin módulo en home-manager oficial). — [flake.nix](https://github.com/fiffeek/hyprdynamicmonitors/blob/main/flake.nix); nix eval local
- Reputación: se anunció en r/hyprland y se presenta como la opción específica para Hyprland. — [r/hyprland post (espejo)](https://scour.ing/p/https://www.reddit.com/r/hyprland/comments/1omi3d3/hyprdynamicmonitors_automatic_monitor_management)

**hyprmoncfg** (Go, crmne) — notable, nuevo
- Creado 2026-03-25. 483 estrellas. v1.30.0 publicada 2026-11-19 (hoy). Desarrollo muy activo. — [GitHub](https://github.com/crmne/hyprmoncfg)
- TUI (editor drag-and-drop) más daemon `hyprmoncfgd` que aplica el perfil al detectar hotplug o eventos de tapa. "Hardware-identity matching -- profiles follow monitor make, model, and serial instead of unstable connector names". Soporta "Hyprland 0.55 Lua config", genera `~/.config/hypr/hyprmoncfg-monitors.lua`, agrega una línea al final del config raíz y no reemplaza el `monitors.lua` propio. Tiene `hyprmoncfg doctor` para verificar el orden de carga. — [README](https://github.com/crmne/hyprmoncfg)
- Semántica: por defecto, los monitores desconocidos se **agregan** (extendido a la derecha) salvo `disable_unknown_outputs: true`. Permite que falten monitores guardados (undock). Si ningún perfil coincide, conserva el layout usable. Los perfiles se guardan como JSON en `~/.config/hyprmoncfg/profiles/`, con sidecars `.conf`/`.lua`. Tiene IPC por socket Unix con "writer lock" para que TUI, CLI y daemon no se pisen. UPower es opcional, para eventos de tapa inmediatos. — [README](https://github.com/crmne/hyprmoncfg)
- Fuerte orientación a Omarchy (hay integración y workarounds para el watcher de Omarchy). — [README](https://github.com/crmne/hyprmoncfg)
- nixpkgs: `hyprmoncfg` 1.22.1 (atrasado respecto de 1.30.0). No encontré módulo de home-manager. — nix eval local
- El README tiene una tabla comparativa hecha por el propio autor, así que es sesgada. Por ejemplo, marca "Lua: No" para HyprMon, pero en hyprmon hay issues cerrados de soporte Lua (ver abajo). — [README](https://github.com/crmne/hyprmoncfg)

**hyprmon** (Go, erans)
- 530 estrellas. v0.0.17 (2026-05-18). Push 2026-11-16. — [GitHub](https://github.com/erans/hyprmon)
- TUI con layout visual, snapping, mirror, backups automáticos y perfiles en `~/.config/hyprmon/profiles/` que se aplican **a mano** (`hyprmon --profile work`). Según la tabla de hyprmoncfg, no tiene daemon de auto-switch ("roadmap"). — [README](https://github.com/erans/hyprmon); [tabla hyprmoncfg](https://github.com/crmne/hyprmoncfg)
- Lua: soporte agregado (issues #78 y #86 cerrados en 2026), pero con bugs abiertos: "Lua config writer replaces entire hyprland.lua instead of only adding the managed include" (#92) y transform (#96). — [#92](https://github.com/erans/hyprmon/issues/92), [#96](https://github.com/erans/hyprmon/issues/96)
- nixpkgs: `hyprmon` 0.0.17. — nix eval local

**way-displays** (C, alex-courtis)
- v2.0.1 (2026-11-01), 382 estrellas, activo. Maneja tapa (requiere grupo `input`) y auto-escala por DPI. — [GitHub](https://github.com/alex-courtis/way-displays)
- "Hyprland already provides all the features of `way-displays`. It may function, however it is explicitly not supported and you will likely experience problems. Please do not raise issues." Oficialmente soporta sway y river. — [README](https://github.com/alex-courtis/way-displays)
- nixpkgs 2.0.1. home-manager `services.way-displays` existe. — store local

**nwg-displays** (Python/GTK3, nwg-piotr) — GUI sin daemon
- v0.5.0 (2026-10-20), 1132 estrellas. "Output management utility for sway, Hyprland and Niri". Soporta config Lua de Hyprland 0.55 (issue #134 cerrado), pero no tiene perfiles automáticos. Hay un issue abierto porque Apply reporta éxito aunque el archivo guardado no se incluya. — [GitHub](https://github.com/nwg-piotr/nwg-displays); [#143](https://github.com/nwg-piotr/nwg-displays/issues/143)

**pyprland** (Python): 709 estrellas, v3.4.6 (2026-10-18). Tiene plugins para Hyprland, entre ellos uno de monitores. No verifiqué si su plugin hace match por descripción ni si es compatible con Lua. — [GitHub](https://github.com/hyprland-community/pyprland)

### Inferences
- Ranking para este usuario (NixOS + Lua + quiere una sola fuente de verdad): (1) **seguir nativo en Lua** cambiando el match a `description`/`serial`; (2) **hyprmoncfg** si quiere TUI y perfiles guardables; (3) HDM con template Lua propio; (4) kanshi/shikane solo cuando se confirme que el bug de ack de 0.56+ está resuelto.
- Las herramientas basadas en wlr-output-management (kanshi, shikane, way-displays) aplican estado en runtime "por encima" de las reglas de Hyprland. Un `hyprctl reload` o un cambio en `monitors.lua` puede revertir lo que aplicó el daemon y viceversa, y el PR #14343 sugiere que la cache de wlr-output-management queda desincronizada con las reglas del usuario. Las herramientas que generan archivos de config (HDM, hyprmoncfg, hyprmon) se integran con las reglas, pero dependen del **orden de carga**: la última regla gana, y por eso hyprmoncfg se incluye al final.

### Gaps
- No encontré confirmación de que #15525 (ack de wlr-output-management) esté corregido en 0.57.x. Hay que probar kanshi en 0.57.2 antes de recomendarlo.
- Las estrellas y fechas son de la API de GitHub al 2026-11-19. El conteo de commits de 2025-2026 no se midió en detalle.
- Las versiones de nixpkgs se consultaron con el `nixpkgs` del registry (`nix eval nixpkgs#...`), que puede diferir del nixpkgs fijado en `flake.lock`.
- Sin opiniones comunitarias recientes (2026) y comparativas en Reddit: la búsqueda no trajo hilos que comparen directamente.

## Q3. Conflictos con reglas propias / hyprctl en vivo, y ajuste en vivo + guardar como perfil

### Takeaway
Cualquier daemon agrega una segunda fuente de verdad. Los que generan config pelean por el orden de carga, y los de wlr-output-management se pisan con `hyprctl reload` y con las reglas propias. Ajustar en vivo y guardar como perfil lo cubren hyprmoncfg (TUI con guardar y daemon con IPC de un solo escritor), HDM (TUI) y hyprmon (TUI, sin auto). kanshi/shikane no tienen nada equivalente (shikane solo tiene `shikanectl switch`).

### Cited Findings
- hyprmoncfg: "Loading last is what makes an applied layout final: any monitor rule read afterwards would override it". Un perfil elegido a mano "stays selected until the next monitor hotplug or lid change, when automatic matching resumes". Los layouts auto-extendidos aparecen como borradores sin guardar que se pueden nombrar. — [README](https://github.com/crmne/hyprmoncfg)
- HDM: config generada más `source = ~/.config/hypr/monitors.conf`. TUI para "visual monitor configuration and profile management". — [README](https://github.com/fiffeek/hyprdynamicmonitors)
- nwg-displays: el problema de "Apply reports success even when the saved config is never loaded by the compositor" ilustra el riesgo de los includes. — [#143](https://github.com/nwg-piotr/nwg-displays/issues/143)
- El config viejo de shikane del usuario usaba `shikanectl switch home-extend` para alternar a mano entre perfiles con el mismo hardware. — git local
- kanshi en Hyprland ≥0.56: `kanshictl reload` se cuelga y `exec` no corre. — [#15525](https://github.com/hyprwm/Hyprland/issues/15525)

### Inferences
- Si se agrega hyprmoncfg, la catch-all y la lógica de `sync()` de `monitors.lua` deberían quedar como respaldo o eliminarse, para que `hl.on("monitor.added")` no vuelva a deshabilitar eDP después de que el daemon aplique su perfil.
- Con la solución nativa, los cambios en vivo con `hyprctl keyword`/Lua se pierden en el próximo hotplug o reload (la regla gana). Para "guardar" hay que editar `monitors.lua`. Se pueden emular perfiles alternativos manuales (como `home-extend`) con un bind Lua que cambie una variable y vuelva a llamar a `sync()`.

### Gaps
- No probé en vivo ninguna herramienta en 0.57.2.
- No verifiqué si noctalia-shell (que usa el usuario) trae algún panel de pantallas o perfiles.
