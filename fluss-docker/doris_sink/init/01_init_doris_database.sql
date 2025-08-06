-- =====================================================
-- Doris 数据库初始化脚本
-- 功能：创建 SGCC 电力监控系统的 Doris 数据库和基础配置
-- 版本：v1.0
-- 创建时间：2024-01-15
-- =====================================================

-- 创建数据库
CREATE DATABASE IF NOT EXISTS sgcc_dw
COMMENT '国网电力数据仓库 - ADS 分析层';

-- 使用数据库
USE sgcc_dw;

-- 设置会话变量
SET enable_vectorized_engine = true;
SET batch_size = 4096;
SET query_timeout = 300;

-- 显示创建结果
SHOW DATABASES LIKE 'sgcc_dw';

-- 显示数据库信息
SHOW CREATE DATABASE sgcc_dw;

SELECT 'Doris 数据库 sgcc_dw 创建成功！' as result;