CREATE DATABASE IF NOT EXISTS todoapp;
USE todoapp;
CREATE TABLE IF NOT EXISTS init_check (
  id INT PRIMARY KEY,
  message VARCHAR(100)
);statefulSet.yml
INSERT IGNORE INTO init_check VALUES (1, 'init.sql executed');
GRANT ALL PRIVILEGES ON todoapp.* TO 'todo_user'@'%';
FLUSH PRIVILEGES;
