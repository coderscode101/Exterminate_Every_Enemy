# Multiplayer_Game

Multiplayer_Game is a 2D co-op wave survival game built with Godot and GDScript. Create a lobby, share the lobby ID with friends, and fight through ten enemy waves. Pick from nine classes with different attacks and abilities, then take on bosses such as the Necromancer and Super Big Slime. Match results show damage, kills, and healing.

## Run from source

1. Install Godot 4.7. The project was checked with Godot 4.7.2.
2. In the Godot Project Manager, import [`project.godot`](project.godot) from the repository root.
3. Open the project and press **F5** to launch the client at the login screen.

The client uses `exterminateeveryenemy.online` for accounts, matchmaking, and multiplayer connections. These features require the hosted backend, even when the client runs from the editor.

> A fresh import can report an unresolved `User` autoload in `project.godot`. The referenced script UID is missing from the checkout.

## Play a match

1. Sign in or create an account from the login screen.
2. Choose **Create Lobby** and share the numeric lobby ID. Friends enter that ID and choose **Join Lobby**.
3. Pick a class. Visit the class change station in the lobby to switch classes.
4. The lobby host selects **Easy**, **Normal**, or **Hard**, then presses **Start Round**. Clear all ten waves to win.

### Controls

| Action | Input |
| --- | --- |
| Move | **W**, **A**, **S**, **D** |
| Basic attack | **Space**, **J**, or left click |
| Special ability | **K** or right click |
| Open class selection at the lobby station | **E** |
| Browse or confirm a class | **Left** / **Right** arrows, then **Enter** |
| Open the pause menu | **Esc** |

## Preview the web build

The checked-in web export is in [`client_export/`](client_export/). From the repository root, serve it with Python 3.

```sh
python -m http.server 8000 --bind 127.0.0.1 --directory client_export
```

Open [the local web preview](http://127.0.0.1:8000/). The web client also uses the hosted backend.

## Export and host

Install the export templates for your Godot version. Open **Project → Export** and choose one of the presets in [`export_presets.cfg`](export_presets.cfg).

| Preset | Output |
| --- | --- |
| **Client** (Web) | `client_export/index.html` and its companion files |
| **Server** (Linux x86-64) | `server.x86_64` and `server.pck` |

After Godot has imported the project, you can start a headless server from source. Run this from the repository root with `godot` on your `PATH`.

```sh
godot --headless --path . -- --port=8080
```

This starts a WebSocket listener. To connect clients to your own deployment, configure both the PHP endpoints and the WebSocket host in the client.

- [`php_files/`](php_files/) contains the account, lobby, and leaderboard endpoints. The PHP backend uses PDO with MySQL and expects the `user`, `lobby`, and `match_stats` tables. A separate database schema is needed for a fresh deployment.
- The Linux matchmaker launches `/usr/local/bin/godot` with `/var/www/server.pck` and assigns lobby ports in the `8080`–`8100` range. The client connects over `wss://` at `/ws/<port>/`, so route that path to the corresponding lobby port through your HTTPS reverse proxy.
- Add the following cron entry on the server to mark lobbies closed when their game processes are gone.

  ```cron
  */10 * * * * php /var/www/html/php_files/close_servers.php
  ```

## Project layout

| Path | Contents |
| --- | --- |
| [`scenes/`](scenes/) | Login, lobby, gameplay, and enemy scenes |
| [`scripts/`](scripts/) | Networking, rounds, player classes, and combat abilities |
| [`assets/`](assets/) | Sprites, animations, sound effects, and music |
| [`php_files/`](php_files/) | Backend endpoints and lobby cleanup |
| [`client_export/`](client_export/) | Checked-in browser build |
