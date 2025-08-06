-- ETL 数据流处理脚本
-- 国网电力监控系统 - Fluss 架构改进版
-- 从 PostgreSQL CDC 源表到 Doris Sink 表的数据流处理

-- 确保使用 Hive Catalog
USE CATALOG hive_catalog;
USE sgcc_dw;

-- 设置 Flink SQL 配置
SET 'execution.checkpointing.interval' = '30s';
SET 'execution.checkpointing.mode' = 'EXACTLY_ONCE';
SET 'state.backend' = 'rocksdb';
SET 'state.checkpoints.dir' = 'file:///opt/flink/checkpoints';
SET 'execution.runtime-mode' = 'streaming';
SET 'pipeline.name' = 'SGCC-PowerGrid-ETL-Pipeline';
SET 'parallelism.default' = '2';
SET 'table.exec.source.idle-timeout' = '30s';

-- ==========================================
-- 1. 实时监控大屏指标数据流
-- ==========================================
-- 从多个源表聚合计算实时监控指标
INSERT INTO ads_realtime_dashboard_sink
SELECT 
    ROW_NUMBER() OVER (ORDER BY CURRENT_TIMESTAMP) as metric_id,
    metric_name,
    metric_value,
    metric_unit,
    metric_desc,
    metric_category,
    CURRENT_TIMESTAMP as update_time,
    CURRENT_TIMESTAMP as created_at
FROM (
    -- 设备在线率指标
    SELECT 
        '设备在线率' as metric_name,
        CAST(COUNT(CASE WHEN status = 'online' THEN 1 END) * 100.0 / COUNT(*) AS DECIMAL(15,4)) as metric_value,
        '%' as metric_unit,
        '当前在线设备占总设备数的百分比' as metric_desc,
        '设备状态' as metric_category
    FROM equipment_status_cdc
    WHERE status IS NOT NULL
    
    UNION ALL
    
    -- 总用电量指标
    SELECT 
        '实时总用电量' as metric_name,
        CAST(SUM(consumption_kwh) AS DECIMAL(15,4)) as metric_value,
        'kWh' as metric_unit,
        '当前时段总用电量' as metric_desc,
        '用电统计' as metric_category
    FROM power_consumption_cdc
    WHERE DATE(record_time) = CURRENT_DATE
    
    UNION ALL
    
    -- 告警数量指标
    SELECT 
        '今日告警数量' as metric_name,
        CAST(COUNT(*) AS DECIMAL(15,4)) as metric_value,
        '次' as metric_unit,
        '今日产生的告警总数' as metric_desc,
        '告警统计' as metric_category
    FROM alert_records_cdc
    WHERE DATE(alert_time) = CURRENT_DATE
    
    UNION ALL
    
    -- 客户总数指标
    SELECT 
        '客户总数' as metric_name,
        CAST(COUNT(DISTINCT customer_id) AS DECIMAL(15,4)) as metric_value,
        '户' as metric_unit,
        '系统中的客户总数' as metric_desc,
        '客户统计' as metric_category
    FROM customer_info_cdc
    WHERE status = 'active'
);

