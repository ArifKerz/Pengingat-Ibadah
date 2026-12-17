<?php
declare(strict_types=1);

ini_set('display_errors', '0');
header('Content-Type: application/json; charset=utf-8');
header('Access-Control-Allow-Origin: *'); // Untuk demo lokal; batasi sebelum dipasang di internet.
header('Access-Control-Allow-Methods: GET, POST, PUT, DELETE, OPTIONS');
header('Access-Control-Allow-Headers: Accept, Content-Type');
header('Cache-Control: no-store');

function respond(int $status, array $body): never
{
    http_response_code($status);
    echo json_encode($body, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    exit;
}

if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') {
    http_response_code(204);
    exit;
}

function api_error(int $status, string $code, string $message): never
{
    respond($status, ['error' => ['code' => $code, 'message' => $message]]);
}

function integer_value(mixed $value): ?int
{
    if (is_int($value)) {
        return $value;
    }
    if (is_string($value) && preg_match('/^-?[0-9]+$/', $value) === 1) {
        return filter_var($value, FILTER_VALIDATE_INT) === false
            ? null
            : (int) $value;
    }
    return null;
}

function boolean_value(mixed $value): ?bool
{
    if (is_bool($value)) {
        return $value;
    }
    if ($value === 0 || $value === 1) {
        return $value === 1;
    }
    return null;
}

function read_activity(): array
{
    $raw = file_get_contents('php://input');
    try {
        $input = json_decode($raw === false ? '' : $raw, true, 512, JSON_THROW_ON_ERROR);
    } catch (JsonException) {
        api_error(400, 'invalid_json', 'Isi permintaan harus berupa JSON yang valid.');
    }
    if (!is_array($input)) {
        api_error(400, 'invalid_body', 'Isi permintaan harus berupa objek JSON.');
    }

    $title = trim((string) ($input['title'] ?? ''));
    $category = (string) ($input['category'] ?? '');
    $place = trim((string) ($input['place'] ?? ''));
    $startsAt = integer_value($input['starts_at'] ?? null);
    $timezone = (string) ($input['timezone'] ?? '');
    $notes = trim((string) ($input['notes'] ?? ''));
    $offset = integer_value($input['offset_minutes'] ?? null);
    $reminder = boolean_value($input['reminder'] ?? null);
    $completed = boolean_value($input['completed'] ?? null);
    $origin = (string) ($input['origin'] ?? '');

    if ($title === '' || mb_strlen($title) > 150) {
        api_error(422, 'invalid_title', 'Judul wajib diisi dan maksimal 150 karakter.');
    }
    if (!in_array($category, ['Kegiatan masjid', 'Kajian', 'Sosial'], true)) {
        api_error(422, 'invalid_category', 'Kategori kegiatan tidak dikenal.');
    }
    if ($place === '' || mb_strlen($place) > 180) {
        api_error(422, 'invalid_place', 'Tempat wajib diisi dan maksimal 180 karakter.');
    }
    if ($startsAt === null || $startsAt <= 0) {
        api_error(422, 'invalid_starts_at', 'Waktu kegiatan harus berupa epoch UTC dalam milidetik.');
    }
    try {
        new DateTimeZone($timezone);
    } catch (Throwable) {
        api_error(422, 'invalid_timezone', 'Zona waktu kegiatan tidak valid.');
    }
    if (mb_strlen($notes) > 5000) {
        api_error(422, 'invalid_notes', 'Catatan maksimal 5000 karakter.');
    }
    if (!in_array($offset, [0, 5, 10, 15, 30, 60], true)) {
        api_error(422, 'invalid_offset', 'Jeda pengingat tidak didukung.');
    }
    if ($reminder === null || $completed === null) {
        api_error(422, 'invalid_boolean', 'Nilai reminder dan completed harus true atau false.');
    }
    if (!in_array($origin, ['manual', 'ocr'], true)) {
        api_error(422, 'invalid_origin', 'Asal kegiatan tidak dikenal.');
    }

    return [
        'title' => $title,
        'category' => $category,
        'place' => $place,
        'starts_at' => $startsAt,
        'timezone' => $timezone,
        'notes' => $notes,
        'offset_minutes' => $offset,
        'reminder' => $reminder,
        'completed' => $completed,
        'origin' => $origin,
    ];
}

