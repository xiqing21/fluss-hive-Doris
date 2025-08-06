-- =====================================================
-- Doris 索引和物化视图创建脚本
-- 功能：为 ADS 层表创建索引和物化视图，提升查询性能
-- 版本：v1.0
-- 创建时间：2024-01-15
-- =====================================================

USE sgcc_dw;

-- =====================================================
-- 1. 为核心表创建 Bloom Filter 索引
-- =====================================================

-- 设备健康度表索引
ALTER TABLE ads_equipment_health 
SET ("bloom_filter_columns" = "equipment_id,equipment_type,risk_level");

-- 客户行为表索引
ALTER TABLE ads_customer_behavior 
SET ("bloom_filter_columns" = "customer_id,customer_type");

-- 告警统计表索引
ALTER TABLE ads_alert_statistics 
SET ("bloom_filter_columns" = "alert_type,alert_level,equipment_type");

-- 电力质量表索引
ALTER TABLE ads_power_quality 
SET ("bloom_filter_columns" = "customer_id,equipment_id");

-- 风险评估表索引
ALTER TABLE ads_risk_assessment 
SET ("bloom_filter_columns" = "risk_category,risk_level");

-- 能效分析表索引
ALTER TABLE ads_energy_efficiency 
SET ("bloom_filter_columns" = "customer_id,customer_type");

-- =====================================================
-- 2. 为分类字段创建 Bitmap 索引
-- =====================================================

-- 客户行为表 Bitmap 索引
ALTER TABLE ads_customer_behavior 
SET ("bitmap_columns" = "customer_type,analysis_period,efficiency_rating,load_pattern");

-- 告警统计表 Bitmap 索引
ALTER TABLE ads_alert_statistics 
SET ("bitmap_columns" = "alert_type,alert_level,equipment_type");

-- 实时监控表 Bitmap 索引
ALTER TABLE ads_realtime_dashboard 
SET ("bitmap_columns" = "metric_category,metric_name");

-- 电力质量表 Bitmap 索引
ALTER TABLE ads_power_quality 
SET ("bitmap_columns" = "quality_level");

-- 风险评估表 Bitmap 索引
ALTER TABLE ads_risk_assessment 
SET ("bitmap_columns" = "risk_category,risk_level,current_status,priority_level");

-- 能效分析表 Bitmap 索引
ALTER TABLE ads_energy_efficiency 
SET ("bitmap_columns" = "customer_type,efficiency_grade");

-- =====================================================
-- 3. 创建设备类型统计物化视图
-- =====================================================
CREATE MATERIALIZED VIEW mv_equipment_type_stats AS
SELECT 
    equipment_type,
    DATE(analysis_time) as analysis_date,
    COUNT(*) as equipment_count,
    AVG(health_score) as avg_health_score,
    MIN(health_score) as min_health_score,
    MAX(health_score) as max_health_score,
    COUNT(CASE WHEN risk_level = 'HIGH' THEN 1 END) as high_risk_count,
    COUNT(CASE WHEN risk_level = 'MEDIUM' THEN 1 END) as medium_risk_count,
    COUNT(CASE WHEN risk_level = 'LOW' THEN 1 END) as low_risk_count,
    SUM(fault_count) as total_fault_count,
    AVG(temperature_avg) as avg_temperature,
    AVG(load_rate_avg) as avg_load_rate,
    AVG(efficiency_avg) as avg_efficiency
FROM ads_equipment_health
GROUP BY equipment_type, DATE(analysis_time);

-- =====================================================
-- 4. 创建客户类型用电统计物化视图
-- =====================================================
CREATE MATERIALIZED VIEW mv_customer_consumption_stats AS
SELECT 
    customer_type,
    analysis_period,
    DATE(analysis_time) as analysis_date,
    COUNT(*) as customer_count,
    SUM(total_consumption) as total_consumption_sum,
    AVG(total_consumption) as avg_consumption_per_customer,
    AVG(avg_power) as avg_power_mean,
    MAX(peak_power) as max_peak_power,
    AVG(power_factor_avg) as avg_power_factor,
    SUM(anomaly_count) as total_anomaly_count,
    SUM(cost_estimation) as total_cost_estimation,
    AVG(carbon_emission) as avg_carbon_emission,
    COUNT(CASE WHEN efficiency_rating = 'A' THEN 1 END) as grade_a_count,
    COUNT(CASE WHEN efficiency_rating = 'B' THEN 1 END) as grade_b_count,
    COUNT(CASE WHEN efficiency_rating = 'C' THEN 1 END) as grade_c_count
FROM ads_customer_behavior
GROUP BY customer_type, analysis_period, DATE(analysis_time);

