-- =====================================================
-- Flink SQL Catalog 初始化脚本
-- 功能：配置 Hive Catalog 和 Doris Catalog，解决元数据持久化问题
-- 版本：v1.0
-- 创建时间：2024-01-15
-- =====================================================

-- =====================================================
-- 1. 设置 Flink 基础配置
-- =====================================================

-- 设置检查点间隔
SET 'execution.checkpointing.interval' = '30s';

-- 设置状态后端
SET 'state.backend' = 'hashmap';

-- 设置检查点存储
SET 'state.checkpoints.dir' = 'file:///tmp/flink-checkpoints';

-- 设置保存点存储
SET 'state.savepoints.dir' = 'file:///tmp/flink-savepoints';

-- 设置并行度
SET 'parallelism.default' = '4';

-- 设置状态 TTL
SET 'table.exec.state.ttl' = '1d';

-- 设置空闲状态保留时间
SET 'table.exec.state.idle-retention-time' = '1h';

-- 优化 CDC 处理性能
SET 'table.exec.mini-batch.enabled' = 'true';
SET 'table.exec.mini-batch.allow-latency' = '1s';
SET 'table.exec.mini-batch.size' = '1000';

-- 设置时区
SET 'table.local-time-zone' = 'Asia/Shanghai';

-- =====================================================
-- 2. 创建 Hive Catalog (用于元数据持久化)
-- =====================================================

CREATE CATALOG hive_catalog WITH (
    'type' = 'hive',
    'default-database' = 'sgcc_dw',
    'hive-conf-dir' = '/opt/hive/conf',
    'hadoop-conf-dir' = '/opt/hadoop/conf'
);

-- 设置 Hive Catalog 为默认 Catalog
USE CATALOG hive_catalog;

-- 创建默认数据库
CREATE DATABASE IF NOT EXISTS sgcc_dw
COMMENT '国网电力数据仓库 - 流处理层';

-- 使用默认数据库
USE sgcc_dw;

-- =====================================================
-- 3. 保持 Fluss Catalog 配置
-- =====================================================

-- 创建 Fluss Catalog (保持原有配置)
CREATE CATALOG fluss_catalog WITH (
    'type' = 'fluss',
    'bootstrap.servers' = 'coordinator-server:9123'
);

-- 在 Fluss Catalog 中创建数据库
USE CATALOG fluss_catalog;
CREATE DATABASE IF NOT EXISTS sgcc_dw;
USE sgcc_dw;

-- 切换回 Hive Catalog 作为主要工作环境
USE CATALOG hive_catalog;
USE sgcc_dw;

-- =====================================================
-- 4. 显示配置结果
-- =====================================================

-- 显示所有 Catalog
SHOW CATALOGS;

-- 显示当前 Catalog
SHOW CURRENT CATALOG;

-- 显示当前数据库
SHOW CURRENT DATABASE;

-- 显示数据库列表
SHOW DATABASES;

SELECT 'Flink Catalog 配置完成！当前使用 Hive Catalog 进行元数据管理。' as result;