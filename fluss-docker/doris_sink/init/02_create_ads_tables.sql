-- =====================================================
-- Doris ADS 层分析表创建脚本
-- 功能：创建电力监控系统的核心分析表
-- 版本：v1.0
-- 创建时间：2024-01-15
-- =====================================================

USE sgcc_dw;

-- =====================================================
-- 1. 设备健康度分析表 (Aggregate 模型)
-- =====================================================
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
PARTITION BY RANGE(analysis_time) (
    PARTITION p20240101 VALUES [('2024-01-01'), ('2024-02-01')),
    PARTITION p20240201 VALUES [('2024-02-01'), ('2024-03-01')),
    PARTITION p20240301 VALUES [('2024-03-01'), ('2024-04-01')),
    PARTITION p20240401 VALUES [('2024-04-01'), ('2024-05-01')),
    PARTITION p20240501 VALUES [('2024-05-01'), ('2024-06-01')),
    PARTITION p20240601 VALUES [('2024-06-01'), ('2024-07-01'))
)
DISTRIBUTED BY HASH(equipment_id) BUCKETS 10
PROPERTIES (
    "replication_allocation" = "tag.location.default: 1",
    "storage_format" = "V2",
    "compression" = "LZ4",
    "dynamic_partition.enable" = "true",
    "dynamic_partition.time_unit" = "MONTH",
    "dynamic_partition.start" = "-6",
    "dynamic_partition.end" = "3",
    "dynamic_partition.prefix" = "p",
    "dynamic_partition.buckets" = "10"
);

-- =====================================================
-- 2. 客户用电行为分析表 (Unique 模型)
-- =====================================================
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
PARTITION BY RANGE(analysis_time) (
    PARTITION p20240101 VALUES [('2024-01-01'), ('2024-02-01')),
    PARTITION p20240201 VALUES [('2024-02-01'), ('2024-03-01')),
    PARTITION p20240301 VALUES [('2024-03-01'), ('2024-04-01')),
    PARTITION p20240401 VALUES [('2024-04-01'), ('2024-05-01')),
    PARTITION p20240501 VALUES [('2024-05-01'), ('2024-06-01')),
    PARTITION p20240601 VALUES [('2024-06-01'), ('2024-07-01'))
)
DISTRIBUTED BY HASH(customer_id) BUCKETS 10
PROPERTIES (
    "replication_allocation" = "tag.location.default: 1",
    "storage_format" = "V2",
    "compression" = "LZ4",
    "dynamic_partition.enable" = "true",
    "dynamic_partition.time_unit" = "MONTH",
    "dynamic_partition.start" = "-6",
    "dynamic_partition.end" = "3",
    "dynamic_partition.prefix" = "p",
    "dynamic_partition.buckets" = "10"
);

