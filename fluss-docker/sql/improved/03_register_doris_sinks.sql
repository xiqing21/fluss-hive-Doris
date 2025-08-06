-- Doris Sink 表注册脚本
-- 国网电力监控系统 - Fluss 架构改进版
-- 在 Hive Catalog 中注册 Doris Sink 表

-- 确保使用 Hive Catalog
USE CATALOG hive_catalog;
USE sgcc_dw;

-- ==========================================
-- 1. 实时监控大屏指标 Sink 表
-- ==========================================
CREATE TABLE IF NOT EXISTS ads_realtime_dashboard_sink (
    metric_id BIGINT COMMENT '指标ID',
    metric_name STRING COMMENT '指标名称',
    metric_value DECIMAL(15,4) COMMENT '指标数值',
    metric_unit STRING COMMENT '指标单位',
    metric_desc STRING COMMENT '指标描述',
    metric_category STRING COMMENT '指标分类',
    update_time TIMESTAMP(3) COMMENT '更新时间',
    created_at TIMESTAMP(3) COMMENT '创建时间'
) WITH (
    'connector' = 'doris',
    'fenodes' = 'doris-fe:8030',
    'table.identifier' = 'sgcc_dw.ads_realtime_dashboard',
    'username' = 'root',
    'password' = '',
    'sink.label-prefix' = 'realtime_dashboard',
    'sink.properties.format' = 'json',
    'sink.properties.strip_outer_array' = 'true',
    'sink.properties.read_json_by_line' = 'true',
    'sink.buffer-size' = '1024000',
    'sink.buffer-count' = '3',
    'sink.max-retries' = '3'
);

-- ==========================================
-- 2. 设备健康度分析 Sink 表
-- ==========================================
CREATE TABLE IF NOT EXISTS ads_equipment_health_sink (
    equipment_id STRING COMMENT '设备编号',
    equipment_name STRING COMMENT '设备名称',
    equipment_type STRING COMMENT '设备类型',
    location STRING COMMENT '设备位置',
    health_score DECIMAL(5,2) COMMENT '健康度评分',
    risk_level STRING COMMENT '风险等级',
    temperature_avg DECIMAL(5,2) COMMENT '平均温度',
    load_rate_avg DECIMAL(5,2) COMMENT '平均负载率',
    efficiency_avg DECIMAL(5,2) COMMENT '平均效率',
    fault_count INT COMMENT '故障次数',
    maintenance_days INT COMMENT '距离上次维护天数',
    prediction_score DECIMAL(5,2) COMMENT '故障预测评分',
    recommendation STRING COMMENT '维护建议',
    analysis_time TIMESTAMP(3) COMMENT '分析时间',
    created_at TIMESTAMP(3) COMMENT '创建时间'
) WITH (
    'connector' = 'doris',
    'fenodes' = 'doris-fe:8030',
    'table.identifier' = 'sgcc_dw.ads_equipment_health',
    'username' = 'root',
    'password' = '',
    'sink.label-prefix' = 'equipment_health',
    'sink.properties.format' = 'json',
    'sink.properties.strip_outer_array' = 'true',
    'sink.properties.read_json_by_line' = 'true',
    'sink.buffer-size' = '1024000',
    'sink.buffer-count' = '3',
    'sink.max-retries' = '3'
);

-- ==========================================
-- 3. 客户用电行为分析 Sink 表
-- ==========================================
CREATE TABLE IF NOT EXISTS ads_customer_behavior_sink (
    behavior_id BIGINT COMMENT '行为分析ID',
    customer_id STRING COMMENT '客户编号',
    customer_name STRING COMMENT '客户名称',
    customer_type STRING COMMENT '客户类型',
    analysis_period STRING COMMENT '分析周期',
    total_consumption DECIMAL(12,4) COMMENT '总用电量',
    avg_power DECIMAL(10,4) COMMENT '平均功率',
    peak_power DECIMAL(10,4) COMMENT '峰值功率',
    power_factor_avg DECIMAL(4,3) COMMENT '平均功率因数',
    load_pattern STRING COMMENT '负荷模式',
    anomaly_count INT COMMENT '异常次数',
    cost_estimation DECIMAL(12,2) COMMENT '预估电费',
    efficiency_rating STRING COMMENT '用电效率等级',
    carbon_emission DECIMAL(10,4) COMMENT '碳排放量',
    analysis_time TIMESTAMP(3) COMMENT '分析时间',
    created_at TIMESTAMP(3) COMMENT '创建时间'
) WITH (
    'connector' = 'doris',
    'fenodes' = 'doris-fe:8030',
    'table.identifier' = 'sgcc_dw.ads_customer_behavior',
    'username' = 'root',
    'password' = '',
    'sink.label-prefix' = 'customer_behavior',
    'sink.properties.format' = 'json',
    'sink.properties.strip_outer_array' = 'true',
    'sink.properties.read_json_by_line' = 'true',
    'sink.buffer-size' = '1024000',
    'sink.buffer-count' = '3',
    'sink.max-retries' = '3'
);

