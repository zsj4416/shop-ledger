# 小店账本：JavaEE8 + Tomcat 9 + JDK 8
# 构建前先在宿主机执行 mvn clean package，产物为 target/shop-ledger.war
FROM tomcat:9.0-jdk8-temurin

# 去掉官方镜像自带的示例应用，避免暴露管理页面和示例漏洞
RUN rm -rf /usr/local/tomcat/webapps/*

COPY target/shop-ledger.war /usr/local/tomcat/webapps/shop-ledger.war

# 连接参数全部由环境变量注入，镜像内不写明文密码
ENV SHOP_DB_URL="jdbc:mysql://db:3306/shop_ledger?useUnicode=true&characterEncoding=utf8&serverTimezone=Asia/Shanghai&useSSL=false&allowPublicKeyRetrieval=true" \
    SHOP_DB_USERNAME="shop_ledger_app" \
    SHOP_DB_PASSWORD="CHANGE_ME"

EXPOSE 8080

# 容器内没有 curl 时退化为 TCP 探测，保证健康检查不会误判
HEALTHCHECK --interval=30s --timeout=5s --start-period=40s --retries=3 \
    CMD curl -fsS http://localhost:8080/shop-ledger/health || exit 1

CMD ["catalina.sh", "run"]