-- =====================================================
-- 5. 创建告警趋势统计物化视图
-- =====================================================
CREATE MATERIALIZED VIEW mv_alert_trend_stats AS
SELECT 
    alert_date,
    alert_type,
    alert_level,
    SUM(total_count) as daily_total_count,
    SUM(resolved_count) as daily_resolved_count,
    SUM(pending_count) as daily_pending_count,
    SUM(critical_count) as daily_critical_count,
    SUM(warning_count) as daily_warning_count,
    SUM(info_count) as daily_info_count,
    AVG(avg_response_time) as avg_response_time,
    AVG(avg_resolution_time) as avg_resolution_time,
    ROUND(SUM(resolved_count) * 100.0 / SUM(total_count), 2) as resolution_rate
FROM ads_alert_statistics
GROUP BY alert_date, alert_type, alert_level;

-- =====================================================
-- 6. 创建电力质量月度统计物化视图
-- =====================================================
CREATE MATERIALIZED VIEW mv_power_quality_monthly AS
SELECT 
    DATE_FORMAT(analysis_date, '%Y-%m') as analysis_month,
    customer_id,
    COUNT(*) as analysis_days,
    AVG(voltage_qualification_rate) as avg_voltage_qualification_rate,
    AVG(frequency_qualification_rate) as avg_frequency_qualification_rate,
    AVG(power_factor_avg) as avg_power_factor,
    AVG(voltage_deviation_avg) as avg_voltage_deviation,
    AVG(frequency_deviation_avg) as avg_frequency_deviation,
    AVG(harmonic_distortion_avg) as avg_harmonic_distortion,
    AVG(voltage_unbalance_avg) as avg_voltage_unbalance,
    SUM(power_interruption_count) as total_interruption_count,
    SUM(power_interruption_duration) as total_interruption_duration,
    AVG(quality_score) as avg_quality_score
FROM ads_power_quality
GROUP BY DATE_FORMAT(analysis_date, '%Y-%m'), customer_id;

-- =====================================================
-- 7. 创建能效分析汇总物化视图
-- =====================================================
CREATE MATERIALIZED VIEW mv_energy_efficiency_summary AS
SELECT 
    DATE_FORMAT(analysis_date, '%Y-%m') as analysis_month,
    customer_type,
    COUNT(DISTINCT customer_id) as customer_count,
    SUM(total_energy_consumption) as total_energy_consumption,
    SUM(effective_energy_consumption) as total_effective_energy_consumption,
    SUM(energy_loss) as total_energy_loss,
    AVG(efficiency_ratio) as avg_efficiency_ratio,
    SUM(carbon_emission) as total_carbon_emission,
    AVG(cost_per_kwh) as avg_cost_per_kwh,
    SUM(total_cost) as total_cost,
    SUM(potential_savings) as total_potential_savings,
    COUNT(CASE WHEN efficiency_grade = 'A' THEN 1 END) as grade_a_count,
    COUNT(CASE WHEN efficiency_grade = 'B' THEN 1 END) as grade_b_count,
    COUNT(CASE WHEN efficiency_grade = 'C' THEN 1 END) as grade_c_count,
    COUNT(CASE WHEN efficiency_grade = 'D' THEN 1 END) as grade_d_count
FROM ads_energy_efficiency
GROUP BY DATE_FORMAT(analysis_date, '%Y-%m'), customer_type;

-- =====================================================
-- 8. 创建实时监控指标汇总物化视图
-- =====================================================
CREATE MATERIALIZED VIEW mv_realtime_metrics_summary AS
SELECT 
    metric_category,
    metric_name,
    DATE(update_time) as metric_date,
    COUNT(*) as update_count,
    AVG(metric_value) as avg_value,
    MIN(metric_value) as min_value,
    MAX(metric_value) as max_value,
    STDDEV(metric_value) as stddev_value,
    FIRST_VALUE(metric_value ORDER BY update_time DESC) as latest_value,
    MAX(update_time) as latest_update_time
FROM ads_realtime_dashboard
GROUP BY metric_category, metric_name, DATE(update_time);

-- =====================================================
-- 9. 显示创建结果
-- =====================================================

-- 显示所有表的索引信息
SHOW INDEX FROM ads_equipment_health;
SHOW INDEX FROM ads_customer_behavior;
SHOW INDEX FROM ads_alert_statistics;
SHOW INDEX FROM ads_power_quality;
SHOW INDEX FROM ads_risk_assessment;
SHOW INDEX FROM ads_energy_efficiency;

-- 显示所有物化视图
SHOW MATERIALIZED VIEW FROM sgcc_dw;

SELECT 'Doris 索引和物化视图创建完成！' as result;