-- ==========================================
-- 2. 设备健康度分析数据流
-- ==========================================
-- 基于设备状态和历史数据计算设备健康度
INSERT INTO ads_equipment_health_sink
SELECT 
    e.equipment_id,
    e.equipment_name,
    e.equipment_type,
    e.location,
    -- 健康度评分计算（基于温度、负载率、效率等因素）
    CASE 
        WHEN s.temperature <= 60 AND s.load_rate <= 80 AND s.efficiency >= 90 THEN 95.0
        WHEN s.temperature <= 70 AND s.load_rate <= 85 AND s.efficiency >= 85 THEN 85.0
        WHEN s.temperature <= 80 AND s.load_rate <= 90 AND s.efficiency >= 80 THEN 75.0
        WHEN s.temperature <= 90 AND s.load_rate <= 95 AND s.efficiency >= 70 THEN 65.0
        ELSE 50.0
    END as health_score,
    -- 风险等级评估
    CASE 
        WHEN s.temperature > 90 OR s.load_rate > 95 OR s.efficiency < 70 THEN '高风险'
        WHEN s.temperature > 80 OR s.load_rate > 90 OR s.efficiency < 80 THEN '中风险'
        WHEN s.temperature > 70 OR s.load_rate > 85 OR s.efficiency < 85 THEN '低风险'
        ELSE '正常'
    END as risk_level,
    s.temperature as temperature_avg,
    s.load_rate as load_rate_avg,
    s.efficiency as efficiency_avg,
    -- 故障次数（基于告警记录）
    COALESCE(a.fault_count, 0) as fault_count,
    -- 距离上次维护天数
    DATEDIFF(CURRENT_DATE, e.last_maintenance_date) as maintenance_days,
    -- 故障预测评分
    CASE 
        WHEN DATEDIFF(CURRENT_DATE, e.last_maintenance_date) > 365 THEN 80.0
        WHEN DATEDIFF(CURRENT_DATE, e.last_maintenance_date) > 180 THEN 60.0
        WHEN DATEDIFF(CURRENT_DATE, e.last_maintenance_date) > 90 THEN 40.0
        ELSE 20.0
    END as prediction_score,
    -- 维护建议
    CASE 
        WHEN s.temperature > 90 THEN '紧急检查散热系统'
        WHEN s.load_rate > 95 THEN '检查负载分配'
        WHEN s.efficiency < 70 THEN '设备性能检测'
        WHEN DATEDIFF(CURRENT_DATE, e.last_maintenance_date) > 365 THEN '安排年度维护'
        ELSE '正常运行'
    END as recommendation,
    CURRENT_TIMESTAMP as analysis_time,
    CURRENT_TIMESTAMP as created_at
FROM equipment_info_cdc e
LEFT JOIN equipment_status_cdc s ON e.equipment_id = s.equipment_id
LEFT JOIN (
    SELECT 
        equipment_id,
        COUNT(*) as fault_count
    FROM alert_records_cdc
    WHERE alert_level IN ('critical', 'high')
    AND DATE(alert_time) >= DATE_SUB(CURRENT_DATE, INTERVAL 30 DAY)
    GROUP BY equipment_id
) a ON e.equipment_id = a.equipment_id
WHERE e.status = 'active' AND s.status IS NOT NULL;

-- ==========================================
-- 3. 客户用电行为分析数据流
-- ==========================================
-- 分析客户用电模式和行为特征
INSERT INTO ads_customer_behavior_sink
SELECT 
    ROW_NUMBER() OVER (ORDER BY c.customer_id) as behavior_id,
    c.customer_id,
    c.customer_name,
    c.customer_type,
    '月度分析' as analysis_period,
    -- 总用电量
    COALESCE(SUM(p.consumption_kwh), 0) as total_consumption,
    -- 平均功率
    COALESCE(AVG(p.active_power), 0) as avg_power,
    -- 峰值功率
    COALESCE(MAX(p.active_power), 0) as peak_power,
    -- 平均功率因数
    COALESCE(AVG(p.power_factor), 0) as power_factor_avg,
    -- 负荷模式分析
    CASE 
        WHEN AVG(p.active_power) > 0.8 * MAX(p.active_power) THEN '平稳型'
        WHEN MAX(p.active_power) > 2 * AVG(p.active_power) THEN '峰谷型'
        ELSE '波动型'
    END as load_pattern,
    -- 异常次数（基于功率异常）
    COUNT(CASE WHEN p.active_power > 1.5 * AVG(p.active_power) OVER (PARTITION BY c.customer_id) THEN 1 END) as anomaly_count,
    -- 预估电费（简化计算）
    COALESCE(SUM(p.consumption_kwh) * 0.6, 0) as cost_estimation,
    -- 用电效率等级
    CASE 
        WHEN AVG(p.power_factor) >= 0.95 THEN 'A级'
        WHEN AVG(p.power_factor) >= 0.90 THEN 'B级'
        WHEN AVG(p.power_factor) >= 0.85 THEN 'C级'
        ELSE 'D级'
    END as efficiency_rating,
    -- 碳排放量（基于用电量）
    COALESCE(SUM(p.consumption_kwh) * 0.5703, 0) as carbon_emission,
    CURRENT_TIMESTAMP as analysis_time,
    CURRENT_TIMESTAMP as created_at
