-- Doris 数据库和表结构初始化脚本
-- 国网电力监控系统 - Fluss 架构改进版
-- 创建 SGCC 数据仓库的 ADS 层分析表

-- 创建数据库
CREATE DATABASE IF NOT EXISTS sgcc_dw
COMMENT '国网电力监控数据仓库';

USE sgcc_dw;

-- ==========================================
-- 1. 实时监控大屏指标表 (Duplicate 模型)
-- ==========================================
CREATE TABLE IF NOT EXISTS ads_realtime_dashboard (
    metric_id BIGINT NOT NULL COMMENT '指标ID',
    metric_name VARCHAR(100) NOT NULL COMMENT '指标名称',
    metric_value DECIMAL(15,4) NOT NULL COMMENT '指标数值',
    metric_unit VARCHAR(20) COMMENT '指标单位',
    metric_desc VARCHAR(200) COMMENT '指标描述',
    metric_category VARCHAR(50) COMMENT '指标分类',
    update_time DATETIME NOT NULL COMMENT '更新时间',
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间'
)
DUPLICATE KEY(metric_id, metric_name, update_time)
COMMENT '实时监控大屏指标表'
PARTITION BY RANGE(update_time) (
    PARTITION p20240101 VALUES [('2024-01-01'), ('2024-01-02')),
    PARTITION p20240102 VALUES [('2024-01-02'), ('2024-01-03')),
    PARTITION p20240103 VALUES [('2024-01-03'), ('2024-01-04'))
)
DISTRIBUTED BY HASH(metric_name) BUCKETS 5
PROPERTIES (
    "replication_allocation" = "tag.location.default: 1",
    "storage_format" = "V2",
    "compression" = "LZ4",
    "dynamic_partition.enable" = "true",
    "dynamic_partition.time_unit" = "DAY",
    "dynamic_partition.start" = "-7",
    "dynamic_partition.end" = "3",
    "dynamic_partition.prefix" = "p",
    "dynamic_partition.buckets" = "5"
);

-- ==========================================
-- 2. 设备健康度分析表 (Aggregate 模型)
-- ==========================================
CREATE TABLE IF NOT EXISTS ads_equipment_health (
    equipment_id VARCHAR(50) NOT NULL COMMENT '设备编号',
    equipment_name VARCHAR(100) NOT NULL COMMENT '设备名称',
    equipment_type VARCHAR(50) NOT NULL COMMENT '设备类型',
    location VARCHAR(200) NOT NULL COMMENT '设备位置',
    health_score DECIMAL(5,2) NOT NULL COMMENT '健康度评分',
    risk_level VARCHAR(20) NOT NULL COMMENT '风险等级',
    temperature_avg DECIMAL(5,2) SUM COMMENT '平均温度',
    load_rate_avg DECIMAL(5,2) SUM COMMENT '平均负载率',
    efficiency_avg DECIMAL(5,2) SUM COMMENT '平均效率',
    fault_count INT SUM DEFAULT '0' COMMENT '故障次数',
    maintenance_days INT REPLACE COMMENT '距离上次维护天数',
    prediction_score DECIMAL(5,2) REPLACE COMMENT '故障预测评分',
    recommendation STRING REPLACE COMMENT '维护建议',
    analysis_time DATETIME NOT NULL COMMENT '分析时间',
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间'
)
AGGREGATE KEY(equipment_id, equipment_name, equipment_type, location, health_score, risk_level, analysis_time)
COMMENT '设备健康度分析表'
PARTITION BY RANGE(analysis_time) (
    PARTITION p20240101 VALUES [('2024-01-01'), ('2024-02-01')),
    PARTITION p20240201 VALUES [('2024-02-01'), ('2024-03-01')),
    PARTITION p20240301 VALUES [('2024-03-01'), ('2024-04-01'))
)
DISTRIBUTED BY HASH(equipment_id) BUCKETS 10
PROPERTIES (
    "replication_allocation" = "tag.location.default: 1",
    "storage_format" = "V2",
    "compression" = "LZ4"
);

