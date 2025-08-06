-- Hive Metastore 数据库初始化脚本
-- 创建 Hive Metastore 数据库和用户权限

-- 确保数据库存在
CREATE DATABASE IF NOT EXISTS hive_metastore CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

-- 创建用户并授权（如果不存在）
CREATE USER IF NOT EXISTS 'hive_user'@'%' IDENTIFIED BY 'hive_pass_2024';

-- 授予所有权限
GRANT ALL PRIVILEGES ON hive_metastore.* TO 'hive_user'@'%';

-- 刷新权限
FLUSH PRIVILEGES;

-- 使用 hive_metastore 数据库
USE hive_metastore;

-- 创建 SGCC 数据仓库相关的数据库记录
-- 注意：这些记录将在 Flink SQL 中通过 Hive Catalog 创建时自动生成
-- 这里只是预先准备数据库环境

-- 显示创建结果
SELECT 'Hive Metastore database initialized successfully' AS status;
SHOW DATABASES;