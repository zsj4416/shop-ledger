package com.shopledger.web;

import com.shopledger.util.Db;

import javax.servlet.annotation.WebServlet;
import javax.servlet.http.HttpServlet;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.sql.Connection;
import java.sql.DatabaseMetaData;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;

/**
 * 健康检查：部署完成后不打开浏览器也能确认应用和数据库是否就绪。
 * 正常返回 200，数据库连不上返回 503，便于 curl、监控和部署脚本判断。
 */
@WebServlet(name = "healthServlet", urlPatterns = "/health")
public class HealthServlet extends HttpServlet {

    private static final DateTimeFormatter FMT = DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm:ss");

    @Override
    protected void doGet(HttpServletRequest request, HttpServletResponse response) throws IOException {
        response.setContentType("application/json;charset=UTF-8");
        response.setHeader("Cache-Control", "no-store");

        boolean dbUp = false;
        String dbVersion = "";
        try (Connection connection = Db.getConnection()) {
            DatabaseMetaData meta = connection.getMetaData();
            dbVersion = meta.getDatabaseProductName();
            dbUp = connection.isValid(2);
        } catch (Exception e) {
            dbVersion = e.getClass().getSimpleName() + ": " + e.getMessage();
        }

        response.setStatus(dbUp ? HttpServletResponse.SC_OK : HttpServletResponse.SC_SERVICE_UNAVAILABLE);
        String body = "{\"status\":\"" + (dbUp ? "UP" : "DOWN") + "\""
                + ",\"db\":\"" + escape(dbVersion) + "\""
                + ",\"context\":\"" + escape(request.getContextPath()) + "\""
                + ",\"time\":\"" + LocalDateTime.now().format(FMT) + "\"}";
        response.getWriter().write(body);
    }

    private static String escape(String s) {
        if (s == null) {
            return "";
        }
        return s.replace("\\", "\\\\").replace("\"", "\\\"");
    }
}