-- ==========================================
-- 4. 告警统计分析 Sink 表
-- ==========================================
CREATE TABLE IF NOT EXISTS ads_alert_statistics_sink (
    alert_date DATE COMMENT '告警日期',
    alert_type STRING COMMENT '告警类型',
    alert_level STRING COMMENT '告警级别',
    equipment_type STRING COMMENT '设备类型',
    location STRING COMMENT '位置',
    alert_count INT COMMENT '告警次数',
    resolved_count INT COMMENT '已解决次数',
    avg_response_time DECIMAL(10,2) COMMENT '平均响应时间(分钟)',
    avg_resolution_time DECIMAL(10,2) COMMENT '平均解决时间(分钟)',
    critical_count INT COMMENT '严重告警次数',
    created_at TIMESTAMP(3) COMMENT '创建时间'
) WITH (
    'connector' = 'doris',
    'fenodes' = 'doris-fe:8030',
    'table.identifier' = 'sgcc_dw.ads_alert_statistics',
    'username' = 'root',
    'password' = '',
    'sink.label-prefix' = 'alert_statistics',
    'sink.properties.format' = 'json',
    'sink.properties.strip_outer_array' = 'true',
    'sink.properties.read_json_by_line' = 'true',
    'sink.buffer-size' = '1024000',
    'sink.buffer-count' = '3',
    'sink.max-retries' = '3'
);

-- ==========================================
-- 5. 电力质量分析 Sink 表
-- ==========================================
CREATE TABLE IF NOT EXISTS ads_power_quality_sink (
    analysis_date DATE COMMENT '分析日期',
    equipment_id STRING COMMENT '设备编号',
    customer_id STRING COMMENT '客户编号',
    voltage_level INT COMMENT '电压等级',
    location STRING COMMENT '位置',
    voltage_deviation_avg DECIMAL(8,4) COMMENT '平均电压偏差',
    frequency_deviation_avg DECIMAL(8,4) COMMENT '平均频率偏差',
    harmonic_distortion_avg DECIMAL(8,4) COMMENT '平均谐波畸变率',
    power_factor_avg DECIMAL(4,3) COMMENT '平均功率因数',
    voltage_unbalance_avg DECIMAL(8,4) COMMENT '平均电压不平衡度',
    quality_score DECIMAL(5,2) COMMENT '电能质量评分',
    quality_grade STRING COMMENT '电能质量等级',
    sample_count INT COMMENT '采样次数',
    created_at TIMESTAMP(3) COMMENT '创建时间'
) WITH (
    'connector' = 'doris',
    'fenodes' = 'doris-fe:8030',
    'table.identifier' = 'sgcc_dw.ads_power_quality',
    'username' = 'root',
    'password' = '',
    'sink.label-prefix' = 'power_quality',
    'sink.properties.format' = 'json',
    'sink.properties.strip_outer_array' = 'true',
    'sink.properties.read_json_by_line' = 'true',
    'sink.buffer-size' = '1024000',
    'sink.buffer-count' = '3',
    'sink.max-retries' = '3'
);

