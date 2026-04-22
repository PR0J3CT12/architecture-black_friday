# mongo-sharding

MongoDB шардирование с двумя шардами.

## Архитектура

| Сервис       | Тип            | Replica Set  | Порт (host) |
|--------------|----------------|--------------|-------------|
| configSrv    | Config Server  | config_rs    | 27001       |
| shard1       | Shard          | shard1_rs    | 27002       |
| shard2       | Shard          | shard2_rs    | 27003       |
| mongos       | Router         | —            | 27020       |
| pymongo_api  | Application    | —            | 8080        |

## Запуск

### 1. Поднять контейнеры

```shell
docker compose up -d
```

Проверить статус:

```shell
docker compose ps
```

### 2. Инициализировать шардирование

```shell
bash scripts/mongo-init.sh
```

Скрипт последовательно выполняет:
1. Инициализацию replica set для config server (`config_rs`)
2. Инициализацию replica set для shard1 (`shard1_rs`)
3. Инициализацию replica set для shard2 (`shard2_rs`)
4. Регистрацию шардов в mongos и включение шардирования для БД `somedb`
5. Шардирование коллекции `helloDoc` по полю `_id` (hashed)
6. Вставку 1000 тестовых документов

## Проверка

Откройте в браузере: http://localhost:8080

Документация API: http://localhost:8080/docs

Приложение отобразит количество документов в каждом шарде в формате JSON.

## Ручная проверка документов

```shell
# Всего документов через mongos
docker compose exec -T mongos mongosh --port 27020 --quiet --eval "use somedb; print(db.helloDoc.countDocuments())"

# Документы на shard1
docker compose exec -T shard1 mongosh --port 27017 --quiet --eval "use somedb; print(db.helloDoc.countDocuments())"

# Документы на shard2
docker compose exec -T shard2 mongosh --port 27017 --quiet --eval "use somedb; print(db.helloDoc.countDocuments())"
```

## Остановка

```shell
docker compose down -v
```
