# Exterminate Every Enemy (E³)

**Exterminate Every Enemy** is a 2D browser game where one to five players work through ten waves of enemies and bosses. One player creates a lobby and shares its code so friends can join the same match. Players can also start a lobby and play solo.

The **Flying Squirrels** built E³ as a semester-long Software Engineering project for **E3 IT Services (E3IT)**, sponsored by **Alex Wills** and **Dante Corso**. The goal was to give small groups an easy way to play together from a web browser and give E3IT a working prototype it could extend. The project brings together a Godot game, online lobby hosting, player accounts, and persistent leaderboard data. [Project initiation document](documentation/Project%20Initiation%20Document.pdf)

## Quick start

### Play in a browser

Open the [browser edition](https://exterminateeveryenemy.online/) while the hosted service is available. Sign in or create an account, select **Create Lobby**, and share the numeric lobby code. Friends enter that code under **Join Lobby**. Once everyone is in, the lobby host starts the match. The result screen shows how the group did. [User manual](documentation/E3%20Exterminate%20Every%20Enemy%20User%20Manual%20.pdf)

### Run from source

Install Git and Godot 4.7 (tested with 4.7.2). Run the following commands, then import `project.godot` through the Godot Project Manager and press **F5**.

```sh
git clone https://github.com/coderscode101/Exterminate_Every_Enemy.git
cd Exterminate_Every_Enemy
```

After importing, you can also launch the client with `godot --path .` from the repository root if `godot` is on your `PATH`. The editor client uses the configured backend for sign-in and multiplayer.

## How it works

The client and game server share a Godot project written in GDScript. With a display, the project opens the sign-in screen. In headless mode, the same project starts a game server.

```mermaid
flowchart LR
    Client["Godot client<br/>Browser or editor"] -->|"HTTPS sign-in and lobby requests"| API["PHP backend"]
    API -->|"Accounts, lobby records, and scores"| DB[("MySQL")]
    API -->|"Starts one process per lobby"| Server["Headless Godot lobby server"]
    Client <-->|"WSS live game updates"| Server
    Server -->|"Match results"| API
```

When a player creates a lobby, the PHP matchmaker allocates a port and starts a headless Godot process. Players use the lobby code to join that process through the WebSocket proxy. The server runs the match, tracks the waves and enemies, and synchronizes game state across the connected clients. The PHP leaderboard endpoint handles persistent rankings. [Design document](documentation/E3_Design_Document.pdf)

| Path | What to look for |
| --- | --- |
| [`project.godot`](project.godot) and [`scenes/`](scenes/) | Godot entry point, screens, lobby, and gameplay scenes |
| [`scripts/game_info/`](scripts/game_info/) | Account requests, networking, lobby state, round progression, and results |
| [`scripts/entity_info/`](scripts/entity_info/) and [`scripts/abilities/`](scripts/abilities/) | Player classes, enemies, and combat abilities |
| [`assets/`](assets/) | Sprites, animations, sound, and music |
| [`php_files/`](php_files/) | Account, matchmaking, leaderboard, and lobby cleanup services |
| [`client_export/`](client_export/) | Generated files for the browser edition |
| [`documentation/`](documentation/) | User manual, project scope, requirements, design, and validation plan |

## Build and preview the web client

In Godot, install the export templates that match your editor version. Open **Project → Export**, select **Client**, and export to `client_export/index.html`. The preset is in [`export_presets.cfg`](export_presets.cfg). [Godot web export guide](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html)

The web bundle uses `index.html` as its entry point. `index.js` starts the engine in `index.wasm` and loads the scripts and assets from `index.pck`. Publish these files together with the audio worklets and icons from the same export. Godot uses the `*.import` files as editor metadata.

To preview the checked-in bundle, run this from the repository root with Python 3, then open [the local preview](http://127.0.0.1:8000/).

```sh
python -m http.server 8000 --bind 127.0.0.1 --directory client_export
```

This serves the browser files over HTTP. Account creation, sign-in, and matches still depend on the backend. Deploy the web export and PHP routes on the same HTTPS origin for the full browser flow. Re-export the client after changing the Godot source.

## Configure and self-host

The reference deployment uses Linux, a web server with HTTPS and WebSocket proxying, PHP with the `pdo_mysql` driver, MySQL with window function support, and a matching Godot binary. The design document describes the original Apache-based layout. [Deployment design](documentation/E3_Design_Document.pdf)

1. **Set up the database.** Configure the connection on the host using [`connect.php`](php_files/connect.php). The PHP code expects `user`, `lobby`, and `match_stats` tables. The design document's database section describes `user` and `lobby`. Use the current [leaderboard queries](php_files/leaderboard.php) for `match_stats`. A database schema or migration script needs to be supplied for a fresh deployment.
2. **Build the game-server pack.** After importing the project, run `godot --headless --path . --export-pack Server server.pck`. Place the pack at `/var/www/server.pck`, or update [`matchmaker.php`](php_files/matchmaker.php) to use your path. The matchmaker defaults to `/usr/local/bin/godot` and starts a process with `--headless --main-pack` plus the lobby's port and token. The PHP process needs permission to read the pack and launch Godot.
3. **Publish the site and route traffic.** Serve the web bundle at your site root and the PHP endpoints under `/php_files/`. Send `wss://<your-host>/ws/<port>/` to the Godot process on the matching port. The matchmaker uses ports `8080` through `8100`. The game server submits scores to `http://127.0.0.1/php_files/leaderboard.php` by default.
4. **Set the deployment hostname and rebuild.** The defaults point to `exterminateeveryenemy.online`. Update the account endpoints in [`login.gd`](scripts/game_info/login.gd) and [`sign_up.gd`](scripts/game_info/sign_up.gd), the API host in [`client.gd`](scripts/game_info/client.gd), the network host in [`game_network.gd`](scripts/game_info/game_network.gd), and the hostname returned by the matchmaker. Rebuild the client and server pack after changing those values.
5. **Schedule lobby cleanup.** The existing cron job marks lobby records closed when their Godot processes are gone. Adjust the path if your web root differs.

   ```cron
   */10 * * * * php /var/www/html/php_files/close_servers.php
   ```

## Development and testing

- **Run a server locally.** After importing, run `godot --headless --path . -- --port=8080` to verify that the lobby server starts. A local multiplayer test also needs reachable PHP, MySQL, and WebSocket routing. Godot 4.7.2 can report an unresolved `User` autoload in the current [`project.godot`](project.godot) during startup. The headless server reached its lobby scene with that error present.
- **Make a gameplay change.** For example, to change the enemies in a wave, edit its entry in `ROUNDS` in [`round_manager.gd`](scripts/game_info/round_manager.gd). The keys in `ENEMY_SCENES` map wave entries to Godot scenes. The extensibility section of the [design document](documentation/E3_Design_Document.pdf) covers adding enemies and player classes.
- **Verify the full flow.** With two signed-in clients, create a lobby, join it using the code, and start a match. Check that both clients see the same wave progress. Finish a match to check results and leaderboard behavior. See the [validation plan](documentation/E3_Validation_Plan.pdf) for additional test cases.

Read the [requirements document](documentation/E3EEE_Requirements_Document.pdf) for project scope and acceptance criteria.
