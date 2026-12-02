<?php

include 'connect.php';

header('Content-Type: application/json; charset=utf-8');


try {
    $dbh = ConnectDB();

    $data = json_decode(file_get_contents("php://input"), true);

    // Check if match information was provided
    if (!isset($data['won'], $data['match_time'], $data['players'])) {
        http_response_code(400);

        echo json_encode([
            "success" => false,
            "message" => "Match information is required"
        ]);

        exit;
    }

    $won = $data['won'];
    $matchTime = $data['match_time'] / 1000;
    $players = $data['players'];

    $dbh->beginTransaction();

    if ($won === true) {

        $sql = $dbh->prepare('
            INSERT INTO match_stats (username, kills, match_time, damage)
            VALUES (:username, :kills, :match_time, :damage)
        ');

        foreach ($players as $player) {
            $username = $player['username'];
            $kills = $player['kills'];
            $damage = $player['damage'];

            $sql->bindParam(':username', $username, PDO::PARAM_STR);
            $sql->bindParam(':kills', $kills, PDO::PARAM_INT);
            $sql->bindParam(':match_time', $matchTime);
            $sql->bindParam(':damage', $damage, PDO::PARAM_INT);
            $sql->execute();
        }
    }

    //Queries for each leaderboard categories
    $queries = [
        'damage' => ['MAX(damage)', 'DESC'],
        'kills' => ['MAX(kills)', 'DESC'],
        'wins' => ['COUNT(*)', 'DESC'],
        'fastest_clear' => ['MIN(match_time) * 1000', 'ASC']
    ];

    $leaderboards = [];
    $playerRanks = [];
    $usernames = array_column($players, 'username');

    //Get rankings for each leaderboard
    foreach ($queries as $query => $values) {

        $column = $values[0];
        $order = $values[1];

        $sql = $dbh->prepare("
            SELECT username,
                   $column AS leaderboard_value,
                   RANK() OVER (ORDER BY $column $order) AS rank_number
            FROM match_stats
            GROUP BY username
            ORDER BY leaderboard_value $order, username
        ");

        $sql->execute();

        $leaderboards[$query] = [];

        while ($row = $sql->fetch(PDO::FETCH_ASSOC)) {

            $username = $row['username'];

            // Get the top three players
            if (count($leaderboards[$query]) < 3) {
                $leaderboards[$query][] = [
                    "username" => $username,
                    "rank" => (int) $row['rank_number'],
                    "value" => (int) $row['leaderboard_value']
                ];
            }

            // Get the rankings of players in the match
            if (in_array($username, $usernames, true)) {
                $playerRanks[$username][$query] = [
                    "rank" => (int) $row['rank_number'],
                    "value" => (int) $row['leaderboard_value']
                ];
            }
        }
    }

    $dbh->commit();

    http_response_code(200);

    echo json_encode([
        "success" => true,
        "leaderboards" => $leaderboards,
        "player_ranks" => (object) $playerRanks
    ]);

}
catch (PDOException $e) {

    if (isset($dbh) && $dbh->inTransaction()) {
        $dbh->rollBack();
    }

    error_log($e->getMessage());

    http_response_code(500);

    echo json_encode([
        "success" => false,
        "message" => "Leaderboard unavailable"
    ]);
}

?>