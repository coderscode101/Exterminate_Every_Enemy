# Exterminate Every Enemy

Exterminate Every Enemy is a 2D online co-op game for friends who want to team up and survive waves of enemies. It is built with Godot and GDScript.

## Quick start

Install Git and Godot 4.7, then clone the repository.

```sh
git clone https://github.com/coderscode101/Multiplayer_Game.git
cd Multiplayer_Game
```

Import `project.godot` in the Godot Project Manager. Press **F5** in the editor, or run `godot --path .` from the repository root if `godot` is on your `PATH`.

## Usage

Sign in, create a lobby, and share its code. Friends enter the code to join the same lobby. The host can then start the match.

See the [user manual](documentation/E3%20Exterminate%20Every%20Enemy%20User%20Manual%20.pdf) for gameplay instructions.

## Configuration

The client defaults to `exterminateeveryenemy.online` for sign-in and matchmaking. To self-host, update the client’s API and WebSocket hosts and set up the [PHP and MySQL backend](php_files/).

The hosted setup runs this cron job every 10 minutes to close stale lobbies.

```cron
*/10 * * * * php /var/www/html/php_files/close_servers.php
```

## Development

Install the matching Godot export templates. In **Project → Export**, use the **Client** preset to build for the web or the **Server** preset to build for Linux.

See the [validation plan](documentation/E3_Validation_Plan.pdf) for test scenarios and the [documentation folder](documentation/) for the design and requirements.
