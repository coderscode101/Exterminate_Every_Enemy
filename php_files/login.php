<?php
    include 'connect.php';
    header('Content-Type: application/json; charset=utf-8');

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


        // Check if username a already exists
        $stml = $dbh->prepare('SELECT username, password FROM user WHERE username = :username');
        $stml->bindParam(":username", $username, PDO::PARAM_STR);
        $stml->execute();
        $user = $stml->fetch();

        if($user && password_verify($password, $user['password'])){
            http_response_code(200);

            echo json_encode([
                "success" => true,
                "message" => "Login Was Successful",
                "username" => $username
            ]);
        }
        else{
            http_response_code(409);

            echo json_encode([
                "success" => false,
                "message" => "Username or Password was wrong"
            ]);
            exit;
        }
    }
    catch (PDOException $e) {

        http_response_code(500);

        echo json_encode([
            "success" => false,
            "message" => $e->getMessage()
        ]);
        
        exit;
    }

?>
