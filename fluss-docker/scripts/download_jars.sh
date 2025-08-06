#!/bin/bash
# =====================================================
# JAR 包下载脚本
# 功能：下载 Flink 连接器和依赖 JAR 包
# 版本：v1.0
# 创建时间：2024-01-15
# =====================================================

set -e

echo "=== Fluss + Doris + Hive 架构 JAR 包下载脚本 ==="
echo "开始下载必需的 JAR 包..."

# 创建 JAR 包目录
JAR_DIR="./fluss/jars"
mkdir -p "$JAR_DIR"

echo "JAR 包将下载到: $JAR_DIR"

# 定义下载函数
download_jar() {
    local url="$1"
    local filename="$2"
    local filepath="$JAR_DIR/$filename"
    
    if [ -f "$filepath" ]; then
        echo "✓ $filename 已存在，跳过下载"
        return 0
    fi
    
    echo "📥 正在下载: $filename"
    if curl -L -o "$filepath" "$url"; then
        echo "✅ $filename 下载成功"
    else
        echo "❌ $filename 下载失败"
        rm -f "$filepath"
        return 1
    fi
}

# PostgreSQL 相关 JAR 包
echo ""
echo "=== 下载 PostgreSQL 相关 JAR 包 ==="

# PostgreSQL JDBC 驱动
download_jar \
    "https://repo1.maven.org/maven2/org/postgresql/postgresql/42.7.7/postgresql-42.7.7.jar" \
    "postgresql-42.7.7.jar"

# Flink PostgreSQL CDC 连接器
download_jar \
    "https://repo1.maven.org/maven2/org/apache/flink/flink-sql-connector-postgres-cdc/3.1.1/flink-sql-connector-postgres-cdc-3.1.1.jar" \
    "flink-sql-connector-postgres-cdc-3.1.1.jar"

# Doris 相关 JAR 包
echo ""
echo "=== 下载 Doris 相关 JAR 包 ==="

# Flink Doris 连接器
download_jar \
    "https://repo1.maven.org/maven2/org/apache/doris/flink-doris-connector-1.20/24.0.1/flink-doris-connector-1.20-24.0.1.jar" \
    "flink-doris-connector-1.20-24.0.1.jar"

# Hive 相关 JAR 包
echo ""
echo "=== 下载 Hive 相关 JAR 包 ==="

# Flink Hive 连接器
download_jar \
    "https://repo1.maven.org/maven2/org/apache/flink/flink-sql-connector-hive-3.1.3_2.12/1.20.0/flink-sql-connector-hive-3.1.3_2.12-1.20.0.jar" \
    "flink-sql-connector-hive-3.1.3_2.12-1.20.0.jar"

# Hive Exec
download_jar \
    "https://repo1.maven.org/maven2/org/apache/hive/hive-exec/3.1.3/hive-exec-3.1.3.jar" \
    "hive-exec-3.1.3.jar"

# MySQL 相关 JAR 包 (用于 Hive Metastore)
echo ""
echo "=== 下载 MySQL 相关 JAR 包 ==="

# MySQL JDBC 驱动
download_jar \
    "https://repo1.maven.org/maven2/mysql/mysql-connector-java/8.0.33/mysql-connector-java-8.0.33.jar" \
    "mysql-connector-java-8.0.33.jar"

# 其他依赖 JAR 包
echo ""
echo "=== 下载其他依赖 JAR 包 ==="

# Hadoop Common (Hive 依赖)
download_jar \
    "https://repo1.maven.org/maven2/org/apache/hadoop/hadoop-common/3.3.4/hadoop-common-3.3.4.jar" \
    "hadoop-common-3.3.4.jar"

# Hadoop HDFS Client (Hive 依赖)
download_jar \
    "https://repo1.maven.org/maven2/org/apache/hadoop/hadoop-hdfs-client/3.3.4/hadoop-hdfs-client-3.3.4.jar" \
    "hadoop-hdfs-client-3.3.4.jar"

# 验证下载结果
echo ""
echo "=== 验证下载结果 ==="
echo "已下载的 JAR 包:"
ls -la "$JAR_DIR"

echo ""
echo "=== JAR 包下载完成 ==="
echo "总计下载的文件数: $(ls -1 "$JAR_DIR" | wc -l)"
echo "JAR 包目录大小: $(du -sh "$JAR_DIR" | cut -f1)"

# 创建 JAR 包清单文件
echo ""
echo "=== 创建 JAR 包清单 ==="
MANIFEST_FILE="$JAR_DIR/jar_manifest.txt"
echo "# Fluss + Doris + Hive 架构 JAR 包清单" > "$MANIFEST_FILE"
echo "# 生成时间: $(date)" >> "$MANIFEST_FILE"
echo "" >> "$MANIFEST_FILE"
echo "## PostgreSQL 相关" >> "$MANIFEST_FILE"
echo "postgresql-42.7.7.jar" >> "$MANIFEST_FILE"
echo "flink-sql-connector-postgres-cdc-3.1.1.jar" >> "$MANIFEST_FILE"
echo "" >> "$MANIFEST_FILE"
echo "## Doris 相关" >> "$MANIFEST_FILE"
echo "flink-doris-connector-1.20-24.0.1.jar" >> "$MANIFEST_FILE"
echo "" >> "$MANIFEST_FILE"
echo "## Hive 相关" >> "$MANIFEST_FILE"
echo "flink-sql-connector-hive-3.1.3_2.12-1.20.0.jar" >> "$MANIFEST_FILE"
echo "hive-exec-3.1.3.jar" >> "$MANIFEST_FILE"
echo "" >> "$MANIFEST_FILE"
echo "## MySQL 相关" >> "$MANIFEST_FILE"
echo "mysql-connector-java-8.0.33.jar" >> "$MANIFEST_FILE"
echo "" >> "$MANIFEST_FILE"
echo "## Hadoop 相关" >> "$MANIFEST_FILE"
echo "hadoop-common-3.3.4.jar" >> "$MANIFEST_FILE"
echo "hadoop-hdfs-client-3.3.4.jar" >> "$MANIFEST_FILE"

echo "JAR 包清单已保存到: $MANIFEST_FILE"

echo ""
echo "🎉 所有 JAR 包下载完成！"
echo "现在可以启动 Docker Compose 服务了。"
echo "运行命令: docker-compose up -d"
echo "========================================="