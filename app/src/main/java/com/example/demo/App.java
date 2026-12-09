package com.example.demo;

import com.sun.net.httpserver.HttpExchange;
import com.sun.net.httpserver.HttpHandler;
import com.sun.net.httpserver.HttpServer;
import org.apache.logging.log4j.LogManager;
import org.apache.logging.log4j.Logger;

import java.io.IOException;
import java.io.OutputStream;
import java.net.InetSocketAddress;
import java.net.URLDecoder;
import java.nio.charset.StandardCharsets;
import java.util.HashMap;
import java.util.Map;
import java.util.stream.Collectors;

/**
 * Minimal Java web app with a login page, used for the Chainguard Log4Shell demo.
 *
 * The SAME source is compiled for both the "vulnerable" and the "hardened" image.
 * The ONLY difference between the two images is the version of Log4j baked in at
 * build time (see the two Dockerfiles). This proves the point of the demo: the
 * application code is identical and correct -- the risk lives in the dependency
 * and the base image, which is exactly what Chainguard addresses.
 *
 * The app logs the submitted username and the User-Agent header. On the vulnerable
 * image (Log4j 2.14.1) those attacker-controlled strings are evaluated for
 * ${jndi:...} lookups, which is CVE-2021-44228 (Log4Shell). On the hardened image
 * (Log4j 2.17.1) message lookups are gone, so the same request is logged harmlessly.
 */
public class App {

    private static final Logger log = LogManager.getLogger(App.class);

    public static void main(String[] args) throws IOException {
        int port = Integer.parseInt(System.getenv().getOrDefault("PORT", "8080"));
        HttpServer server = HttpServer.create(new InetSocketAddress("0.0.0.0", port), 0);
        server.createContext("/", new RootHandler());
        server.createContext("/login", new LoginHandler());
        server.createContext("/health", exchange -> respond(exchange, 200, "text/plain", "ok"));
        server.setExecutor(null);

        log.info("Login demo starting on port {} (log4j classpath marker below)", port);
        System.out.println("=====================================================");
        System.out.println(" Login demo listening on http://0.0.0.0:" + port);
        System.out.println(" Log4j version on classpath: " + log4jVersion());
        System.out.println("=====================================================");
        server.start();
    }

    /** Serves a tiny login page. */
    static class RootHandler implements HttpHandler {
        public void handle(HttpExchange exchange) throws IOException {
            String html = "<!doctype html>"
                    + "<html><head><meta charset='utf-8'><title>ACME Portal - Sign in</title>"
                    + "<style>body{font-family:system-ui,sans-serif;background:#0f172a;color:#e2e8f0;"
                    + "display:flex;min-height:100vh;align-items:center;justify-content:center;margin:0}"
                    + ".card{background:#1e293b;padding:2.5rem;border-radius:12px;width:320px;"
                    + "box-shadow:0 10px 30px rgba(0,0,0,.4)}h1{font-size:1.25rem;margin:0 0 1.25rem}"
                    + "label{display:block;font-size:.8rem;margin:.75rem 0 .25rem;color:#94a3b8}"
                    + "input{width:100%;padding:.6rem;border-radius:6px;border:1px solid #334155;"
                    + "background:#0f172a;color:#e2e8f0;box-sizing:border-box}"
                    + "button{margin-top:1.25rem;width:100%;padding:.6rem;border:0;border-radius:6px;"
                    + "background:#38bdf8;color:#0f172a;font-weight:600;cursor:pointer}"
                    + ".note{margin-top:1rem;font-size:.7rem;color:#64748b}</style></head>"
                    + "<body><form class='card' method='POST' action='/login'>"
                    + "<h1>ACME Portal</h1>"
                    + "<label>Username</label><input name='username' value='' autofocus>"
                    + "<label>Password</label><input name='password' type='password'>"
                    + "<button type='submit'>Sign in</button>"
                    + "<div class='note'>Demo application. Every login attempt is logged.</div>"
                    + "</form></body></html>";
            respond(exchange, 200, "text/html; charset=utf-8", html);
        }
    }