-- ==========================================
-- 3. 客户用电行为分析表 (Unique 模型)
-- ==========================================
CREATE TABLE IF NOT EXISTS ads_customer_behavior (
    behavior_id BIGINT NOT NULL COMMENT '行为分析ID',
    customer_id VARCHAR(50) NOT NULL COMMENT '客户编号',
    customer_name VARCHAR(100) NOT NULL COMMENT '客户名称',
    customer_type VARCHAR(50) NOT NULL COMMENT '客户类型',
    analysis_period VARCHAR(20) NOT NULL COMMENT '分析周期',
    total_consumption DECIMAL(12,4) COMMENT '总用电量',
    avg_power DECIMAL(10,4) COMMENT '平均功率',
    peak_power DECIMAL(10,4) COMMENT '峰值功率',
    power_factor_avg DECIMAL(4,3) COMMENT '平均功率因数',
    load_pattern VARCHAR(50) COMMENT '负荷模式',
    anomaly_count INT DEFAULT '0' COMMENT '异常次数',
    cost_estimation DECIMAL(12,2) COMMENT '预估电费',
    efficiency_rating VARCHAR(20) COMMENT '用电效率等级',
    carbon_emission DECIMAL(10,4) COMMENT '碳排放量',
    analysis_time DATETIME NOT NULL COMMENT '分析时间',
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间'
)
UNIQUE KEY(behavior_id)
COMMENT '客户用电行为分析表'
PARTITION BY RANGE(analysis_time) (
    PARTITION p20240101 VALUES [('2024-01-01'), ('2024-02-01')),
    PARTITION p20240201 VALUES [('2024-02-01'), ('2024-03-01')),
    PARTITION p20240301 VALUES [('2024-03-01'), ('2024-04-01'))
)
DISTRIBUTED BY HASH(customer_id) BUCKETS 10
PROPERTIES (
    "replication_allocation" = "tag.location.default: 1",
    "storage_format" = "V2",
    "compression" = "LZ4"
);

-- ==========================================
-- 4. 告警统计分析表 (Aggregate 模型)
-- ==========================================
CREATE TABLE IF NOT EXISTS ads_alert_statistics (
    alert_date DATE NOT NULL COMMENT '告警日期',
    alert_type VARCHAR(50) NOT NULL COMMENT '告警类型',
    alert_level VARCHAR(20) NOT NULL COMMENT '告警级别',
    equipment_type VARCHAR(50) NOT NULL COMMENT '设备类型',
    location VARCHAR(200) NOT NULL COMMENT '位置',
    alert_count INT SUM DEFAULT '0' COMMENT '告警次数',
    resolved_count INT SUM DEFAULT '0' COMMENT '已解决次数',
    avg_response_time DECIMAL(10,2) SUM COMMENT '平均响应时间(分钟)',
    avg_resolution_time DECIMAL(10,2) SUM COMMENT '平均解决时间(分钟)',
    critical_count INT SUM DEFAULT '0' COMMENT '严重告警次数',
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间'
)
AGGREGATE KEY(alert_date, alert_type, alert_level, equipment_type, location)
COMMENT '告警统计分析表'
PARTITION BY RANGE(alert_date) (
    PARTITION p20240101 VALUES [('2024-01-01'), ('2024-02-01')),
    PARTITION p20240201 VALUES [('2024-02-01'), ('2024-03-01')),
    PARTITION p20240301 VALUES [('2024-03-01'), ('2024-04-01'))
)
DISTRIBUTED BY HASH(alert_type) BUCKETS 8
PROPERTIES (
    "replication_allocation" = "tag.location.default: 1",
    "storage_format" = "V2",
    "compression" = "LZ4"
);