FROM customer_info_cdc c
LEFT JOIN power_consumption_cdc p ON c.customer_id = p.customer_id
WHERE c.status = 'active'
AND p.record_time >= DATE_SUB(CURRENT_DATE, INTERVAL 30 DAY)
GROUP BY c.customer_id, c.customer_name, c.customer_type;

-- ==========================================
-- 4. 告警统计分析数据流
-- ==========================================
-- 按日期、类型、级别等维度统计告警信息
INSERT INTO ads_alert_statistics_sink
SELECT 
    DATE(a.alert_time) as alert_date,
    a.alert_type,
    a.alert_level,
    e.equipment_type,
    e.location,
    COUNT(*) as alert_count,
    COUNT(CASE WHEN a.status = 'resolved' THEN 1 END) as resolved_count,
    AVG(TIMESTAMPDIFF(MINUTE, a.alert_time, a.response_time)) as avg_response_time,
    AVG(TIMESTAMPDIFF(MINUTE, a.alert_time, a.resolved_time)) as avg_resolution_time,
    COUNT(CASE WHEN a.alert_level = 'critical' THEN 1 END) as critical_count,
    CURRENT_TIMESTAMP as created_at
FROM alert_records_cdc a
LEFT JOIN equipment_info_cdc e ON a.equipment_id = e.equipment_id
WHERE DATE(a.alert_time) >= DATE_SUB(CURRENT_DATE, INTERVAL 7 DAY)
GROUP BY 
    DATE(a.alert_time),
    a.alert_type,
    a.alert_level,
    e.equipment_type,
    e.location;

-- ==========================================
-- 5. 电力质量分析数据流
-- ==========================================
-- 分析电压、频率、谐波等电力质量指标
INSERT INTO ads_power_quality_sink
SELECT 
    DATE(p.record_time) as analysis_date,
    p.equipment_id,
    p.customer_id,
    e.voltage_level,
    e.location,
    -- 电压偏差
    AVG(ABS(p.voltage - e.rated_voltage) / e.rated_voltage * 100) as voltage_deviation_avg,
    -- 频率偏差
    AVG(ABS(p.frequency - 50.0) / 50.0 * 100) as frequency_deviation_avg,
    -- 谐波畸变率
    AVG(p.harmonic_distortion) as harmonic_distortion_avg,
    -- 功率因数
    AVG(p.power_factor) as power_factor_avg,
    -- 电压不平衡度（简化计算）
    AVG(ABS(p.voltage_a - p.voltage_b) / p.voltage_a * 100) as voltage_unbalance_avg,
    -- 电能质量评分
    CASE 
        WHEN AVG(p.power_factor) >= 0.95 AND AVG(p.harmonic_distortion) <= 5 THEN 95.0
        WHEN AVG(p.power_factor) >= 0.90 AND AVG(p.harmonic_distortion) <= 8 THEN 85.0
        WHEN AVG(p.power_factor) >= 0.85 AND AVG(p.harmonic_distortion) <= 12 THEN 75.0
        ELSE 60.0
    END as quality_score,
    -- 电能质量等级
    CASE 
        WHEN AVG(p.power_factor) >= 0.95 AND AVG(p.harmonic_distortion) <= 5 THEN '优秀'
        WHEN AVG(p.power_factor) >= 0.90 AND AVG(p.harmonic_distortion) <= 8 THEN '良好'
        WHEN AVG(p.power_factor) >= 0.85 AND AVG(p.harmonic_distortion) <= 12 THEN '合格'
        ELSE '不合格'
    END as quality_grade,
    COUNT(*) as sample_count,
    CURRENT_TIMESTAMP as created_at
