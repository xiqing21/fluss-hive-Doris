-- =====================================================
-- Flink 注册 Hive Catalog 脚本
-- 功能：在 Flink SQL CLI 中注册 Hive Catalog
-- 版本：v1.0
-- 创建时间：2024-01-15
-- =====================================================

-- 设置 Flink SQL 执行环境
SET 'execution.checkpointing.interval' = '30s';
SET 'execution.checkpointing.mode' = 'EXACTLY_ONCE';
SET 'state.backend' = 'rocksdb';
SET 'state.checkpoints.dir' = 'file:///opt/flink/checkpoints';
SET 'state.savepoints.dir' = 'file:///opt/flink/savepoints';
SET 'parallelism.default' = '2';
SET 'table.exec.source.idle-timeout' = '30s';

-- 显示当前 Catalog
SHOW CATALOGS;

-- 创建 Hive Catalog
CREATE CATALOG hive_catalog WITH (
  'type' = 'hive',
  'default-database' = 'sgcc_dw',
  'hive-conf-dir' = '/opt/hive/conf',
  'hive-version' = '3.1.3'
);

-- 验证 Hive Catalog 创建
SHOW CATALOGS;

-- 使用 Hive Catalog
USE CATALOG hive_catalog;

-- 显示当前 Catalog 信息
SHOW CURRENT CATALOG;

-- 创建数据库（如果不存在）
CREATE DATABASE IF NOT EXISTS sgcc_dw
COMMENT '国网数据仓库 - 通过 Hive Catalog 管理';

-- 显示数据库
SHOW DATABASES;

-- 使用目标数据库
USE sgcc_dw;

-- 显示当前数据库
SHOW CURRENT DATABASE;

-- 显示表（初始应该为空）
SHOW TABLES;

-- 输出成功信息
SELECT 'Hive Catalog 注册成功！可以开始注册 CDC 源表和 Doris 目标表' as result;

-- =====================================================
-- 注意事项：
-- 1. 确保 Hive Metastore 服务已启动
-- 2. 确保 MySQL 数据库连接正常
-- 3. 确保 Flink 有访问 Hive 配置文件的权限
-- 4. 后续可以在此 Catalog 中注册 CDC 源表和 Doris 目标表
-- =====================================================