-- ==========================================
-- 5. 电力质量分析表 (Aggregate 模型)
-- ==========================================
CREATE TABLE IF NOT EXISTS ads_power_quality (
    analysis_date DATE NOT NULL COMMENT '分析日期',
    equipment_id VARCHAR(50) NOT NULL COMMENT '设备编号',
    customer_id VARCHAR(50) NOT NULL COMMENT '客户编号',
    voltage_level INT NOT NULL COMMENT '电压等级',
    location VARCHAR(200) NOT NULL COMMENT '位置',
    voltage_deviation_avg DECIMAL(8,4) SUM COMMENT '平均电压偏差',
    frequency_deviation_avg DECIMAL(8,4) SUM COMMENT '平均频率偏差',
    harmonic_distortion_avg DECIMAL(8,4) SUM COMMENT '平均谐波畸变率',
    power_factor_avg DECIMAL(4,3) SUM COMMENT '平均功率因数',
    voltage_unbalance_avg DECIMAL(8,4) SUM COMMENT '平均电压不平衡度',
    quality_score DECIMAL(5,2) REPLACE COMMENT '电能质量评分',
    quality_grade VARCHAR(10) REPLACE COMMENT '电能质量等级',
    sample_count INT SUM DEFAULT '0' COMMENT '采样次数',
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间'
)
AGGREGATE KEY(analysis_date, equipment_id, customer_id, voltage_level, location)
COMMENT '电力质量分析表'
PARTITION BY RANGE(analysis_date) (
    PARTITION p20240101 VALUES [('2024-01-01'), ('2024-02-01')),
    PARTITION p20240201 VALUES [('2024-02-01'), ('2024-03-01')),
    PARTITION p20240301 VALUES [('2024-03-01'), ('2024-04-01'))
)
DISTRIBUTED BY HASH(equipment_id) BUCKETS 10
PROPERTIES (
    "replication_allocation" = "tag.location.default: 1",
    "storage_format" = "V2",
    "compression" = "LZ4"
);

-- ==========================================
-- 6. 风险评估汇总表 (Unique 模型)
-- ==========================================
CREATE TABLE IF NOT EXISTS ads_risk_assessment (
    risk_id BIGINT NOT NULL COMMENT '风险评估ID',
    assessment_date DATE NOT NULL COMMENT '评估日期',
    risk_category VARCHAR(50) NOT NULL COMMENT '风险类别',
    equipment_id VARCHAR(50) COMMENT '设备编号',
    customer_id VARCHAR(50) COMMENT '客户编号',
    location VARCHAR(200) COMMENT '位置',
    risk_score DECIMAL(5,2) COMMENT '风险评分',
    risk_level VARCHAR(20) COMMENT '风险等级',
    risk_description TEXT COMMENT '风险描述',
    mitigation_measures TEXT COMMENT '缓解措施',
    probability DECIMAL(4,3) COMMENT '发生概率',
    impact_score DECIMAL(5,2) COMMENT '影响评分',
    residual_risk DECIMAL(5,2) COMMENT '剩余风险',
    assessment_by VARCHAR(100) COMMENT '评估人员',
    next_assessment_date DATE COMMENT '下次评估日期',
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间'
)
UNIQUE KEY(risk_id)
COMMENT '风险评估汇总表'
PARTITION BY RANGE(assessment_date) (
    PARTITION p20240101 VALUES [('2024-01-01'), ('2024-02-01')),
    PARTITION p20240201 VALUES [('2024-02-01'), ('2024-03-01')),
    PARTITION p20240301 VALUES [('2024-03-01'), ('2024-04-01'))
)
DISTRIBUTED BY HASH(risk_id) BUCKETS 8
PROPERTIES (
    "replication_allocation" = "tag.location.default: 1",
    "storage_format" = "V2",
    "compression" = "LZ4"
);

