#!/bin/bash
# =====================================================
# JAR 包验证脚本
# 功能：验证所有必需的 JAR 包是否正确下载
# 版本：v1.0
# 创建时间：2024-01-15
# =====================================================

set -e

echo "=== JAR 包验证脚本 ==="
echo "验证所有必需的 JAR 包是否正确下载..."

# JAR 包目录
JAR_DIR="./fluss/jars"

if [ ! -d "$JAR_DIR" ]; then
    echo "❌ JAR 包目录不存在: $JAR_DIR"
    echo "请先运行 download_jars.sh 脚本下载 JAR 包"
    exit 1
fi

echo "JAR 包目录: $JAR_DIR"
echo ""

# 定义必需的 JAR 包列表
declare -A REQUIRED_JARS=(
    ["postgresql-42.7.7.jar"]="PostgreSQL JDBC 驱动"
    ["flink-sql-connector-postgres-cdc-3.1.1.jar"]="Flink PostgreSQL CDC 连接器"
    ["flink-doris-connector-1.20-24.0.1.jar"]="Flink Doris 连接器"
    ["flink-sql-connector-hive-3.1.3_2.12-1.20.0.jar"]="Flink Hive 连接器"
    ["hive-exec-3.1.3.jar"]="Hive Exec"
    ["mysql-connector-java-8.0.33.jar"]="MySQL JDBC 驱动"
    ["hadoop-common-3.3.4.jar"]="Hadoop Common"
    ["hadoop-hdfs-client-3.3.4.jar"]="Hadoop HDFS Client"
)

# 验证函数
verify_jar() {
    local jar_name="$1"
    local description="$2"
    local jar_path="$JAR_DIR/$jar_name"
    
    if [ -f "$jar_path" ]; then
        local file_size=$(stat -f%z "$jar_path" 2>/dev/null || stat -c%s "$jar_path" 2>/dev/null || echo "0")
        if [ "$file_size" -gt 1024 ]; then
            echo "✅ $jar_name ($description) - $(numfmt --to=iec $file_size)"
            return 0
        else
            echo "⚠️  $jar_name ($description) - 文件大小异常: ${file_size}B"
            return 1
        fi
    else
        echo "❌ $jar_name ($description) - 文件不存在"
        return 1
    fi
}

# 开始验证
echo "=== 验证必需的 JAR 包 ==="
missing_count=0
total_count=${#REQUIRED_JARS[@]}

for jar_name in "${!REQUIRED_JARS[@]}"; do
    description="${REQUIRED_JARS[$jar_name]}"
    if ! verify_jar "$jar_name" "$description"; then
        ((missing_count++))
    fi
done

echo ""
echo "=== 验证结果汇总 ==="
echo "总计 JAR 包数: $total_count"
echo "缺失 JAR 包数: $missing_count"
echo "完整 JAR 包数: $((total_count - missing_count))"

if [ $missing_count -eq 0 ]; then
    echo "🎉 所有必需的 JAR 包都已正确下载！"
else
    echo "⚠️  有 $missing_count 个 JAR 包缺失或异常"
    echo "请运行 download_jars.sh 脚本重新下载缺失的 JAR 包"
fi

# 显示额外的 JAR 包
echo ""
echo "=== 检查额外的 JAR 包 ==="
for jar_file in "$JAR_DIR"/*.jar; do
    if [ -f "$jar_file" ]; then
        jar_name=$(basename "$jar_file")
        if [[ ! " ${!REQUIRED_JARS[@]} " =~ " ${jar_name} " ]]; then
            file_size=$(stat -f%z "$jar_file" 2>/dev/null || stat -c%s "$jar_file" 2>/dev/null || echo "0")
            echo "ℹ️  额外的 JAR 包: $jar_name - $(numfmt --to=iec $file_size)"
        fi
    fi
done

# 显示目录统计信息
echo ""
echo "=== 目录统计信息 ==="
echo "JAR 包目录: $JAR_DIR"
echo "总文件数: $(find "$JAR_DIR" -name "*.jar" | wc -l)"
echo "目录大小: $(du -sh "$JAR_DIR" | cut -f1)"

# 生成验证报告
REPORT_FILE="$JAR_DIR/verification_report.txt"
echo "# JAR 包验证报告" > "$REPORT_FILE"
echo "# 生成时间: $(date)" >> "$REPORT_FILE"
echo "" >> "$REPORT_FILE"
echo "## 验证结果" >> "$REPORT_FILE"
echo "总计 JAR 包数: $total_count" >> "$REPORT_FILE"
echo "缺失 JAR 包数: $missing_count" >> "$REPORT_FILE"
echo "完整 JAR 包数: $((total_count - missing_count))" >> "$REPORT_FILE"
echo "" >> "$REPORT_FILE"
echo "## 详细信息" >> "$REPORT_FILE"
for jar_name in "${!REQUIRED_JARS[@]}"; do
    description="${REQUIRED_JARS[$jar_name]}"
    jar_path="$JAR_DIR/$jar_name"
    if [ -f "$jar_path" ]; then
        file_size=$(stat -f%z "$jar_path" 2>/dev/null || stat -c%s "$jar_path" 2>/dev/null || echo "0")
        echo "✅ $jar_name ($description) - $(numfmt --to=iec $file_size)" >> "$REPORT_FILE"
    else
        echo "❌ $jar_name ($description) - 文件不存在" >> "$REPORT_FILE"
    fi
done

echo "验证报告已保存到: $REPORT_FILE"

echo ""
if [ $missing_count -eq 0 ]; then
    echo "🎉 JAR 包验证通过！可以继续部署服务。"
    exit 0
else
    echo "❌ JAR 包验证失败！请检查并重新下载缺失的 JAR 包。"
    exit 1
fi