-- ==========================================
-- 6. 风险评估汇总 Sink 表
-- ==========================================
CREATE TABLE IF NOT EXISTS ads_risk_assessment_sink (
    risk_id BIGINT COMMENT '风险评估ID',
    assessment_date DATE COMMENT '评估日期',
    risk_category STRING COMMENT '风险类别',
    equipment_id STRING COMMENT '设备编号',
    customer_id STRING COMMENT '客户编号',
    location STRING COMMENT '位置',
    risk_score DECIMAL(5,2) COMMENT '风险评分',
    risk_level STRING COMMENT '风险等级',
    risk_description STRING COMMENT '风险描述',
    mitigation_measures STRING COMMENT '缓解措施',
    probability DECIMAL(4,3) COMMENT '发生概率',
    impact_score DECIMAL(5,2) COMMENT '影响评分',
    residual_risk DECIMAL(5,2) COMMENT '剩余风险',
    assessment_by STRING COMMENT '评估人员',
    next_assessment_date DATE COMMENT '下次评估日期',
    created_at TIMESTAMP(3) COMMENT '创建时间'
) WITH (
    'connector' = 'doris',
    'fenodes' = 'doris-fe:8030',
    'table.identifier' = 'sgcc_dw.ads_risk_assessment',
    'username' = 'root',
    'password' = '',
    'sink.label-prefix' = 'risk_assessment',
    'sink.properties.format' = 'json',
    'sink.properties.strip_outer_array' = 'true',
    'sink.properties.read_json_by_line' = 'true',
    'sink.buffer-size' = '1024000',
    'sink.buffer-count' = '3',
    'sink.max-retries' = '3'
);

-- ==========================================
-- 7. 能效分析 Sink 表
-- ==========================================
CREATE TABLE IF NOT EXISTS ads_energy_efficiency_sink (
    analysis_date DATE COMMENT '分析日期',
    customer_id STRING COMMENT '客户编号',
    customer_type STRING COMMENT '客户类型',
    industry_type STRING COMMENT '行业类型',
    location STRING COMMENT '位置',
    total_consumption DECIMAL(12,4) COMMENT '总用电量(kWh)',
    peak_demand DECIMAL(10,4) COMMENT '最大需量(kW)',
    load_factor DECIMAL(4,3) COMMENT '负荷率',
    power_factor_avg DECIMAL(4,3) COMMENT '平均功率因数',
    energy_intensity DECIMAL(10,4) COMMENT '能耗强度',
    efficiency_score DECIMAL(5,2) COMMENT '能效评分',
    efficiency_grade STRING COMMENT '能效等级',
    carbon_emission DECIMAL(10,4) COMMENT '碳排放量(tCO2)',
    cost_per_kwh DECIMAL(8,4) COMMENT '单位电价(元/kWh)',
    total_cost DECIMAL(12,2) COMMENT '总电费(元)',
    benchmark_comparison DECIMAL(5,2) COMMENT '基准对比(%)',
    improvement_potential DECIMAL(5,2) COMMENT '改进潜力(%)',
    created_at TIMESTAMP(3) COMMENT '创建时间'
) WITH (
    'connector' = 'doris',
    'fenodes' = 'doris-fe:8030',
    'table.identifier' = 'sgcc_dw.ads_energy_efficiency',
    'username' = 'root',
    'password' = '',
    'sink.label-prefix' = 'energy_efficiency',
    'sink.properties.format' = 'json',
    'sink.properties.strip_outer_array' = 'true',
    'sink.properties.read_json_by_line' = 'true',
    'sink.buffer-size' = '1024000',
    'sink.buffer-count' = '3',
    'sink.max-retries' = '3'
);

-- ==========================================
-- 8. 验证 Doris Sink 表注册
-- ==========================================
SHOW TABLES;

-- 显示表结构
DESCRIBE ads_realtime_dashboard_sink;
DESCRIBE ads_equipment_health_sink;
DESCRIBE ads_customer_behavior_sink;
DESCRIBE ads_alert_statistics_sink;
DESCRIBE ads_power_quality_sink;
DESCRIBE ads_risk_assessment_sink;
DESCRIBE ads_energy_efficiency_sink;

-- 显示注册结果
SELECT 
    'Doris sink tables registered successfully' as status,
    COUNT(*) as sink_table_count
FROM information_schema.tables 
WHERE table_schema = 'sgcc_dw' 
AND table_name LIKE '%_sink';