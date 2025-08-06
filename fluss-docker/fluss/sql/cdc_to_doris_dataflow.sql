-- =====================================================
-- CDC 到 Doris 数据流处理脚本
-- 功能：实现从 PostgreSQL CDC 源表到 Doris 目标表的数据转换和写入
-- 版本：v1.0
-- 创建时间：2024-01-15
-- =====================================================

-- 确保使用 Hive Catalog
USE CATALOG hive_catalog;
USE sgcc_dw;

-- =====================================================
-- 1. 设备健康度分析数据流
-- =====================================================

-- 创建设备健康度分析作业
INSERT INTO ads_equipment_health_sink
SELECT 
    e.equipment_id,
    e.equipment_name,
    e.equipment_type,
    e.location,
    COALESCE(s.health_score, 85.0) as health_score,
    CASE 
        WHEN COALESCE(s.health_score, 85.0) >= 90 THEN 'LOW'
        WHEN COALESCE(s.health_score, 85.0) >= 70 THEN 'MEDIUM'
        ELSE 'HIGH'
    END as risk_level,
    COALESCE(s.temperature, 25.0) as temperature_avg,
    COALESCE(s.load_rate, 60.0) as load_rate_avg,
    COALESCE(s.efficiency, 85.0) as efficiency_avg,
    CASE 
        WHEN s.operating_status = 'FAULT' THEN 1
        ELSE 0
    END as fault_count,
    DATEDIFF(CURRENT_DATE, e.install_date) as maintenance_days,
    COALESCE(s.health_score, 85.0) - 10 as prediction_score,
    CASE 
        WHEN COALESCE(s.health_score, 85.0) < 70 THEN '建议立即维护检查'
        WHEN COALESCE(s.health_score, 85.0) < 85 THEN '建议定期维护'
        ELSE '设备状态良好'
    END as recommendation,
    CURRENT_TIMESTAMP as analysis_time,
    CURRENT_TIMESTAMP as created_at
FROM equipment_info_cdc e
LEFT JOIN equipment_status_cdc s ON e.equipment_id = s.equipment_id
WHERE e.status = 'ACTIVE';

-- =====================================================
-- 2. 客户用电行为分析数据流
-- =====================================================

-- 创建客户用电行为分析作业
INSERT INTO ads_customer_behavior_sink
SELECT 
    ROW_NUMBER() OVER (PARTITION BY c.customer_id ORDER BY CURRENT_TIMESTAMP) as behavior_id,
    c.customer_id,
    c.customer_name,
    c.customer_type,
    'DAILY' as analysis_period,
    COALESCE(SUM(p.energy_consumption), 0) as total_consumption,
    COALESCE(AVG(p.active_power), 0) as avg_power,
    COALESCE(MAX(p.active_power), 0) as peak_power,
    COALESCE(AVG(p.power_factor), 0.95) as power_factor_avg,
    CASE 
        WHEN AVG(p.active_power) > 1000 THEN 'HIGH_LOAD'
        WHEN AVG(p.active_power) > 500 THEN 'MEDIUM_LOAD'
        ELSE 'LOW_LOAD'
    END as load_pattern,
    0 as anomaly_count,
    COALESCE(SUM(p.energy_consumption), 0) * 0.6 as cost_estimation,
    CASE 
        WHEN AVG(p.power_factor) >= 0.95 THEN 'A'
        WHEN AVG(p.power_factor) >= 0.90 THEN 'B'
        WHEN AVG(p.power_factor) >= 0.85 THEN 'C'
        ELSE 'D'
    END as efficiency_rating,
    COALESCE(SUM(p.energy_consumption), 0) * 0.785 as carbon_emission,
    CURRENT_TIMESTAMP as analysis_time,
    CURRENT_TIMESTAMP as created_at
FROM customer_info_cdc c
LEFT JOIN power_consumption_cdc p ON c.customer_id = p.customer_id
WHERE c.status = 'ACTIVE'
GROUP BY c.customer_id, c.customer_name, c.customer_type;

-- =====================================================
-- 3. 实时监控大屏指标数据流
-- =====================================================

