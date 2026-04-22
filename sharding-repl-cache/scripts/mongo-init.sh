#!/bin/bash

set -e

echo "=== Step 1: Initializing config server replica set ==="
docker compose exec -T configSrv mongosh --port 27017 --quiet << 'EOF'
rs.initiate({
  _id: "config_rs",
  configsvr: true,
  members: [{ _id: 0, host: "configSrv:27017" }]
});
EOF

sleep 5

echo "=== Step 2: Initializing shard1 replica set (3 members) ==="
docker compose exec -T shard1-1 mongosh --port 27017 --quiet << 'EOF'
rs.initiate({
  _id: "shard1_rs",
  members: [
    { _id: 0, host: "shard1-1:27017", priority: 2 },
    { _id: 1, host: "shard1-2:27017", priority: 1 },
    { _id: 2, host: "shard1-3:27017", priority: 1 }
  ]
});
EOF

sleep 10

echo "=== Step 3: Initializing shard2 replica set (3 members) ==="
docker compose exec -T shard2-1 mongosh --port 27017 --quiet << 'EOF'
rs.initiate({
  _id: "shard2_rs",
  members: [
    { _id: 0, host: "shard2-1:27017", priority: 2 },
    { _id: 1, host: "shard2-2:27017", priority: 1 },
    { _id: 2, host: "shard2-3:27017", priority: 1 }
  ]
});
EOF

sleep 10

echo "=== Step 4: Adding shards and enabling sharding ==="
docker compose exec -T mongos mongosh --port 27020 --quiet << 'EOF'
sh.addShard("shard1_rs/shard1-1:27017,shard1-2:27017,shard1-3:27017");
sh.addShard("shard2_rs/shard2-1:27017,shard2-2:27017,shard2-3:27017");
sh.enableSharding("somedb");
sh.shardCollection("somedb.helloDoc", { "_id": "hashed" });
EOF

sleep 3

echo "=== Step 5: Inserting test data (1000 documents) ==="
docker compose exec -T mongos mongosh --port 27020 --quiet << 'EOF'
use somedb
for (var i = 0; i < 1000; i++) db.helloDoc.insertOne({ age: i, name: "ly" + i });
print("Inserted 1000 documents");
EOF

echo ""
echo "=== Verification ==="
echo "--- Total documents (via mongos) ---"
docker compose exec -T mongos mongosh --port 27020 --quiet << 'EOF'
use somedb
print("Total:", db.helloDoc.countDocuments());
EOF

echo "--- Documents on shard1-1 (PRIMARY) ---"
docker compose exec -T shard1-1 mongosh --port 27017 --quiet << 'EOF'
use somedb
print("Shard1:", db.helloDoc.countDocuments());
EOF

echo "--- Documents on shard2-1 (PRIMARY) ---"
docker compose exec -T shard2-1 mongosh --port 27017 --quiet << 'EOF'
use somedb
print("Shard2:", db.helloDoc.countDocuments());
EOF

echo "--- Replica set status for shard1_rs ---"
docker compose exec -T shard1-1 mongosh --port 27017 --quiet << 'EOF'
rs.status().members.forEach(m => print(m.name, m.stateStr));
EOF

echo "--- Replica set status for shard2_rs ---"
docker compose exec -T shard2-1 mongosh --port 27017 --quiet << 'EOF'
rs.status().members.forEach(m => print(m.name, m.stateStr));
EOF

echo ""
echo "=== Done! Open http://localhost:8080 to verify ==="
echo "=== Test caching: curl http://localhost:8080/helloDoc/users (second call should be <100ms) ==="