FROM power_consumption_cdc p
LEFT JOIN equipment_info_cdc e ON p.equipment_id = e.equipment_id
WHERE DATE(p.record_time) >= DATE_SUB(CURRENT_DATE, INTERVAL 1 DAY)
GROUP BY 
    DATE(p.record_time),
    p.equipment_id,
    p.customer_id,
    e.voltage_level,
    e.location;

-- ==========================================
-- 6. 风险评估汇总数据流
-- ==========================================
-- 基于设备状态、告警历史等进行风险评估
INSERT INTO ads_risk_assessment_sink
SELECT 
    ROW_NUMBER() OVER (ORDER BY e.equipment_id) as risk_id,
    CURRENT_DATE as assessment_date,
    '设备风险' as risk_category,
    e.equipment_id,
    e.customer_id,
    e.location,
    -- 风险评分计算
    CASE 
        WHEN s.temperature > 90 OR s.load_rate > 95 OR alert_count > 10 THEN 90.0
        WHEN s.temperature > 80 OR s.load_rate > 90 OR alert_count > 5 THEN 70.0
        WHEN s.temperature > 70 OR s.load_rate > 85 OR alert_count > 2 THEN 50.0
        ELSE 30.0
    END as risk_score,
    -- 风险等级
    CASE 
        WHEN s.temperature > 90 OR s.load_rate > 95 OR alert_count > 10 THEN '高风险'
        WHEN s.temperature > 80 OR s.load_rate > 90 OR alert_count > 5 THEN '中风险'
        WHEN s.temperature > 70 OR s.load_rate > 85 OR alert_count > 2 THEN '低风险'
        ELSE '正常'
    END as risk_level,
    -- 风险描述
    CONCAT(
        CASE WHEN s.temperature > 90 THEN '设备温度过高; ' ELSE '' END,
        CASE WHEN s.load_rate > 95 THEN '设备负载过重; ' ELSE '' END,
        CASE WHEN alert_count > 10 THEN '告警频繁; ' ELSE '' END,
        CASE WHEN DATEDIFF(CURRENT_DATE, e.last_maintenance_date) > 365 THEN '维护超期; ' ELSE '' END
    ) as risk_description,
    -- 缓解措施
    CASE 
        WHEN s.temperature > 90 THEN '立即检查散热系统，降低运行负荷'
        WHEN s.load_rate > 95 THEN '调整负载分配，增加备用设备'
        WHEN alert_count > 10 THEN '全面设备检查，排除故障隐患'
        ELSE '继续监控，定期维护'
    END as mitigation_measures,
    -- 发生概率
    CASE 
        WHEN alert_count > 10 THEN 0.8
        WHEN alert_count > 5 THEN 0.6
        WHEN alert_count > 2 THEN 0.4
        ELSE 0.2
    END as probability,
    -- 影响评分
    CASE 
        WHEN e.equipment_type IN ('变压器', '发电机') THEN 90.0
        WHEN e.equipment_type IN ('开关', '保护装置') THEN 70.0
        ELSE 50.0
    END as impact_score,
    -- 剩余风险
    30.0 as residual_risk,
    'System' as assessment_by,
    DATE_ADD(CURRENT_DATE, INTERVAL 30 DAY) as next_assessment_date,
    CURRENT_TIMESTAMP as created_at
FROM equipment_info_cdc e
LEFT JOIN equipment_status_cdc s ON e.equipment_id = s.equipment_id
LEFT JOIN (
    SELECT 
        equipment_id,
        COUNT(*) as alert_count
    FROM alert_records_cdc
    WHERE DATE(alert_time) >= DATE_SUB(CURRENT_DATE, INTERVAL 30 DAY)
    GROUP BY equipment_id
) a ON e.equipment_id = a.equipment_id
WHERE e.status = 'active';