-- 创建实时监控指标作业
INSERT INTO ads_realtime_dashboard_sink
SELECT 
    ROW_NUMBER() OVER (ORDER BY CURRENT_TIMESTAMP) as metric_id,
    '总设备数量' as metric_name,
    COUNT(*) as metric_value,
    '台' as metric_unit,
    '系统中活跃设备总数' as metric_desc,
    '设备统计' as metric_category,
    CURRENT_TIMESTAMP as update_time,
    CURRENT_TIMESTAMP as created_at
FROM equipment_info_cdc
WHERE status = 'ACTIVE'

UNION ALL

SELECT 
    ROW_NUMBER() OVER (ORDER BY CURRENT_TIMESTAMP) + 1000 as metric_id,
    '总客户数量' as metric_name,
    COUNT(*) as metric_value,
    '户' as metric_unit,
    '系统中活跃客户总数' as metric_desc,
    '客户统计' as metric_category,
    CURRENT_TIMESTAMP as update_time,
    CURRENT_TIMESTAMP as created_at
FROM customer_info_cdc
WHERE status = 'ACTIVE'

UNION ALL

SELECT 
    ROW_NUMBER() OVER (ORDER BY CURRENT_TIMESTAMP) + 2000 as metric_id,
    '实时总功率' as metric_name,
    COALESCE(SUM(active_power), 0) as metric_value,
    'kW' as metric_unit,
    '系统实时总有功功率' as metric_desc,
    '功率统计' as metric_category,
    CURRENT_TIMESTAMP as update_time,
    CURRENT_TIMESTAMP as created_at
FROM power_consumption_cdc
WHERE record_time >= CURRENT_TIMESTAMP - INTERVAL '1' HOUR

UNION ALL

SELECT 
    ROW_NUMBER() OVER (ORDER BY CURRENT_TIMESTAMP) + 3000 as metric_id,
    '告警数量' as metric_name,
    COUNT(*) as metric_value,
    '条' as metric_unit,
    '当日未处理告警数量' as metric_desc,
    '告警统计' as metric_category,
    CURRENT_TIMESTAMP as update_time,
    CURRENT_TIMESTAMP as created_at
FROM alert_records_cdc
WHERE status = 'PENDING' AND DATE(alert_time) = CURRENT_DATE;

-- =====================================================
-- 4. 告警统计分析数据流
-- =====================================================

-- 创建告警统计分析作业
INSERT INTO ads_alert_statistics_sink
SELECT 
    DATE(a.alert_time) as alert_date,
    a.alert_type,
    a.alert_level,
    e.equipment_type,
    COUNT(*) as total_count,
    COUNT(CASE WHEN a.status = 'RESOLVED' THEN 1 END) as resolved_count,
    COUNT(CASE WHEN a.status = 'PENDING' THEN 1 END) as pending_count,
    AVG(CASE 
        WHEN a.acknowledged_at IS NOT NULL 
        THEN TIMESTAMPDIFF(MINUTE, a.alert_time, a.acknowledged_at)
        ELSE 0
    END) as avg_response_time,
    AVG(CASE 
        WHEN a.resolved_at IS NOT NULL 
        THEN TIMESTAMPDIFF(MINUTE, a.alert_time, a.resolved_at)
        ELSE 0
    END) as avg_resolution_time,
    COUNT(CASE WHEN a.alert_level = 'CRITICAL' THEN 1 END) as critical_count,
    COUNT(CASE WHEN a.alert_level = 'WARNING' THEN 1 END) as warning_count,
    COUNT(CASE WHEN a.alert_level = 'INFO' THEN 1 END) as info_count,
    CURRENT_TIMESTAMP as created_at
FROM alert_records_cdc a
LEFT JOIN equipment_info_cdc e ON a.equipment_id = e.equipment_id
GROUP BY DATE(a.alert_time), a.alert_type, a.alert_level, e.equipment_type;

-- =====================================================
-- 5. 电力质量分析数据流
-- =====================================================

