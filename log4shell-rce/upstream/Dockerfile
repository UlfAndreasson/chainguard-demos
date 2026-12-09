# =============================================================================
#  UPSTREAM "honest baseline" image  (variant 2)
#  - Current upstream JRE: eclipse-temurin:8-jre (a modern 8uXXX, NOT the 2018
#    openjdk:8u181). Since 8u191 the JVM defaults to
#    com.sun.jndi.ldap.object.trustURLCodebase=false, so remote-codebase JNDI
#    loading does NOT work out of the box.
#  - Log4j 2.17.1 (patched) -> message lookups removed entirely.
#  Same application source as every other variant. This is what a team that
#  simply keeps its base image and dependencies current already ships. Use it so
#  the comparison is honest: the Log4Shell RCE is already gone here, BEFORE
#  Chainguard enters the picture. What Chainguard adds (attack surface, 0 CVEs,
#  provenance) is shown by variants 3 and 4, not by "it stopped Log4Shell".
#    docker build -f upstream/Dockerfile -t login-demo:upstream .
# =============================================================================

# ---- build stage: compile the fat JAR with patched Log4j 2.17.1 ------------
FROM maven:3-eclipse-temurin-8 AS build
WORKDIR /src
COPY app/pom.xml .
COPY app/src ./src
RUN mvn -q -DskipTests -Dlog4j.version=2.17.1 clean package

# ---- runtime stage: current upstream Temurin 8 JRE -------------------------
FROM eclipse-temurin:8-jre
WORKDIR /app
COPY --from=build /src/target/login-demo.jar /app/app.jar
ENV PORT=8080
EXPOSE 8080
# No trust flags set: a current JVM already defaults trustURLCodebase to false.
ENTRYPOINT ["java", "-Dapp.log4j=2.17.1", "-jar", "/app/app.jar"]
