# sharding-repl-cache

MongoDB шардирование + репликация + Redis кеширование.

## Архитектура

| Сервис      | Тип           | Replica Set | Роль      | Порт (host) |
|-------------|---------------|-------------|-----------|-------------|
| configSrv   | Config Server | config_rs   | Primary   | 27001       |
| shard1-1    | Shard         | shard1_rs   | Primary   | 27101       |
| shard1-2    | Shard         | shard1_rs   | Secondary | 27102       |
| shard1-3    | Shard         | shard1_rs   | Secondary | 27103       |
| shard2-1    | Shard         | shard2_rs   | Primary   | 27201       |
| shard2-2    | Shard         | shard2_rs   | Secondary | 27202       |
| shard2-3    | Shard         | shard2_rs   | Secondary | 27203       |
| mongos      | Router        | —           | —         | 27020       |
| redis       | Cache         | —           | —         | 6379        |
| pymongo_api | Application   | —           | —         | 8080        |

## Запуск

### 1. Поднять контейнеры

```shell
docker compose up -d
```

Проверить статус:

```shell
docker compose ps
```

### 2. Инициализировать шардирование и репликацию

```shell
bash scripts/mongo-init.sh
```

Скрипт последовательно выполняет:
1. Инициализацию replica set для config server (`config_rs`)
2. Инициализацию replica set `shard1_rs` с тремя нодами (shard1-1, shard1-2, shard1-3)
3. Инициализацию replica set `shard2_rs` с тремя нодами (shard2-1, shard2-2, shard2-3)
4. Регистрацию шардов в mongos и включение шардирования для БД `somedb`
5. Шардирование коллекции `helloDoc` по полю `_id` (hashed)
6. Вставку 1000 тестовых документов

## Проверка

Откройте в браузере: http://localhost:8080

Документация API: http://localhost:8080/docs

### Проверка кеширования

Эндпоинт `/<collection>/users` поддерживает кеширование через Redis.
Повторный запрос должен выполняться менее чем за 100 мс:

```shell
# Первый запрос (без кеша)
curl -w "\nTime: %{time_total}s\n" http://localhost:8080/helloDoc/users

# Второй запрос (из кеша, должен быть <100ms)
curl -w "\nTime: %{time_total}s\n" http://localhost:8080/helloDoc/users
```

## Ручная проверка

```shell
# Количество документов через mongos
docker compose exec -T mongos mongosh --port 27020 --quiet --eval "use somedb; print(db.helloDoc.countDocuments())"

# Статус репликации shard1
docker compose exec -T shard1-1 mongosh --port 27017 --quiet --eval "rs.status().members.forEach(m => print(m.name, m.stateStr))"

# Статус репликации shard2
docker compose exec -T shard2-1 mongosh --port 27017 --quiet --eval "rs.status().members.forEach(m => print(m.name, m.stateStr))"
```

## Остановка

```shell
docker compose down -v
```