-- 创建电力质量分析作业
INSERT INTO ads_power_quality_sink
SELECT 
    DATE(p.record_time) as analysis_date,
    p.customer_id,
    p.equipment_id,
    -- 电压合格率计算 (220V ± 7%)
    AVG(CASE 
        WHEN (p.voltage_a BETWEEN 204.6 AND 235.4) AND 
             (p.voltage_b BETWEEN 204.6 AND 235.4) AND 
             (p.voltage_c BETWEEN 204.6 AND 235.4) 
        THEN 100.0 ELSE 0.0 
    END) as voltage_qualification_rate,
    -- 频率合格率计算 (50Hz ± 0.2Hz)
    AVG(CASE 
        WHEN p.frequency BETWEEN 49.8 AND 50.2 
        THEN 100.0 ELSE 0.0 
    END) as frequency_qualification_rate,
    AVG(p.power_factor) as power_factor_avg,
    AVG(ABS((p.voltage_a + p.voltage_b + p.voltage_c) / 3 - 220)) as voltage_deviation_avg,
    AVG(ABS(p.frequency - 50)) as frequency_deviation_avg,
    -- 模拟谐波畸变率
    AVG(ABS(p.power_factor - 1) * 5) as harmonic_distortion_avg,
    -- 电压不平衡度计算
    AVG(GREATEST(
        ABS(p.voltage_a - (p.voltage_a + p.voltage_b + p.voltage_c) / 3),
        ABS(p.voltage_b - (p.voltage_a + p.voltage_b + p.voltage_c) / 3),
        ABS(p.voltage_c - (p.voltage_a + p.voltage_b + p.voltage_c) / 3)
    ) / ((p.voltage_a + p.voltage_b + p.voltage_c) / 3) * 100) as voltage_unbalance_avg,
    0 as power_interruption_count,
    0 as power_interruption_duration,
    -- 综合质量评分
    (AVG(CASE 
        WHEN (p.voltage_a BETWEEN 204.6 AND 235.4) AND 
             (p.voltage_b BETWEEN 204.6 AND 235.4) AND 
             (p.voltage_c BETWEEN 204.6 AND 235.4) 
        THEN 100.0 ELSE 0.0 
    END) + 
    AVG(CASE 
        WHEN p.frequency BETWEEN 49.8 AND 50.2 
        THEN 100.0 ELSE 0.0 
    END) + 
    AVG(p.power_factor) * 100) / 3 as quality_score,
    CASE 
        WHEN (AVG(CASE 
            WHEN (p.voltage_a BETWEEN 204.6 AND 235.4) AND 
                 (p.voltage_b BETWEEN 204.6 AND 235.4) AND 
                 (p.voltage_c BETWEEN 204.6 AND 235.4) 
            THEN 100.0 ELSE 0.0 
        END) + 
        AVG(CASE 
            WHEN p.frequency BETWEEN 49.8 AND 50.2 
            THEN 100.0 ELSE 0.0 
        END) + 
        AVG(p.power_factor) * 100) / 3 >= 95 THEN 'EXCELLENT'
        WHEN (AVG(CASE 
            WHEN (p.voltage_a BETWEEN 204.6 AND 235.4) AND 
                 (p.voltage_b BETWEEN 204.6 AND 235.4) AND 
                 (p.voltage_c BETWEEN 204.6 AND 235.4) 
            THEN 100.0 ELSE 0.0 
        END) + 
        AVG(CASE 
            WHEN p.frequency BETWEEN 49.8 AND 50.2 
            THEN 100.0 ELSE 0.0 
        END) + 
        AVG(p.power_factor) * 100) / 3 >= 85 THEN 'GOOD'
        WHEN (AVG(CASE 
            WHEN (p.voltage_a BETWEEN 204.6 AND 235.4) AND 
                 (p.voltage_b BETWEEN 204.6 AND 235.4) AND 
                 (p.voltage_c BETWEEN 204.6 AND 235.4) 
            THEN 100.0 ELSE 0.0 
        END) + 
        AVG(CASE 
            WHEN p.frequency BETWEEN 49.8 AND 50.2 
            THEN 100.0 ELSE 0.0 
        END) + 
        AVG(p.power_factor) * 100) / 3 >= 70 THEN 'FAIR'
        ELSE 'POOR'
    END as quality_level,
    CURRENT_TIMESTAMP as created_at