    /** Handles the login POST and logs the (attacker-controlled) inputs. */
    static class LoginHandler implements HttpHandler {
        public void handle(HttpExchange exchange) throws IOException {
            String body = new String(readAll(exchange), StandardCharsets.UTF_8);
            Map<String, String> form = parseForm(body);
            String username = form.getOrDefault("username", "");
            String userAgent = header(exchange, "User-Agent");

            // ---- The vulnerable sink ----------------------------------------
            // These two lines are completely ordinary, correct logging. There is
            // NO application bug here. On Log4j 2.14.1 they are nonetheless the
            // Log4Shell entry point, because Log4j evaluates ${...} lookups inside
            // the final log message by default.
            log.info("Login attempt for user: {}", username);
            log.info("  from client User-Agent: {}", userAgent);
            // -----------------------------------------------------------------

            String safeUser = username.isEmpty() ? "(empty)" : escape(username);
            String html = "<!doctype html><html><head><meta charset='utf-8'>"
                    + "<title>Sign in</title></head>"
                    + "<body style='font-family:system-ui,sans-serif'>"
                    + "<p>Login received for user <b>" + safeUser + "</b>.</p>"
                    + "<p>Invalid credentials. <a href='/'>Try again</a>.</p>"
                    + "</body></html>";
            respond(exchange, 401, "text/html; charset=utf-8", html);
        }
    }

    // ---------- helpers ----------

    private static String log4jVersion() {
        // Preferred: the version baked in at build time by the Dockerfile.
        String fromProp = System.getProperty("app.log4j");
        if (fromProp != null && !fromProp.isEmpty()) return fromProp;
        // Fallback: read Maven's pom.properties for log4j-core from the jar.
        try (java.io.InputStream in = App.class.getResourceAsStream(
                "/META-INF/maven/org.apache.logging.log4j/log4j-core/pom.properties")) {
            if (in != null) {
                java.util.Properties props = new java.util.Properties();
                props.load(in);
                String v = props.getProperty("version");
                if (v != null) return v;
            }
        } catch (Exception ignored) { }
        Package p = org.apache.logging.log4j.core.LoggerContext.class.getPackage();
        String v = p == null ? null : p.getImplementationVersion();
        return v == null ? "unknown" : v;
    }

    private static Map<String, String> parseForm(String body) {
        Map<String, String> map = new HashMap<>();
        if (body == null || body.isEmpty()) return map;
        for (String pair : body.split("&")) {
            int i = pair.indexOf('=');
            if (i < 0) continue;
            try {
                String k = URLDecoder.decode(pair.substring(0, i), "UTF-8");
                String v = URLDecoder.decode(pair.substring(i + 1), "UTF-8");
                map.put(k, v);
            } catch (Exception ignored) { }
        }
        return map;
    }

    private static byte[] readAll(HttpExchange exchange) throws IOException {
        java.io.ByteArrayOutputStream buffer = new java.io.ByteArrayOutputStream();
        java.io.InputStream in = exchange.getRequestBody();
        byte[] chunk = new byte[4096];
        int n;
        while ((n = in.read(chunk)) != -1) {
            buffer.write(chunk, 0, n);
        }
        return buffer.toByteArray();
    }

    private static String header(HttpExchange exchange, String name) {
        return exchange.getRequestHeaders().getFirst(name);
    }

    private static void respond(HttpExchange exchange, int status, String contentType, String body) throws IOException {
        byte[] bytes = body.getBytes(StandardCharsets.UTF_8);
        exchange.getResponseHeaders().set("Content-Type", contentType);
        exchange.sendResponseHeaders(status, bytes.length);
        try (OutputStream os = exchange.getResponseBody()) {
            os.write(bytes);
        }
    }

    private static String escape(String s) {
        return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;");
    }
}