-- ==========================================
-- 7. 能效分析表 (Aggregate 模型)
-- ==========================================
CREATE TABLE IF NOT EXISTS ads_energy_efficiency (
    analysis_date DATE NOT NULL COMMENT '分析日期',
    customer_id VARCHAR(50) NOT NULL COMMENT '客户编号',
    customer_type VARCHAR(50) NOT NULL COMMENT '客户类型',
    industry_type VARCHAR(50) NOT NULL COMMENT '行业类型',
    location VARCHAR(200) NOT NULL COMMENT '位置',
    total_consumption DECIMAL(12,4) SUM COMMENT '总用电量(kWh)',
    peak_demand DECIMAL(10,4) MAX COMMENT '最大需量(kW)',
    load_factor DECIMAL(4,3) SUM COMMENT '负荷率',
    power_factor_avg DECIMAL(4,3) SUM COMMENT '平均功率因数',
    energy_intensity DECIMAL(10,4) SUM COMMENT '能耗强度',
    efficiency_score DECIMAL(5,2) REPLACE COMMENT '能效评分',
    efficiency_grade VARCHAR(10) REPLACE COMMENT '能效等级',
    carbon_emission DECIMAL(10,4) SUM COMMENT '碳排放量(tCO2)',
    cost_per_kwh DECIMAL(8,4) SUM COMMENT '单位电价(元/kWh)',
    total_cost DECIMAL(12,2) SUM COMMENT '总电费(元)',
    benchmark_comparison DECIMAL(5,2) REPLACE COMMENT '基准对比(%)',
    improvement_potential DECIMAL(5,2) REPLACE COMMENT '改进潜力(%)',
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间'
)
AGGREGATE KEY(analysis_date, customer_id, customer_type, industry_type, location)
COMMENT '能效分析表'
PARTITION BY RANGE(analysis_date) (
    PARTITION p20240101 VALUES [('2024-01-01'), ('2024-02-01')),
    PARTITION p20240201 VALUES [('2024-02-01'), ('2024-03-01')),
    PARTITION p20240301 VALUES [('2024-03-01'), ('2024-04-01'))
)
DISTRIBUTED BY HASH(customer_id) BUCKETS 10
PROPERTIES (
    "replication_allocation" = "tag.location.default: 1",
    "storage_format" = "V2",
    "compression" = "LZ4"
);

-- ==========================================
-- 创建索引优化查询性能
-- ==========================================

-- 为设备健康度表创建 Bloom Filter 索引
ALTER TABLE ads_equipment_health 
SET ("bloom_filter_columns" = "equipment_id,equipment_type");

-- 为客户行为表创建 Bitmap 索引
ALTER TABLE ads_customer_behavior 
SET ("bitmap_columns" = "customer_type,analysis_period,efficiency_rating");

-- 为告警统计表创建 Bitmap 索引
ALTER TABLE ads_alert_statistics 
SET ("bitmap_columns" = "alert_type,alert_level,equipment_type");

-- 为电力质量表创建 Bloom Filter 索引
ALTER TABLE ads_power_quality 
SET ("bloom_filter_columns" = "equipment_id,customer_id");

-- 为能效分析表创建 Bitmap 索引
ALTER TABLE ads_energy_efficiency 
SET ("bitmap_columns" = "customer_type,industry_type,efficiency_grade");

-- ==========================================
-- 创建物化视图加速查询
-- ==========================================

-- 创建设备类型统计物化视图
CREATE MATERIALIZED VIEW mv_equipment_type_stats AS
SELECT 
    equipment_type,
    COUNT(*) as equipment_count,
    AVG(health_score) as avg_health_score,
    COUNT(CASE WHEN risk_level = 'HIGH' THEN 1 END) as high_risk_count,
    DATE(analysis_time) as analysis_date
FROM ads_equipment_health
GROUP BY equipment_type, DATE(analysis_time);

-- 创建客户类型用电统计物化视图
CREATE MATERIALIZED VIEW mv_customer_consumption_stats AS
SELECT 
    customer_type,
    analysis_period,
    SUM(total_consumption) as total_consumption_sum,
    AVG(avg_power) as avg_power_mean,
    COUNT(*) as customer_count,
    DATE(analysis_time) as analysis_date
FROM ads_customer_behavior
GROUP BY customer_type, analysis_period, DATE(analysis_time);

-- 显示创建结果
SELECT 'SGCC Doris tables created successfully' AS status;
SHOW TABLES;