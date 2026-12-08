CREATE DATABASE IF NOT EXISTS tododb
  CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
-- Apply the collation even when MYSQL_DATABASE created the database first.
ALTER DATABASE tododb CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
