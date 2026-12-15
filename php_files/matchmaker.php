<?php
include "connect.php";
header("Access-Control-Allow-Origin: *");
header("Content-Type: application/json");

$pdo =  ConnectDB();

$action = $_GET['action'] ?? '';

if ($action === 'create_lobby') {
    $port = 8080;
    $max_port = 8100;
    $allocated_port = null;

    $stmt = $pdo->prepare("SELECT port FROM lobby WHERE status <> 'closed'");
    $stmt->execute();
    $used_ports = $stmt->fetchAll(PDO::FETCH_COLUMN);
    while ($port <= $max_port) {
        if (in_array($port, $used_ports)) {
            $port++;
        } else {
            $allocated_port = $port;
            break;
        }
    }

    if ($allocated_port == null) {
        die(json_encode(["error" => "All server lobby slots are full."]));
    }

    $token = bin2hex(random_bytes(16));
    
    $stmt = $pdo->prepare("INSERT INTO lobby (lobby_token, port, status) VALUES (:token, :port, 'active')");
    $stmt->bindParam(":token", $token, PDO::PARAM_STR);
    $stmt->bindParam(":port", $allocated_port, PDO::PARAM_INT);
    $stmt->execute();

    $godot_binary = "/usr/local/bin/godot"; 
    $server_pck = "/var/www/server.pck";
    
    $cmd = "nohup " . escapeshellarg($godot_binary)
    . " --headless --main-pack " . escapeshellarg($server_pck)
    . " -- --port=" . $allocated_port
    . " --token=" . escapeshellarg($token)
    . " > /tmp/godot-lobby.log 2>&1 &";
    exec($cmd);

    echo json_encode([
        "status" => "created",
        "ip" => "exterminateeveryenemy.online",
        "port" => $allocated_port,
        "token" => $token
    ]);
}

if ($action === 'find_lobby') {
    $port = $_GET['port'] ?? '';
    if (!empty($port)) {
        $stmt = $pdo->prepare("SELECT * FROM lobby WHERE port = :port AND status <> 'closed'");
        $stmt->bindParam(":port", $port, PDO::PARAM_INT);
        $stmt->execute();
        $lobby_info = $stmt->fetch(PDO::FETCH_ASSOC);
        if (empty($lobby_info)) {
            echo json_encode(["status" => "not found"]);
        } else if ($lobby_info['status'] == 'running') {
            echo json_encode(["status" => "running"]);
        } else if ($lobby_info['player_count'] == $lobby_info['max_players']) {
            echo json_encode(["status" => "full"]);    
        } else {
            echo json_encode([
                "status" => "found",
                "ip" => "exterminateeveryenemy.online",
                "port" => $port
            ]);
        }
    } else {
        echo json_encode([
            "status" => "no code given"
        ]);
    }
}
if ($action === 'close_lobby') {
    $token = $_GET['token'] ?? '';
    if (!empty($token)) {
        $stmt = $pdo->prepare("UPDATE lobby SET status = 'closed' WHERE lobby_token = :token");
        $stmt->bindParam(":token", $token, PDO::PARAM_STR);
        $stmt->execute();
        echo json_encode(["status" => "closed"]);
    }
}
?>
