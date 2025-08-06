-- Hive Catalog 初始化脚本
-- 国网电力监控系统 - Fluss 架构改进版
-- 配置 Hive Metastore 作为元数据管理中心

-- ==========================================
-- 1. 创建 Hive Catalog
-- ==========================================
CREATE CATALOG hive_catalog WITH (
    'type' = 'hive',
    'default-database' = 'sgcc_dw',
    'hive-conf-dir' = '/opt/hive/conf',
    'hive-version' = '3.1.3'
);

-- 设置为默认 Catalog
USE CATALOG hive_catalog;

-- ==========================================
-- 2. 创建数据库
-- ==========================================
CREATE DATABASE IF NOT EXISTS sgcc_dw
COMMENT '国网电力监控数据仓库';

USE sgcc_dw;

-- ==========================================
-- 3. 显示当前配置
-- ==========================================
SHOW CATALOGS;
SHOW DATABASES;

-- 显示当前使用的 Catalog 和数据库
SELECT 
    'Hive Catalog initialized successfully' as status,
    'hive_catalog' as current_catalog,
    'sgcc_dw' as current_database;

-- ==========================================
-- 4. 设置 Flink SQL 配置
-- ==========================================
-- 设置检查点间隔
SET 'execution.checkpointing.interval' = '30s';

-- 设置状态后端
SET 'state.backend' = 'hashmap';

-- 设置并行度
SET 'parallelism.default' = '4';

-- 设置 SQL 方言为 Hive
SET 'table.sql-dialect' = 'hive';

-- 设置结果模式
SET 'sql-client.execution.result-mode' = 'table';

-- 设置时区
SET 'table.local-time-zone' = 'Asia/Shanghai';

-- ==========================================
-- 5. 验证配置
-- ==========================================
SHOW CREATE CATALOG hive_catalog;

-- 显示配置信息
SELECT 
    'Configuration completed' as message,
    'Ready for CDC source and Doris sink registration' as next_step;