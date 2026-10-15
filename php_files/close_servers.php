<?php
include "connect.php";
$pdo =  ConnectDB();

$script = __DIR__ . '/get_running_lobbies.sh';

$output = shell_exec('/bin/bash ' . escapeshellarg($script) . ' 2>&1');

$active_ports_server = [];
print_r($output);
print_r("<BR>");
if (!empty($output)) {
    $lines = explode("\n", trim($output));

    foreach ($lines as $line) {
        if (preg_match('/--port=(\d+)/', $line, $matches)) {
            $active_ports_server[] = (int)$matches[1];
        }
    }
}

print_r($active_ports_server); 
print_r("<BR>");
$active_ports_mysql = [];
$stmt = $pdo->prepare("SELECT port FROM lobby WHERE status <> 'closed'");
$stmt->execute();
$active_ports_mysql = $stmt->fetchAll(PDO::FETCH_COLUMN);

print_r($active_ports_mysql);
print_r("<BR>");

$inactive_ports = array_diff($active_ports_mysql, $active_ports_server);
print_r($inactive_ports);

foreach ($inactive_ports as $port) {
    $stmt = $pdo->prepare("UPDATE lobby SET status = 'closed' WHERE port = :port");
    $stmt->bindParam(':port', $port, PDO::PARAM_INT);
    $stmt->execute();
}
?>