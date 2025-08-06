-- =====================================================
-- Hive Metastore 初始化脚本
-- 功能：初始化 Hive Metastore 数据库和基础配置
-- 版本：v1.0
-- 创建时间：2024-01-15
-- =====================================================

-- 创建 Hive Metastore 数据库
CREATE DATABASE IF NOT EXISTS hive_metastore
CHARACTER SET utf8mb4
COLLATE utf8mb4_unicode_ci
COMMENT 'Hive Metastore 元数据存储数据库';

-- 使用 Hive Metastore 数据库
USE hive_metastore;

-- 创建 Hive 用户并授权
CREATE USER IF NOT EXISTS 'hive_user'@'%' IDENTIFIED BY 'hive_pass_2024';
GRANT ALL PRIVILEGES ON hive_metastore.* TO 'hive_user'@'%';
FLUSH PRIVILEGES;

-- 显示创建结果
SHOW DATABASES LIKE 'hive_metastore';
SELECT 'Hive Metastore 数据库初始化完成！' as result;

-- 显示用户权限
SHOW GRANTS FOR 'hive_user'@'%';