FROM power_consumption_cdc p
GROUP BY DATE(p.record_time), p.customer_id, p.equipment_id;

-- =====================================================
-- 6. 风险评估汇总数据流
-- =====================================================

-- 创建风险评估汇总作业
INSERT INTO ads_risk_assessment_sink
SELECT 
    ROW_NUMBER() OVER (ORDER BY CURRENT_TIMESTAMP) as assessment_id,
    CURRENT_DATE as assessment_date,
    '设备故障风险' as risk_category,
    CASE 
        WHEN COUNT(CASE WHEN s.health_score < 70 THEN 1 END) > 10 THEN 'HIGH'
        WHEN COUNT(CASE WHEN s.health_score < 70 THEN 1 END) > 5 THEN 'MEDIUM'
        ELSE 'LOW'
    END as risk_level,
    COUNT(CASE WHEN s.health_score < 70 THEN 1 END) as affected_equipment_count,
    COUNT(DISTINCT p.customer_id) as affected_customer_count,
    COUNT(CASE WHEN s.health_score < 70 THEN 1 END) * 50.0 as potential_loss,
    '加强设备巡检，及时维护保养' as mitigation_measures,
    '运维部' as responsible_department,
    CURRENT_DATE + INTERVAL '30' DAY as target_completion_date,
    'IN_PROGRESS' as current_status,
    100 - AVG(COALESCE(s.health_score, 85)) as risk_score,
    CASE 
        WHEN COUNT(CASE WHEN s.health_score < 70 THEN 1 END) > 10 THEN 'HIGH'
        WHEN COUNT(CASE WHEN s.health_score < 70 THEN 1 END) > 5 THEN 'MEDIUM'
        ELSE 'LOW'
    END as priority_level,
    CURRENT_TIMESTAMP as created_at,
    CURRENT_TIMESTAMP as updated_at
FROM equipment_status_cdc s
LEFT JOIN power_consumption_cdc p ON s.equipment_id = p.equipment_id
WHERE s.status_time >= CURRENT_DATE;

-- =====================================================
-- 7. 能效分析数据流
-- =====================================================

-- 创建能效分析作业
INSERT INTO ads_energy_efficiency_sink
SELECT 
    DATE(p.record_time) as analysis_date,
    p.customer_id,
    c.customer_type,
    SUM(p.energy_consumption) as total_energy_consumption,
    SUM(p.energy_consumption * p.power_factor) as effective_energy_consumption,
    SUM(p.energy_consumption * (1 - p.power_factor)) as energy_loss,
    AVG(p.power_factor) * 100 as efficiency_ratio,
    SUM(p.energy_consumption) * 0.785 as carbon_emission,
    0.6 as cost_per_kwh,
    SUM(p.energy_consumption) * 0.6 as total_cost,
    SUM(p.energy_consumption * (1 - p.power_factor)) * 0.6 as potential_savings,
    CASE 
        WHEN AVG(p.power_factor) >= 0.95 THEN 'A'
        WHEN AVG(p.power_factor) >= 0.90 THEN 'B'
        WHEN AVG(p.power_factor) >= 0.85 THEN 'C'
        ELSE 'D'
    END as efficiency_grade,
    CASE 
        WHEN AVG(p.power_factor) < 0.85 THEN '建议安装无功补偿装置'
        WHEN AVG(p.power_factor) < 0.90 THEN '建议优化用电设备配置'
        ELSE '用电效率良好，继续保持'
    END as improvement_suggestions,
    (AVG(p.power_factor) - 0.85) * 100 as benchmark_comparison,
    CURRENT_TIMESTAMP as created_at
FROM power_consumption_cdc p
LEFT JOIN customer_info_cdc c ON p.customer_id = c.customer_id
WHERE c.status = 'ACTIVE'
GROUP BY DATE(p.record_time), p.customer_id, c.customer_type;

SELECT 'CDC 到 Doris 数据流处理脚本执行完成！' as result;