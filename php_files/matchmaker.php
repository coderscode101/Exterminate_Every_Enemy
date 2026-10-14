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

    $stmt = $pdo->prepare("SELECT port FROM lobby WHERE status = 'active'");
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
        "ip" => "54.227.17.49",
        "port" => $allocated_port,
        "token" => $token
    ]);
}

if ($action === 'close_lobby') {
    $token = $_GET['token'] ?? '';
    if (!empty($token)) {
        $stmt = $pdo->prepare("DELETE FROM lobby WHERE lobby_token = :token");
        $stmt->bindParam(":token", $token, PDO::PARAM_STR);
        $stmt->execute();
        echo json_encode(["status" => "deleted"]);
    }
}
?>