-- ==========================================
-- 7. 能效分析数据流
-- ==========================================
-- 分析客户能效水平和改进潜力
INSERT INTO ads_energy_efficiency_sink
SELECT 
    CURRENT_DATE as analysis_date,
    c.customer_id,
    c.customer_type,
    c.industry_type,
    c.location,
    -- 总用电量
    COALESCE(SUM(p.consumption_kwh), 0) as total_consumption,
    -- 最大需量
    COALESCE(MAX(p.active_power), 0) as peak_demand,
    -- 负荷率
    CASE 
        WHEN MAX(p.active_power) > 0 THEN AVG(p.active_power) / MAX(p.active_power)
        ELSE 0
    END as load_factor,
    -- 平均功率因数
    COALESCE(AVG(p.power_factor), 0) as power_factor_avg,
    -- 能耗强度（单位面积用电量）
    CASE 
        WHEN c.floor_area > 0 THEN SUM(p.consumption_kwh) / c.floor_area
        ELSE 0
    END as energy_intensity,
    -- 能效评分
    CASE 
        WHEN AVG(p.power_factor) >= 0.95 AND (AVG(p.active_power) / MAX(p.active_power)) >= 0.7 THEN 95.0
        WHEN AVG(p.power_factor) >= 0.90 AND (AVG(p.active_power) / MAX(p.active_power)) >= 0.6 THEN 85.0
        WHEN AVG(p.power_factor) >= 0.85 AND (AVG(p.active_power) / MAX(p.active_power)) >= 0.5 THEN 75.0
        ELSE 60.0
    END as efficiency_score,
    -- 能效等级
    CASE 
        WHEN AVG(p.power_factor) >= 0.95 AND (AVG(p.active_power) / MAX(p.active_power)) >= 0.7 THEN 'A级'
        WHEN AVG(p.power_factor) >= 0.90 AND (AVG(p.active_power) / MAX(p.active_power)) >= 0.6 THEN 'B级'
        WHEN AVG(p.power_factor) >= 0.85 AND (AVG(p.active_power) / MAX(p.active_power)) >= 0.5 THEN 'C级'
        ELSE 'D级'
    END as efficiency_grade,
    -- 碳排放量
    COALESCE(SUM(p.consumption_kwh) * 0.5703, 0) as carbon_emission,
    -- 单位电价
    0.6 as cost_per_kwh,
    -- 总电费
    COALESCE(SUM(p.consumption_kwh) * 0.6, 0) as total_cost,
    -- 基准对比（与同行业平均水平比较）
    85.0 as benchmark_comparison,
    -- 改进潜力
    CASE 
        WHEN AVG(p.power_factor) < 0.85 THEN 20.0
        WHEN AVG(p.power_factor) < 0.90 THEN 15.0
        WHEN AVG(p.power_factor) < 0.95 THEN 10.0
        ELSE 5.0
    END as improvement_potential,
    CURRENT_TIMESTAMP as created_at
FROM customer_info_cdc c
LEFT JOIN power_consumption_cdc p ON c.customer_id = p.customer_id
WHERE c.status = 'active'
AND p.record_time >= DATE_SUB(CURRENT_DATE, INTERVAL 30 DAY)
GROUP BY 
    c.customer_id,
    c.customer_name,
    c.customer_type,
    c.industry_type,
    c.location,
    c.floor_area;

-- ==========================================
-- 8. 数据流状态监控
-- ==========================================
-- 显示当前数据流处理状态
SHOW JOBS;

-- 显示表统计信息
SELECT 
    'ETL Pipeline Status' as status,
    'Data flow processing completed' as message,
    CURRENT_TIMESTAMP as process_time;