function activity_json(array $row): array
{
    return [
        'id' => (int) $row['id'],
        'title' => (string) $row['title'],
        'category' => (string) $row['category'],
        'place' => (string) $row['place'],
        'starts_at' => (int) $row['starts_at'],
        'timezone' => (string) $row['timezone'],
        'notes' => (string) $row['notes'],
        'offset_minutes' => (int) $row['offset_minutes'],
        'reminder' => (bool) $row['reminder'],
        'completed' => (bool) $row['completed'],
        'origin' => (string) $row['origin'],
    ];
}

$method = $_SERVER['REQUEST_METHOD'] ?? 'GET';
$id = isset($_GET['id']) ? filter_var($_GET['id'], FILTER_VALIDATE_INT) : null;
if (isset($_GET['id']) && ($id === false || $id < 1)) {
    api_error(400, 'invalid_id', 'ID kegiatan tidak valid.');
}

$configPath = __DIR__ . '/config.php';
if (!is_file($configPath)) {
    api_error(503, 'configuration_missing', 'Backend belum dikonfigurasi. Buat backend/config.php dari config.php.example.');
}

try {
    $config = require $configPath;
    $pdo = new PDO($config['dsn'], $config['username'], $config['password'], [
        PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
        PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
        PDO::ATTR_EMULATE_PREPARES => false,
    ]);

    if ($method === 'GET' && $id === null) {
        $rows = $pdo->query('SELECT * FROM activities ORDER BY starts_at ASC, id ASC')->fetchAll();
        respond(200, ['data' => array_map('activity_json', $rows)]);
    }
    if ($method === 'GET' && $id !== null) {
        $statement = $pdo->prepare('SELECT * FROM activities WHERE id = ?');
        $statement->execute([$id]);
        $row = $statement->fetch();
        if (!$row) {
            api_error(404, 'not_found', 'Kegiatan tidak ditemukan.');
        }
        respond(200, ['data' => activity_json($row)]);
    }
    if ($method === 'POST' && $id === null) {
        $activity = read_activity();
        $statement = $pdo->prepare(
            'INSERT INTO activities (title, category, place, starts_at, timezone, notes, offset_minutes, reminder, completed, origin) VALUES (:title, :category, :place, :starts_at, :timezone, :notes, :offset_minutes, :reminder, :completed, :origin)'
        );
        $statement->execute($activity);
        $newId = (int) $pdo->lastInsertId();
        $fetch = $pdo->prepare('SELECT * FROM activities WHERE id = ?');
        $fetch->execute([$newId]);
        respond(201, ['data' => activity_json($fetch->fetch())]);
    }
    if ($method === 'PUT' && $id !== null) {
        $activity = read_activity();
        $statement = $pdo->prepare(
            'UPDATE activities SET title=:title, category=:category, place=:place, starts_at=:starts_at, timezone=:timezone, notes=:notes, offset_minutes=:offset_minutes, reminder=:reminder, completed=:completed, origin=:origin WHERE id=:id'
        );
        $statement->execute([...$activity, 'id' => $id]);
        $fetch = $pdo->prepare('SELECT * FROM activities WHERE id = ?');
        $fetch->execute([$id]);
        $row = $fetch->fetch();
        if (!$row) {
            api_error(404, 'not_found', 'Kegiatan tidak ditemukan.');
        }
        respond(200, ['data' => activity_json($row)]);
    }
    if ($method === 'DELETE' && $id !== null) {
        $statement = $pdo->prepare('DELETE FROM activities WHERE id = ?');
        $statement->execute([$id]);
        if ($statement->rowCount() === 0) {
            api_error(404, 'not_found', 'Kegiatan tidak ditemukan.');
        }
        respond(200, ['data' => ['id' => $id, 'deleted' => true]]);
    }

    header('Allow: GET, POST, PUT, DELETE, OPTIONS');
    api_error(405, 'method_not_allowed', 'Metode HTTP tidak sesuai dengan endpoint kegiatan.');
} catch (PDOException $error) {
    error_log('Activity API database error: ' . $error->getMessage());
    api_error(500, 'database_error', 'Database backend belum tersedia atau gagal diproses.');
} catch (Throwable $error) {
    error_log('Activity API error: ' . $error->getMessage());
    api_error(500, 'server_error', 'Server agenda mengalami kendala.');
}