-- =====================================================
-- 3. 实时监控大屏指标表 (Duplicate 模型)
-- =====================================================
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
PARTITION BY RANGE(update_time) (
    PARTITION p20240115 VALUES [('2024-01-15'), ('2024-01-16')),
    PARTITION p20240116 VALUES [('2024-01-16'), ('2024-01-17')),
    PARTITION p20240117 VALUES [('2024-01-17'), ('2024-01-18')),
    PARTITION p20240118 VALUES [('2024-01-18'), ('2024-01-19')),
    PARTITION p20240119 VALUES [('2024-01-19'), ('2024-01-20')),
    PARTITION p20240120 VALUES [('2024-01-20'), ('2024-01-21'))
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

-- =====================================================
-- 4. 告警统计分析表 (Aggregate 模型)
-- =====================================================
CREATE TABLE IF NOT EXISTS ads_alert_statistics (
    alert_date DATE NOT NULL COMMENT '告警日期',
    alert_type VARCHAR(50) NOT NULL COMMENT '告警类型',
    alert_level VARCHAR(20) NOT NULL COMMENT '告警级别',
    equipment_type VARCHAR(50) NOT NULL COMMENT '设备类型',
    total_count INT SUM DEFAULT '0' COMMENT '告警总数',
    resolved_count INT SUM DEFAULT '0' COMMENT '已解决数量',
    pending_count INT SUM DEFAULT '0' COMMENT '待处理数量',
    avg_response_time DECIMAL(8,2) SUM COMMENT '平均响应时间(分钟)',
    avg_resolution_time DECIMAL(8,2) SUM COMMENT '平均解决时间(分钟)',
    critical_count INT SUM DEFAULT '0' COMMENT '严重告警数量',
    warning_count INT SUM DEFAULT '0' COMMENT '警告告警数量',
    info_count INT SUM DEFAULT '0' COMMENT '信息告警数量',
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间'
)
AGGREGATE KEY(alert_date, alert_type, alert_level, equipment_type)
PARTITION BY RANGE(alert_date) (
    PARTITION p20240101 VALUES [('2024-01-01'), ('2024-02-01')),
    PARTITION p20240201 VALUES [('2024-02-01'), ('2024-03-01')),
    PARTITION p20240301 VALUES [('2024-03-01'), ('2024-04-01')),
    PARTITION p20240401 VALUES [('2024-04-01'), ('2024-05-01')),
    PARTITION p20240501 VALUES [('2024-05-01'), ('2024-06-01')),
    PARTITION p20240601 VALUES [('2024-06-01'), ('2024-07-01'))
)
DISTRIBUTED BY HASH(alert_type) BUCKETS 8
PROPERTIES (
    "replication_allocation" = "tag.location.default: 1",
    "storage_format" = "V2",
    "compression" = "LZ4",
    "dynamic_partition.enable" = "true",
    "dynamic_partition.time_unit" = "MONTH",
    "dynamic_partition.start" = "-6",
    "dynamic_partition.end" = "3",
    "dynamic_partition.prefix" = "p",
    "dynamic_partition.buckets" = "8"
);

-- =====================================================
-- 5. 电力质量分析表 (Aggregate 模型)
-- =====================================================
CREATE TABLE IF NOT EXISTS ads_power_quality (
    analysis_date DATE NOT NULL COMMENT '分析日期',
    customer_id VARCHAR(50) NOT NULL COMMENT '客户编号',
    equipment_id VARCHAR(50) NOT NULL COMMENT '设备编号',
    voltage_qualification_rate DECIMAL(5,2) SUM COMMENT '电压合格率',
    frequency_qualification_rate DECIMAL(5,2) SUM COMMENT '频率合格率',
    power_factor_avg DECIMAL(4,3) SUM COMMENT '平均功率因数',
    voltage_deviation_avg DECIMAL(5,2) SUM COMMENT '平均电压偏差',
    frequency_deviation_avg DECIMAL(5,2) SUM COMMENT '平均频率偏差',
    harmonic_distortion_avg DECIMAL(5,2) SUM COMMENT '平均谐波畸变率',
    voltage_unbalance_avg DECIMAL(5,2) SUM COMMENT '平均电压不平衡度',
    power_interruption_count INT SUM DEFAULT '0' COMMENT '停电次数',
    power_interruption_duration DECIMAL(8,2) SUM COMMENT '停电时长(分钟)',
    quality_score DECIMAL(5,2) REPLACE COMMENT '电能质量评分',
    quality_level VARCHAR(20) REPLACE COMMENT '质量等级',
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间'
)
AGGREGATE KEY(analysis_date, customer_id, equipment_id)
PARTITION BY RANGE(analysis_date) (
    PARTITION p20240101 VALUES [('2024-01-01'), ('2024-02-01')),
    PARTITION p20240201 VALUES [('2024-02-01'), ('2024-03-01')),
    PARTITION p20240301 VALUES [('2024-03-01'), ('2024-04-01')),
    PARTITION p20240401 VALUES [('2024-04-01'), ('2024-05-01')),
    PARTITION p20240501 VALUES [('2024-05-01'), ('2024-06-01')),
    PARTITION p20240601 VALUES [('2024-06-01'), ('2024-07-01'))
)
DISTRIBUTED BY HASH(customer_id) BUCKETS 12
PROPERTIES (
    "replication_allocation" = "tag.location.default: 1",
    "storage_format" = "V2",
    "compression" = "LZ4",
    "dynamic_partition.enable" = "true",
    "dynamic_partition.time_unit" = "MONTH",
    "dynamic_partition.start" = "-6",
    "dynamic_partition.end" = "3",
    "dynamic_partition.prefix" = "p",
    "dynamic_partition.buckets" = "12"
);

-- =====================================================
-- 6. 风险评估汇总表 (Unique 模型)
-- =====================================================
CREATE TABLE IF NOT EXISTS ads_risk_assessment (
    assessment_id BIGINT NOT NULL COMMENT '评估ID',
    assessment_date DATE NOT NULL COMMENT '评估日期',
    risk_category VARCHAR(50) NOT NULL COMMENT '风险类别',
    risk_level VARCHAR(20) NOT NULL COMMENT '风险等级',
    affected_equipment_count INT COMMENT '影响设备数量',
    affected_customer_count INT COMMENT '影响客户数量',
    potential_loss DECIMAL(12,2) COMMENT '潜在损失(万元)',
    mitigation_measures TEXT COMMENT '缓解措施',
    responsible_department VARCHAR(100) COMMENT '责任部门',
    target_completion_date DATE COMMENT '目标完成日期',
    current_status VARCHAR(50) COMMENT '当前状态',
    risk_score DECIMAL(5,2) COMMENT '风险评分',
    priority_level VARCHAR(20) COMMENT '优先级',
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    updated_at DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间'
)
UNIQUE KEY(assessment_id)
PARTITION BY RANGE(assessment_date) (
    PARTITION p20240101 VALUES [('2024-01-01'), ('2024-02-01')),
    PARTITION p20240201 VALUES [('2024-02-01'), ('2024-03-01')),
    PARTITION p20240301 VALUES [('2024-03-01'), ('2024-04-01')),
    PARTITION p20240401 VALUES [('2024-04-01'), ('2024-05-01')),
    PARTITION p20240501 VALUES [('2024-05-01'), ('2024-06-01')),
    PARTITION p20240601 VALUES [('2024-06-01'), ('2024-07-01'))
)
DISTRIBUTED BY HASH(risk_category) BUCKETS 8
PROPERTIES (
    "replication_allocation" = "tag.location.default: 1",
    "storage_format" = "V2",
    "compression" = "LZ4",
    "dynamic_partition.enable" = "true",
    "dynamic_partition.time_unit" = "MONTH",
    "dynamic_partition.start" = "-6",
    "dynamic_partition.end" = "3",
    "dynamic_partition.prefix" = "p",
    "dynamic_partition.buckets" = "8"
);

-- =====================================================
-- 7. 能效分析表 (Aggregate 模型)
-- =====================================================
CREATE TABLE IF NOT EXISTS ads_energy_efficiency (
    analysis_date DATE NOT NULL COMMENT '分析日期',
    customer_id VARCHAR(50) NOT NULL COMMENT '客户编号',
    customer_type VARCHAR(50) NOT NULL COMMENT '客户类型',
    total_energy_consumption DECIMAL(12,4) SUM COMMENT '总能耗(kWh)',
    effective_energy_consumption DECIMAL(12,4) SUM COMMENT '有效能耗(kWh)',
    energy_loss DECIMAL(12,4) SUM COMMENT '能耗损失(kWh)',
    efficiency_ratio DECIMAL(5,2) SUM COMMENT '能效比',
    carbon_emission DECIMAL(10,4) SUM COMMENT '碳排放量(吨)',
    cost_per_kwh DECIMAL(6,4) SUM COMMENT '单位电价(元/kWh)',
    total_cost DECIMAL(12,2) SUM COMMENT '总电费(元)',
    potential_savings DECIMAL(12,2) SUM COMMENT '潜在节约(元)',
    efficiency_grade VARCHAR(20) REPLACE COMMENT '能效等级',
    improvement_suggestions TEXT REPLACE COMMENT '改进建议',
    benchmark_comparison DECIMAL(5,2) REPLACE COMMENT '基准对比',
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间'
)
AGGREGATE KEY(analysis_date, customer_id, customer_type)
PARTITION BY RANGE(analysis_date) (
    PARTITION p20240101 VALUES [('2024-01-01'), ('2024-02-01')),
    PARTITION p20240201 VALUES [('2024-02-01'), ('2024-03-01')),
    PARTITION p20240301 VALUES [('2024-03-01'), ('2024-04-01')),
    PARTITION p20240401 VALUES [('2024-04-01'), ('2024-05-01')),
    PARTITION p20240501 VALUES [('2024-05-01'), ('2024-06-01')),
    PARTITION p20240601 VALUES [('2024-06-01'), ('2024-07-01'))
)
DISTRIBUTED BY HASH(customer_id) BUCKETS 10
PROPERTIES (
    "replication_allocation" = "tag.location.default: 1",
    "storage_format" = "V2",
    "compression" = "LZ4",
    "dynamic_partition.enable" = "true",
    "dynamic_partition.time_unit" = "MONTH",
    "dynamic_partition.start" = "-6",
    "dynamic_partition.end" = "3",
    "dynamic_partition.prefix" = "p",
    "dynamic_partition.buckets" = "10"
);

SELECT 'Doris ADS 层分析表创建完成！' as result;