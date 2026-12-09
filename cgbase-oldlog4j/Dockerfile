# =============================================================================
#  CHAINGUARD BASE + VULNERABLE LIBRARY  (variant 3) -- the teaching variant
#  - Chainguard JRE base image (minimal, nonroot, ~0 OS CVEs).
#  - BUT the application still bundles the vulnerable Log4j 2.14.1.
#
#  The point: swapping to a hardened BASE IMAGE does not fix a vulnerable
#  DEPENDENCY. Expect, when you run the demo against this variant:
#    * a CVE scan STILL flags CVE-2021-44228 (Log4Shell) -- the vulnerable
#      log4j-core 2.14.1 jar is right there in the application layer;
#    * the JNDI/LDAP callout STILL fires (watch the attacker LDAP log) -- i.e.
#      outbound SSRF / data egress from a single form field;
#    * but NO interactive shell / no /tmp/pwned, because a modern JVM defaults
#      com.sun.jndi.ldap.object.trustURLCodebase=false and refuses to load the
#      attacker's remote class. (VERIFY THIS on your CG JRE version before you
#      present it -- do not deliberately re-enable the trust flags here.)
#
#  This is the bridge from Chainguard Containers to Chainguard Libraries +
#  dependency policy: secure the components, not just the OS.
#    docker build -f cgbase-oldlog4j/Dockerfile -t login-demo:cgbase-oldlog4j .
# =============================================================================

# ---- build stage: compile the fat JAR with the VULNERABLE Log4j 2.14.1 -----
FROM maven:3-eclipse-temurin-8 AS build
WORKDIR /src
COPY app/pom.xml .
COPY app/src ./src
RUN mvn -q -DskipTests -Dlog4j.version=2.14.1 clean package

# ---- runtime stage: Chainguard hardened JRE --------------------------------
# cgr.dev/chainguard/jre runs as nonroot and its ENTRYPOINT is already "java",
# so we only supply arguments. Trust flags are deliberately NOT set.
FROM cgr.dev/chainguard/jre:latest
WORKDIR /app
COPY --from=build /src/target/login-demo.jar /app/app.jar
ENV PORT=8080
EXPOSE 8080
CMD ["-Dapp.log4j=2.14.1", "-jar", "/app/app.jar"]
