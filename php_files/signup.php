<?php

include 'connect.php';

header("Content-Type: application/json");

try {
    $dbh = ConnectDB();

    $data = json_decode(file_get_contents("php://input"), true);

    //checks if password and username were not inputted
    if (!isset($data['username']) || !isset($data['password'])) {
        http_response_code(400);

        echo json_encode([
            "success" => false,
            "message" => "Username and password are required"
        ]);

        exit;
    }

    $username = $data['username'];
    $password = $data['password'];


    // Check if username already exists
    $sql = $dbh->prepare('SELECT 1 FROM user WHERE username = :username');
    $sql->bindParam(':username', $username, PDO::PARAM_STR);
    $sql->execute();


    // If Username already exists
    if ($sql->fetch()) {

        http_response_code(409);

        echo json_encode([
            "success" => false,
            "message" => "Username already in use"
        ]);

        exit;
    }

    $password = password_hash($password,PASSWORD_DEFAULT);

    // Insert new account
    $sql = $dbh->prepare('INSERT INTO user (username, password) VALUES (:username, :pass)');
    $sql->bindParam(':username', $username, PDO::PARAM_STR);
    $sql->bindParam(':pass', $password, PDO::PARAM_STR);
    $sql->execute();


    http_response_code(200);

    echo json_encode([
        "success" => true,
        "message" => "Account created successfully"
    ]);

}
catch (PDOException $e) {

    http_response_code(500);

    echo json_encode([
        "success" => false,
        "message" => $e->getMessage()
    ]);
}
?>
